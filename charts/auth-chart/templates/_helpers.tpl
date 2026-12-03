{{/*
Expand the name of the chart.
*/}}
{{- define "auth-chart.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
If release name contains chart name it will be used as a full name.
*/}}
{{- define "auth-chart.fullname" -}}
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
{{- define "auth-chart.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Common labels
*/}}
{{- define "auth-chart.labels" -}}
helm.sh/chart: {{ include "auth-chart.chart" . }}
{{ include "auth-chart.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{/*
Selector labels
*/}}
{{- define "auth-chart.selectorLabels" -}}
app.kubernetes.io/name: {{ include "auth-chart.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
Create the name of the service account to use
*/}}
{{- define "auth-chart.serviceAccountName" -}}
{{- if .Values.serviceAccount.create }}
{{- default (include "auth-chart.fullname" .) .Values.serviceAccount.name }}
{{- else }}
{{- default "default" .Values.serviceAccount.name }}
{{- end }}
{{- end }}

{{/*
Image reference: registry/repository:tag[@digest]. The digest keeps the tag readable and pins what is pulled.
*/}}
{{- define "auth-chart.image" -}}
{{- $repo := required "image.repository must be set" .Values.image.repository -}}
{{- $tag := default .Chart.AppVersion .Values.image.tag -}}
{{- with .Values.image.registry }}{{ $repo = printf "%s/%s" . $repo }}{{ end -}}
{{- printf "%s:%s" $repo $tag -}}
{{- with .Values.image.digest }}{{ printf "@%s" . }}{{ end -}}
{{- end }}

{{/*
envFrom sources shared by the deployment and the init jobs. $cmName / $secretName are the chart's own objects.
Existing Secrets (created outside Helm) are added last, so their keys win.
*/}}
{{- define "auth-chart.envFrom" -}}
- configMapRef:
    name: {{ .cmName }}
- secretRef:
    name: {{ .secretName }}
{{- with .ctx.Values.auth.existingDatabaseConnectionStringSecret }}
- secretRef:
    name: {{ . }}
{{- end }}
{{- with .ctx.Values.auth.existingCertificateMasterPasswordSecret }}
- secretRef:
    name: {{ . }}
{{- end }}
{{- with .ctx.Values.auth.existingAdminClientSecret }}
- secretRef:
    name: {{ . }}
{{- end }}
{{- end }}

{{/*
Path prefix of the Authorization Server, without trailing slash ("" = root).
*/}}
{{- define "auth-chart.pathBase" -}}
{{- .Values.auth.pathBase | trimSuffix "/" -}}
{{- end }}
