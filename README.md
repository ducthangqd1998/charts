# Helm Charts

[![Artifact Hub](https://img.shields.io/endpoint?url=https://artifacthub.io/badge/repository/thangmai-charts)](https://artifacthub.io/packages/search?repo=thangmai-charts)

This repository contains community Helm charts for Kubernetes tooling and infrastructure components.

## Available Charts

### [aws-alb-gateway](./charts/aws-alb-gateway)

A Helm chart for managing Kubernetes Gateway API resources and AWS Load Balancer Controller Gateway resources on EKS.

It can render:

- `Gateway`
- `HTTPRoute`
- `LoadBalancerConfiguration`
- `TargetGroupConfiguration`
- Optional `ReferenceGrant`

### [accugate](./charts/accugate)

A Helm chart for [AccuGate](https://github.com/ducthangqd1998/AccuGate), an in-memory Prometheus metrics gateway that aggregates pushes from short-lived jobs (Pushgateway and metrics-accumulator alternative).

It includes:

- Per-group push tokens, aggregation modes (delta, latest, cumulative, sum/min/max) and quotas, reloaded in place without losing data.
- Pushgateway-compatible routes for existing client libraries.
- Ingress and Gateway API `HTTPRoute` for producers outside the cluster, optional TLS/mTLS.
- ServiceMonitor with one endpoint per group, NetworkPolicy, and Pod Security Standards (`Restricted`).

### [metrics-accumulator](./charts/metrics-accumulator)

A Helm chart for [metrics-accumulator](https://github.com/bpoole6/metrics-accumulator), an alternative to Prometheus Pushgateway for ephemeral workloads.

It includes:

- Configurable deployment settings.
- Service and ingress support.
- Optional persistence.
- Optional ServiceMonitor support for Prometheus Operator.
- Security-related options such as NetworkPolicy and PodDisruptionBudget.

### [crw](./charts/crw)

A Helm chart for [FastCRW](https://github.com/fastcrw/crw) — an ultra-fast, lightweight web scraping, crawling, and AI search API written in Rust (self-hosted Tavily and Firecrawl alternative).

It includes:

- FastCRW Rust-based scraping, crawling, and AI search API (`/v1/search`, `/v1/scrape`, `/v1/crawl`).
- Flexible search backend integration (pluggable with [SearXNG](https://github.com/searxng/searxng) via `search.backendUrl`).
- Native Model Context Protocol (MCP) server support for AI coding assistants (Claude Code, Cursor).
- Vendor-neutral Kubernetes Ingress and Gateway API `HTTPRoute` support.
- Hardened non-root Pod Security Standards (Restricted profile, read-only rootfs).

### [9router](./charts/9router)

A Helm chart for [9Router](https://github.com/decolua/9router) — a unified AI routing and OpenAI-compatible LLM proxy gateway.

It includes:

- Pod Security Standards (`Restricted`) non-root deployment with `readOnlyRootFilesystem` and writable `DATA_DIR` / scratch mounts.
- Optional persistence via PVC or ephemeral `emptyDir` default.
- Flexible secret injection via `extraEnv` and `extraEnvFrom`.
- Vendor-neutral Kubernetes Ingress and Gateway API `HTTPRoute` support.
- Production resilience options (`HorizontalPodAutoscaler` v2, `PodDisruptionBudget`, `NetworkPolicy`, and graceful `preStop` drain).

## Installation

Add the Helm repository:

```bash
helm repo add thangmai-charts https://ducthangqd1998.github.io/charts
helm repo update
```

Install a chart from the repository:

```bash
helm install my-release thangmai-charts/<chart-name>
```

Install a chart from source:

```bash
git clone https://github.com/ducthangqd1998/charts.git
cd charts
helm install my-release ./charts/<chart-name>
```

## Documentation

- [9router documentation](./charts/9router/README.md)
- [aws-alb-gateway documentation](./charts/aws-alb-gateway/README.md)
- [crw documentation](./charts/crw/README.md)
- [metrics-accumulator documentation](./charts/metrics-accumulator/README.md)
- [Contributing guide](./CONTRIBUTING.md)

## Chart Standards

Charts in this repository should follow these standards:

- Pass `helm lint`.
- Render successfully with default values and documented examples.
- Include clear default values.
- Include a chart README with installation, configuration, examples, and troubleshooting notes.
- Follow Kubernetes and Helm labeling conventions.
- Avoid publishing environment-specific or organization-specific details in public examples.

## Contributing

Contributions, bug reports, and chart requests are welcome. See [CONTRIBUTING.md](./CONTRIBUTING.md) for development and review guidelines.

## License

Charts in this repository are distributed under the [Apache 2.0 License](./LICENSE).
