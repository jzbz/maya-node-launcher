{{/* vim: set filetype=mustache: */}}
{{/*

Expand the name of the chart.
*/}}
{{- define "cardano-daemon.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{/*
Create a default fully qualified app name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
If release name contains chart name it will be used as a full name.
*/}}
{{- define "cardano-daemon.fullname" -}}
{{- if .Values.fullnameOverride -}}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" -}}
{{- else -}}
{{- $name := default .Chart.Name .Values.nameOverride -}}
{{- if contains $name .Release.Name -}}
{{- .Release.Name | trunc 63 | trimSuffix "-" -}}
{{- else -}}
{{- printf "%s-%s" .Release.Name $name | trunc 63 | trimSuffix "-" -}}
{{- end -}}
{{- end -}}
{{- end -}}

{{/*
Create chart name and version as used by the chart label.
*/}}
{{- define "cardano-daemon.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{/*
Common labels
*/}}
{{- define "cardano-daemon.labels" -}}
helm.sh/chart: {{ include "cardano-daemon.chart" . }}
{{ include "cardano-daemon.selectorLabels" . }}
app.kubernetes.io/version: {{ .Values.image.node.tag | default .Chart.AppVersion | quote }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end -}}

{{/*
Selector labels
*/}}
{{- define "cardano-daemon.selectorLabels" -}}
app.kubernetes.io/name: {{ include "cardano-daemon.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end -}}

{{/*
Create the name of the service account to use
*/}}
{{- define "cardano-daemon.serviceAccountName" -}}
{{- if .Values.serviceAccount.create -}}
    {{ default (include "cardano-daemon.fullname" .) .Values.serviceAccount.name }}
{{- else -}}
    {{ default "default" .Values.serviceAccount.name }}
{{- end -}}
{{- end -}}

{{/*
Net
*/}}
{{- define "cardano-daemon.net" -}}
{{- default .Values.net .Values.global.net -}}
{{- end -}}

{{/*
Cardano network name (mainnet or preprod for testnet/stagenet)
*/}}
{{- define "cardano-daemon.cardanoNet" -}}
{{- $net := include "cardano-daemon.net" . -}}
{{- if eq $net "mainnet" -}}
mainnet
{{- else -}}
preprod
{{- end -}}
{{- end -}}

{{/*
Node image
*/}}
{{- define "cardano-daemon.nodeImage" -}}
{{- if .Values.image.node.hash -}}
{{- .Values.image.node.repository -}}:{{ .Values.image.node.tag | default .Chart.AppVersion }}@sha256:{{ .Values.image.node.hash }}
{{- else -}}
{{- .Values.image.node.repository -}}:{{ .Values.image.node.tag | default .Chart.AppVersion }}
{{- end -}}
{{- end -}}

{{/*
RPC image
*/}}
{{- define "cardano-daemon.rpcImage" -}}
{{- if .Values.image.rpc.hash -}}
{{- .Values.image.rpc.repository -}}:{{ .Values.image.rpc.tag }}@sha256:{{ .Values.image.rpc.hash }}
{{- else -}}
{{- .Values.image.rpc.repository -}}:{{ .Values.image.rpc.tag }}
{{- end -}}
{{- end -}}

{{/*
Socat image
*/}}
{{- define "cardano-daemon.socatImage" -}}
{{- if .Values.image.socat.hash -}}
{{- .Values.image.socat.repository -}}:{{ .Values.image.socat.tag }}@sha256:{{ .Values.image.socat.hash }}
{{- else -}}
{{- .Values.image.socat.repository -}}:{{ .Values.image.socat.tag }}
{{- end -}}
{{- end -}}

{{/*
Kupo image
*/}}
{{- define "cardano-daemon.kupoImage" -}}
{{- if .Values.image.kupo.hash -}}
{{- .Values.image.kupo.repository -}}:{{ .Values.image.kupo.tag }}@sha256:{{ .Values.image.kupo.hash }}
{{- else -}}
{{- .Values.image.kupo.repository -}}:{{ .Values.image.kupo.tag }}
{{- end -}}
{{- end -}}

{{/*
Mithril client image
*/}}
{{- define "cardano-daemon.mithrilImage" -}}
{{- if .Values.image.mithril.hash -}}
{{- .Values.image.mithril.repository -}}:{{ .Values.image.mithril.tag }}@sha256:{{ .Values.image.mithril.hash }}
{{- else -}}
{{- .Values.image.mithril.repository -}}:{{ .Values.image.mithril.tag }}
{{- end -}}
{{- end -}}
