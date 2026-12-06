{{/*
Expand the name of the chart.
*/}}
{{- define "metrics-accumulator.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
If release name contains chart name it will be used as a full name.
*/}}
{{- define "metrics-accumulator.fullname" -}}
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
{{- define "metrics-accumulator.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Selector labels
*/}}
{{- define "metrics-accumulator.selectorLabels" -}}
app.kubernetes.io/name: {{ include "metrics-accumulator.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
Common labels
*/}}
{{- define "metrics-accumulator.baseLabels" -}}
helm.sh/chart: {{ include "metrics-accumulator.chart" . }}
{{ include "metrics-accumulator.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{- define "metrics-accumulator.labels" -}}
{{- $base := include "metrics-accumulator.baseLabels" . | fromYaml -}}
{{- $merged := mergeOverwrite (dict) (.Values.commonLabels | default dict) $base -}}
{{ toYaml $merged }}
{{- end }}

{{/*
Create the name of the service account to use
*/}}
{{- define "metrics-accumulator.serviceAccountName" -}}
{{- if .Values.serviceAccount.create }}
{{- default (include "metrics-accumulator.fullname" .) .Values.serviceAccount.name }}
{{- else }}
{{- default "default" .Values.serviceAccount.name }}
{{- end }}
{{- end }}

{{/*
Create the image name
*/}}
{{- define "metrics-accumulator.image" -}}
{{- $tag := .Values.image.tag | default .Chart.AppVersion }}
{{- printf "%s:%s" .Values.image.repository $tag }}
{{- end }}

{{/*
Return "true" when .Values.config contains non-whitespace content
*/}}
{{- define "metrics-accumulator.hasConfig" -}}
{{- if ne (trim (.Values.config | default "")) "" -}}
true
{{- end -}}
{{- end }}

{{/*
Deployment update strategy.
Uses Recreate automatically when persistence uses a ReadWriteOnce PVC (unless
strategy is set explicitly) to avoid Multi-Attach deadlocks during rollouts.
*/}}
{{- define "metrics-accumulator.strategy" -}}
{{- if .Values.strategy -}}
{{ toYaml .Values.strategy }}
{{- else if and .Values.persistence.enabled (eq (.Values.persistence.accessMode | default "ReadWriteOnce") "ReadWriteOnce") -}}
type: Recreate
{{- else -}}
type: RollingUpdate
rollingUpdate:
  maxSurge: 1
  maxUnavailable: 0
{{- end -}}
{{- end }}

{{/*
Effective minimum replica count (HPA minReplicas when autoscaling is enabled).
*/}}
{{- define "metrics-accumulator.minReplicas" -}}
{{- if .Values.autoscaling.enabled -}}
{{- int (.Values.autoscaling.minReplicas | default 1) -}}
{{- else -}}
{{- int (.Values.replicaCount | default 1) -}}
{{- end -}}
{{- end }}

{{/*
Return "true" when podDisruptionBudget.maxUnavailable is set to a non-empty value.
*/}}
{{- define "metrics-accumulator.pdbHasMaxUnavailable" -}}
{{- $pdb := .Values.podDisruptionBudget | default dict -}}
{{- if and (hasKey $pdb "maxUnavailable") (not (kindIs "invalid" $pdb.maxUnavailable)) (ne (toString $pdb.maxUnavailable) "") -}}
true
{{- end -}}
{{- end }}

{{/*
Return "true" when the PodDisruptionBudget should be rendered.
A minAvailable-based PDB on a single replica would block every voluntary
eviction (node drain, cluster upgrade), so it is skipped in that case.
*/}}
{{- define "metrics-accumulator.pdbEnabled" -}}
{{- if .Values.podDisruptionBudget.enabled -}}
{{- if or (include "metrics-accumulator.pdbHasMaxUnavailable" .) (gt (int (include "metrics-accumulator.minReplicas" .)) 1) -}}
true
{{- end -}}
{{- end -}}
{{- end }}
