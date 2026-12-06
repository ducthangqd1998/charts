{{/*
Expand the name of the chart.
*/}}
{{- define "accugate.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
If release name contains chart name it will be used as a full name.
*/}}
{{- define "accugate.fullname" -}}
{{- if .Values.fullnameOverride }}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- $name := default .Chart.Name .Values.nameOverride }}
{{- if contains $name .Release.Name }}
{{- .Release.Name | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- printf "%s-%s" .Release.Name $name | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}
{{- end }}

{{/*
Create chart name and version as used by the chart label.
*/}}
{{- define "accugate.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Selector labels.
*/}}
{{- define "accugate.selectorLabels" -}}
app.kubernetes.io/name: {{ include "accugate.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
Common labels.
*/}}
{{- define "accugate.baseLabels" -}}
helm.sh/chart: {{ include "accugate.chart" . }}
{{ include "accugate.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{- define "accugate.labels" -}}
{{- $base := include "accugate.baseLabels" . | fromYaml -}}
{{- $merged := mergeOverwrite (dict) (.Values.commonLabels | default dict) $base -}}
{{ toYaml $merged }}
{{- end }}

{{/*
Create the name of the service account to use.
*/}}
{{- define "accugate.serviceAccountName" -}}
{{- if .Values.serviceAccount.create }}
{{- default (include "accugate.fullname" .) .Values.serviceAccount.name }}
{{- else }}
{{- default "default" .Values.serviceAccount.name }}
{{- end }}
{{- end }}

{{/*
Container image. Release images are tagged "v" + the version.
*/}}
{{- define "accugate.image" -}}
{{- $tag := .Values.image.tag | default (printf "v%s" .Chart.AppVersion) -}}
{{- printf "%s:%s" .Values.image.repository $tag -}}
{{- end }}

{{/*
Configured groups, or a default "batch-jobs" group when none are set.
*/}}
{{- define "accugate.groups" -}}
{{- if .Values.config.groups -}}
{{- toYaml .Values.config.groups -}}
{{- else -}}
{{- toYaml (dict "batch-jobs" (dict "token_env" "BATCH_TOKEN" "counter_mode" "delta")) -}}
{{- end -}}
{{- end }}

{{/*
Rendered AccuGate configuration file.
*/}}
{{- define "accugate.config" -}}
{{- $config := deepCopy .Values.config -}}
{{- $server := $config.server | default dict -}}
{{- $_ := set $server "listen" ":9091" -}}
{{- if not (or $server.scrape_token_env $server.scrape_token_file) -}}
{{- $_ := set $server "scrape_token_env" "SCRAPE_TOKEN" -}}
{{- end -}}
{{- if .Values.tls.enabled -}}
{{- $tls := dict "cert_file" "/etc/accugate/tls/tls.crt" "key_file" "/etc/accugate/tls/tls.key" "client_auth" .Values.tls.clientAuth -}}
{{- if ne .Values.tls.clientAuth "none" -}}
{{- $_ := set $tls "client_ca_file" "/etc/accugate/tls/ca.crt" -}}
{{- end -}}
{{- $_ := set $server "tls" $tls -}}
{{- end -}}
{{- $_ := set $config "server" $server -}}
{{- $_ := set $config "groups" (include "accugate.groups" . | fromYaml) -}}
{{- toYaml $config -}}
{{- end }}

{{/*
Probe and ServiceMonitor scheme.
*/}}
{{- define "accugate.scheme" -}}
{{- if .Values.tls.enabled -}}HTTPS{{- else -}}HTTP{{- end -}}
{{- end }}

{{/*
Validate values that the schema cannot express.
*/}}
{{- define "accugate.validate" -}}
{{- if and .Values.tls.enabled (not .Values.tls.secretName) -}}
{{- fail "tls.secretName is required when tls.enabled is true" -}}
{{- end -}}
{{- if has .Values.existingSecretMountPath (list "/etc/accugate/config" "/etc/accugate/tls") -}}
{{- fail "existingSecretMountPath must not be /etc/accugate/config or /etc/accugate/tls" -}}
{{- end -}}
{{- end }}

{{/*
Secret key holding the scrape token, for the ServiceMonitor.
*/}}
{{- define "accugate.scrapeTokenKey" -}}
{{- $server := .Values.config.server | default dict -}}
{{- if .Values.serviceMonitor.scrapeTokenKey -}}
{{- .Values.serviceMonitor.scrapeTokenKey -}}
{{- else if $server.scrape_token_env -}}
{{- $server.scrape_token_env -}}
{{- else if not $server.scrape_token_file -}}
SCRAPE_TOKEN
{{- end -}}
{{- end }}
