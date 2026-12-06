# accugate

Deploy [AccuGate](https://github.com/ducthangqd1998/AccuGate), an in-memory Prometheus metrics gateway for short-lived jobs such as Kubernetes CronJobs, CI pipelines and serverless functions. Unlike the Pushgateway, AccuGate aggregates what producers push: counters and histograms as deltas, latest values or running totals per source, gauges as latest, sum, minimum or maximum. It also accepts pushes from Pushgateway client libraries.

## Architecture

```text
CronJob / CI / Lambda --push--> Ingress or HTTPRoute --> Service :9091 --> AccuGate Pod (1 replica, in-memory store)
                                                                                     ^
Prometheus (ServiceMonitor, one endpoint per group) ---------------scrape-----------'
```

- **Single replica, by design.** Aggregates and retry keys live in process memory. The Deployment always runs one replica with the `Recreate` strategy, so two Pods never split pushes. A restart or rollout starts with an empty store; samples Prometheus already scraped are kept by Prometheus.
- **Reload without restart.** The configuration is a ConfigMap. AccuGate polls it every `reloadInterval` and applies compatible changes in place, keeping live data. Only `server.request_timeout` and the server concurrency limits roll the Pod.
- **Tokens from an existing Secret.** Push, scrape and admin tokens are never rendered by the chart.

## Prerequisites

- Kubernetes `>= 1.25`, Helm 3.
- A Secret in the release namespace holding the tokens (at least 16 characters each), managed outside Git with External Secrets Operator, SOPS or Sealed Secrets. For a quick start:

```bash
kubectl create secret generic accugate-tokens \
  --from-literal=BATCH_TOKEN="$(openssl rand -hex 32)" \
  --from-literal=SCRAPE_TOKEN="$(openssl rand -hex 32)"
```

- Optional: Prometheus Operator CRDs for `serviceMonitor.enabled`, Gateway API CRDs for `httpRoute.enabled`, cert-manager for `tls.enabled`.

## Security & Runtime Notes

- Pod Security Standards `restricted`: the image is built `FROM scratch` and runs as UID `65532` with `readOnlyRootFilesystem: true`, `capabilities.drop: [ALL]`, `seccompProfile: RuntimeDefault` and no ServiceAccount token.
- Every route except `/healthz` and `/readyz` requires a token. A push to an unknown group answers `401`, so group names cannot be probed.
- `networkPolicy.enabled` allows ingress only from `networkPolicy.from` and denies all egress (AccuGate makes no outbound connections).
- `tls.enabled` serves HTTPS from a `kubernetes.io/tls` Secret; renewed certificates are picked up without a restart. `tls.clientAuth: require` adds mTLS and switches probes to TCP checks.
- Token rotation without restart: set `existingSecretMountPath` and use `*_token_file` in the configuration. Environment variable tokens change only on a restart.

## Installation

### Add the Helm Repository

```bash
helm repo add thangmai-charts https://ducthangqd1998.github.io/charts
helm repo update
```

### Install the Chart

```bash
helm install accugate thangmai-charts/accugate \
  --namespace monitoring --create-namespace \
  --set existingSecret=accugate-tokens
```

With empty `config.groups`, the chart creates a `batch-jobs` group that reads its push token from `BATCH_TOKEN` and adds pushed counters (`counter_mode: delta`). The scrape token is read from `SCRAPE_TOKEN`.

### Push and Scrape

```bash
kubectl -n monitoring port-forward svc/accugate 9091:9091

printf '# TYPE job_runs_total counter\njob_runs_total{job="nightly"} 1\n' | curl --fail-with-body \
  -H "Authorization: Bearer $BATCH_TOKEN" -H "Content-Type: text/plain; version=0.0.4" \
  --data-binary @- http://127.0.0.1:9091/api/v1/groups/batch-jobs/push

curl -H "Authorization: Bearer $SCRAPE_TOKEN" http://127.0.0.1:9091/metrics/batch-jobs
```

Pushgateway client libraries can use `http://<accugate>/pushgateway/<group>` as their Pushgateway URL, with the group token as Basic auth password.

## Configuration

| Parameter | Description | Default |
|-----------|-------------|---------|
| `image.repository` | Image repository | `ghcr.io/ducthangqd1998/accugate` |
| `image.tag` | Image tag (defaults to `v` + `Chart.appVersion`) | `""` (`v0.1.0`) |
| `image.pullPolicy` | Image pull policy | `IfNotPresent` |
| `imagePullSecrets` | Image pull secrets | `[]` |
| `nameOverride` / `fullnameOverride` | Override chart / full resource names | `""` |
| `commonLabels` | Labels added to all resources | `{}` |
| `existingSecret` | Secret whose keys become environment variables (tokens for `*_token_env`) | `accugate-tokens` |
| `existingSecretMountPath` | Also mount `existingSecret` as files here for `*_token_file` (rotated on reload) | `""` |
| `reloadInterval` | How often configuration, token files and certificates are re-read; `0s` disables | `15s` |
| `memoryLimitRatio` | Go memory limit as a fraction of `resources.limits.memory`; `0` disables | `0.9` |
| `config.server` | AccuGate `server` settings; `listen` and `tls` are set by the chart. Defaults to `scrape_token_env: SCRAPE_TOKEN` when no scrape token source is set | `{}` |
| `config.limits` | Global limits (`max_series`, `max_state_bytes`, ...) | unset |
| `config.defaults` | Default policy for all groups (`counter_mode`, `gauge_mode`, `ttl`, ...) | unset |
| `config.groups` | Groups with push tokens and policies; empty creates `batch-jobs` | `{}` |
| `tls.enabled` | Serve HTTPS from `tls.secretName` | `false` |
| `tls.clientAuth` | `none`, `verify_if_given` or `require` (uses `ca.crt`) | `none` |
| `service.type` / `service.port` | Service type and port | `ClusterIP` / `9091` |
| `ingress.enabled` | Create a `networking.k8s.io/v1` Ingress | `false` |
| `httpRoute.enabled` | Create a Gateway API `HTTPRoute` (requires `parentRefs`) | `false` |
| `serviceAccount.create` | Create a ServiceAccount (token never mounted) | `false` |
| `podSecurityContext` / `securityContext` | Pod and container security contexts (PSS restricted) | see `values.yaml` |
| `terminationGracePeriodSeconds` | Grace period for draining in-flight pushes | `20` |
| `resources` | CPU and memory requests/limits | `100m`/`64Mi`, limit `512Mi` |
| `extraEnv` / `extraVolumes` / `extraVolumeMounts` | Additional env vars and volumes | `[]` |
| `nodeSelector` / `tolerations` / `affinity` / `topologySpreadConstraints` / `priorityClassName` | Scheduling | empty |
| `serviceMonitor.enabled` | Create a ServiceMonitor with one endpoint per group (labeled `accugate_group`) plus self-metrics | `false` |
| `serviceMonitor.scrapeTokenKey` | Secret key of the scrape token; empty uses `config.server.scrape_token_env` | `""` |
| `serviceMonitor.honorLabels` | Keep exported labels (such as Pushgateway grouping labels) on collision | `false` |
| `networkPolicy.enabled` | Allow ingress only from `networkPolicy.from`; deny egress unless `networkPolicy.egress` is set | `false` |

See the AccuGate [configuration and API reference](https://github.com/ducthangqd1998/AccuGate/blob/master/docs/configuration.md) for every `config` key, aggregation mode and endpoint.

## Migrating from metrics-accumulator

AccuGate covers the metrics-accumulator use case (accumulating pushes from ephemeral workloads), but producers must change how they push:

| metrics-accumulator | AccuGate |
|---|---|
| `POST /update/{metricGroup}` with `X-API-KEY` | `POST /api/v1/groups/{group}/push` with `Authorization: Bearer <token>` (or Basic with the token as password) |
| Counters accumulate by default | Set `counter_mode: delta` (the default group already does) |
| `restartCronExpression` wipes a group on a schedule | Set `ttl` to expire inactive series, or call `POST /api/v1/admin/groups/{group}/reset` with the admin token |
| `serviceDiscoveryLabels` per group | ServiceMonitor endpoints carry `accugate_group`; add other labels with relabeling |
| `_metrics_accumulator_latest` label orders gauge pushes | Gauges use commit order (`gauge_mode: latest`), or `max`/`min`/`sum` |
| `/service-discovery` HTTP SD | `/service-discovery` when `config.server.discovery_address` is set |

## Examples

- [examples/development-values.yaml](./examples/development-values.yaml): Default group with access log and small resources.
- [examples/production-values.yaml](./examples/production-values.yaml): Team groups, token files rotated in place, rate limits, TTL, Ingress with TLS for external producers, ServiceMonitor and NetworkPolicy.
- [examples/gateway-api-values.yaml](./examples/gateway-api-values.yaml): HTTPRoute exposing only push routes, with HTTPS served by AccuGate.

## Testing

```bash
helm test accugate -n monitoring
```

The test Pod checks `/readyz` (or the TCP port when TLS is enabled). With `networkPolicy.enabled`, allow the test Pod (`app.kubernetes.io/component=test`) in `networkPolicy.from`.

## Uninstalling

```bash
helm uninstall accugate -n monitoring
```

The token Secret is not managed by the chart and is kept.
