{{/*
Expand the name of the chart.
*/}}
{{- define "vinna.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
If release name contains chart name it will be used as a full name.
*/}}
{{- define "vinna.fullname" -}}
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
{{- define "vinna.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Common labels
*/}}
{{- define "vinna.labels" -}}
helm.sh/chart: {{ include "vinna.chart" . }}
{{ include "vinna.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{/*
Selector labels
*/}}
{{- define "vinna.selectorLabels" -}}
app.kubernetes.io/name: {{ include "vinna.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
Component-specific labels
*/}}
{{- define "vinna.componentLabels" -}}
{{- $context := index . "context" -}}
{{- $key := index . "key" -}}
app.kubernetes.io/component: {{ $key }}
{{- if $context.Values.labels }}
{{- range $k, $v := $context.Values.labels }}
{{ $k }}: {{ $v | quote }}
{{- end }}
{{- end }}
{{- end }}

{{/*
This template function generates the container image value based on the provided
global and designtime image values.
*/}}
{{- define "vinna.image" -}}
{{- $global := index . 0 | default (dict) -}}
{{- $specificSettings := index . 1 | default (dict) -}}
{{- $registry := default $global.registry $specificSettings.registry -}}
{{- $tag := default $global.tag $specificSettings.tag -}}
{{- $repository := required "image.repository must be set for every component and every activityServer entry" $specificSettings.repository -}}
{{- printf "%s/%s:%s" $registry $repository $tag -}}
{{- /* Hybrid reference repository:tag@digest. The digest is per component on purpose: the chart deploys several images. */ -}}
{{- with $specificSettings.digest -}}
{{- printf "@%s" . -}}
{{- end -}}
{{- end }}

{{/*
Create the name of the service account to use
*/}}
{{- define "vinna.serviceAccountName" -}}
{{- if .Values.serviceAccount.create }}
{{- default (include "vinna.fullname" .) .Values.serviceAccount.name }}
{{- else }}
{{- default "default" .Values.serviceAccount.name }}
{{- end }}
{{- end }}

{{/*
Build an external URL, omitting the port when it matches the default port for https (443).
Usage: {{ include "vinna.externalUrl" (dict "host" (include "vinna.publicHost" $) "port" .Values.externalPort "path" .Values.runtime.pathBase) }}
*/}}
{{- define "vinna.externalUrl" -}}
{{- $host := index . "host" -}}
{{- $port := index . "port" -}}
{{- $path := index . "path" -}}
{{- $portSuffix := "" -}}
{{- if ne (int $port) 443 -}}
{{- $portSuffix = printf ":%d" (int $port) -}}
{{- end -}}
{{- printf "https://%s%s%s" $host $portSuffix $path -}}
{{- end }}

{{/*
Public host name for all external URLs: publicHost, else the first gateway host name (gateway enabled),
else the first ingress host (ingress enabled). Empty if none is set (validation.yaml fails then).
Usage: {{ include "vinna.publicHost" $ }}
*/}}
{{- define "vinna.publicHost" -}}
{{- $v := .Values -}}
{{- if $v.publicHost -}}
{{- $v.publicHost -}}
{{- else if and $v.gateway.enabled $v.gateway.hostnames -}}
{{- first $v.gateway.hostnames -}}
{{- else if and $v.ingress.enabled $v.ingress.hosts -}}
{{- first $v.ingress.hosts -}}
{{- end -}}
{{- end }}

{{/*
URL path of a web app (key "pe", "pm" or "sm"), without trailing slash.
Usage: {{ include "vinna.webPath" (dict "ctx" $ "key" "pe") }}
*/}}
{{- define "vinna.webPath" -}}
{{- $comp := get (dict "pe" "processEditor" "pm" "processMonitor" "sm" "systemMonitor") .key -}}
{{- (index .ctx.Values $comp).path | trimSuffix "/" -}}
{{- end }}

{{/*
Routed components: name suffix, values key, path. Used by the Ingress and HTTPRoute templates.
Usage: {{ include "vinna.routes" $ | fromYamlArray }}
*/}}
{{- define "vinna.routes" -}}
{{- $v := .Values -}}
{{- if $v.designtime.enabled }}
- { suffix: dt, key: designtime, path: {{ $v.designtime.pathBase | trimSuffix "/" | quote }} }
{{- if $v.processEditor.enabled }}
- { suffix: pe, key: processEditor, path: {{ include "vinna.webPath" (dict "ctx" $ "key" "pe") | quote }} }
{{- end }}
{{- end }}
{{- if $v.runtime.enabled }}
- { suffix: rt, key: runtime, path: {{ $v.runtime.pathBase | trimSuffix "/" | quote }} }
{{- if $v.processMonitor.enabled }}
- { suffix: pm, key: processMonitor, path: {{ include "vinna.webPath" (dict "ctx" $ "key" "pm") | quote }} }
{{- end }}
{{- if $v.sysmon.enabled }}
- { suffix: sysmon, key: sysmon, path: {{ $v.sysmon.pathBase | trimSuffix "/" | quote }} }
{{- if $v.systemMonitor.enabled }}
- { suffix: sm, key: systemMonitor, path: {{ include "vinna.webPath" (dict "ctx" $ "key" "sm") | quote }} }
{{- end }}
{{- end }}
{{- end }}
{{- end }}

{{/*
Admin client credentials for the client auto-registration: either from setup.existingSecret
(keys setup.existingSecretIdKey / existingSecretSecretKey, default AuthAdminClientId / AuthAdminClientSecret) or from the chart's own global secret.
*/}}
{{- define "vinna.hasAdminCreds" -}}
{{- if or .Values.setup.existingSecret (and .Values.setup.auth_admin_client_id .Values.setup.auth_admin_client_secret) -}}true{{- end -}}
{{- end }}

{{- define "vinna.adminIdKey" -}}
{{- if .Values.setup.existingSecret -}}{{ .Values.setup.existingSecretIdKey | default "AuthAdminClientId" }}{{- else -}}AuthAdminClientId{{- end -}}
{{- end }}

{{- define "vinna.adminSecretKey" -}}
{{- if .Values.setup.existingSecret -}}{{ .Values.setup.existingSecretSecretKey | default "AuthAdminClientSecret" }}{{- else -}}AuthAdminClientSecret{{- end -}}
{{- end }}

{{- define "vinna.adminSecretName" -}}
{{- .Values.setup.existingSecret | default (printf "%s-global-secrets" (include "vinna.fullname" .)) -}}
{{- end }}

{{/*
Env entry for a database connection string that is read from an existing Secret.
Renders nothing when <key>.existingSecret is empty (the chart's own Secret then carries the value).
Usage: {{ include "vinna.connectionStringEnv" (dict "ctx" . "key" "runtime" "env" "GIULIA_ConnectionStrings__runtime") }}
*/}}
{{- define "vinna.connectionStringEnv" -}}
{{- $m := index .ctx.Values .key -}}
{{- with $m.existingSecret }}
- name: {{ $.env }}
  valueFrom:
    secretKeyRef:
      name: {{ . }}
      key: {{ $m.existingSecretKey | default "connectionString" }}
{{- end }}
{{- if eq .key "runtime" }}
{{- range $i, $s := $m.documentStorages }}
{{- with $s.existingSecret }}
- name: GIULIA_Service__AutomaticDatabaseMigration__DocumentStorages__{{ $i }}__ConnectionString
  valueFrom:
    secretKeyRef:
      name: {{ . }}
      key: {{ $s.existingSecretKey | default "connectionString" }}
{{- end }}
{{- end }}
{{- end }}
{{- end }}

{{/*
Pod placement: per-item settings are merged over the global ones instead of replacing them,
so e.g. the global kubernetes.io/arch pin survives a per-launcher nodeSelector.
*/}}
{{- define "vinna.mergedNodeSelector" -}}
{{- $m := merge (deepCopy (.item.nodeSelector | default (dict))) (deepCopy (.global.nodeSelector | default (dict))) -}}
{{- with $m }}{{ toYaml . }}{{ end -}}
{{- end }}

{{- define "vinna.mergedAffinity" -}}
{{- $m := merge (deepCopy (.item.affinity | default (dict))) (deepCopy (.global.affinity | default (dict))) -}}
{{- with $m }}{{ toYaml . }}{{ end -}}
{{- end }}

{{- define "vinna.mergedTolerations" -}}
{{- $l := concat (.global.tolerations | default (list)) (.item.tolerations | default (list)) | uniq -}}
{{- with $l }}{{ toYaml . }}{{ end -}}
{{- end }}

{{/*
vinna.otelEnv renders the Vinna 4.2 OpenTelemetry settings (Giulia_OpenTelemetry__*, Install Guide 4.2 env table)
plus the standard OTEL_* sampler / service variables. Telemetry is switched on by an endpoint being present,
so an empty endpoint renders nothing. Input: the merged openTelemetry map (component over global).
*/}}
{{- define "vinna.otelEnv" -}}
{{- $o := . | default (dict) -}}
{{- if $o.endpoint -}}
{{- $d := $o.disabled | default (dict) -}}
Giulia_OpenTelemetry__Endpoint: {{ $o.endpoint | quote }}
Giulia_OpenTelemetry__Protocol: {{ $o.protocol | default "Grpc" | quote }}
Giulia_OpenTelemetry__AspNetCoreMetricsDisabled: {{ $d.aspNetCoreMetrics | default false | quote }}
Giulia_OpenTelemetry__AspNetCoreTracingDisabled: {{ $d.aspNetCoreTracing | default false | quote }}
Giulia_OpenTelemetry__SqlTracingDisabled: {{ $d.sqlTracing | default false | quote }}
Giulia_OpenTelemetry__SqlMetricsDisabled: {{ $d.sqlMetrics | default false | quote }}
Giulia_OpenTelemetry__LoggingDisabled: {{ $d.logging | default false | quote }}
{{- range $k, $v := ($o.resourceAttributes | default (dict)) }}
Giulia_OpenTelemetry__ResourceAttributes__{{ $k }}: {{ $v | quote }}
{{- end }}
{{- with $o.sampler }}
OTEL_TRACES_SAMPLER: {{ . | quote }}
{{- end }}
{{- with $o.samplerArg }}
OTEL_TRACES_SAMPLER_ARG: {{ . | quote }}
{{- end }}
{{- with $o.serviceName }}
OTEL_SERVICE_NAME: {{ . | quote }}
{{- end }}
{{- with $o.serviceNamespace }}
OTEL_SERVICE_NAMESPACE: {{ . | quote }}
{{- end }}
{{- end -}}
{{- end }}

{{/*
vinna.proxyEnv renders the forwarded headers / reverse proxy settings (Install Guide 4.2, "Forwarded Headers and
Reverse Proxy Configuration") for designtime, runtime and sysmon. Input: .Values.forwardedHeaders
*/}}
{{- define "vinna.proxyEnv" -}}
{{- $f := . | default (dict) -}}
GIULIA_Service__Proxy__AcceptFromAll: {{ ternary "true" "false" (ne $f.acceptFromAll false) | quote }}
{{- range $i, $n := ($f.knownNetworks | default (list)) }}
GIULIA_Service__Proxy__KnownNetworks__{{ $i }}: {{ $n | quote }}
{{- end }}
{{- range $i, $p := ($f.knownProxies | default (list)) }}
GIULIA_Service__Proxy__KnownProxies__{{ $i }}: {{ $p | quote }}
{{- end }}
{{- range $i, $host := ($f.allowedForwardedHosts | default (list)) }}
GIULIA_Service__Proxy__AllowedForwardedHosts__{{ $i }}: {{ $host | quote }}
{{- end }}
{{- if $f.noWarn }}
GIULIA_Service__Proxy__NoWarn: "true"
{{- end }}
{{- end }}

{{/*
vinna.migrateInitContainer creates/migrates the component's database before the service container starts,
so the service never sees a missing schema. Runs with the same image, ConfigMap and Secret as the
service. The post-install job then only registers the clients.
Input: dict ctx, key (designtime|runtime|sysmon), short (dt|rt|sysmon), dll, db, connEnv
*/}}
{{- define "vinna.migrateInitContainer" -}}
{{- $ctx := .ctx -}}
{{- $m := index $ctx.Values .key -}}
- name: migrate-database
  {{- with $ctx.Values.securityContext }}
  securityContext:
    {{- toYaml . | nindent 4 }}
  {{- end }}
  image: {{ include "vinna.image" (list $ctx.Values.image $m.image) }}
  imagePullPolicy: {{ $m.image.pullPolicy | default $ctx.Values.image.pullPolicy }}
  command: ["dotnet", "/app/{{ .dll }}", "setup", "database={{ .db }}"]
  envFrom:
    - configMapRef:
        name: {{ printf "%s-%s-envvars" (include "vinna.fullname" $ctx) .short }}
    - secretRef:
        name: {{ printf "%s-%s-envvars" (include "vinna.fullname" $ctx) .short }}
  env:
    {{- with (include "vinna.connectionStringEnv" (dict "ctx" $ctx "key" .key "env" .connEnv)) }}
    {{- . | nindent 4 }}
    {{- end }}
    - name: GIULIA_Service__AutomaticDatabaseMigration__Enabled
      value: "true"
    {{- with $m.setupCommandTimeoutSeconds }}
    - name: GIULIA_Service__AutomaticDatabaseMigration__SetupCommandTimeoutSeconds
      value: {{ . | quote }}
    {{- end }}
    {{- if eq .key "runtime" }}
    - name: GIULIA_Service__AutomaticDatabaseMigration__EncryptDocumentConnectionStrings
      value: {{ $m.encryptDocumentConnectionStrings | default false | quote }}
    {{- end }}
  {{- with $m.resources }}
  resources:
    {{- toYaml . | nindent 4 }}
  {{- end }}
  volumeMounts:
    - name: tmp-volume
      mountPath: /tmp
    - name: vartmp-volume
      mountPath: /var/tmp
{{- end }}

{{/*
Effective SignalR backplane settings of a component (designtime|runtime): an explicit endpoint wins,
otherwise the optional in-chart Valkey is used when valkey.enabled.
*/}}
{{- define "vinna.backplaneEndpoint" -}}
{{- $m := index .ctx.Values .key -}}
{{- if $m.signalRBackplaneEndpoint -}}
{{- $m.signalRBackplaneEndpoint -}}
{{- else if .ctx.Values.valkey.enabled -}}
{{- printf "%s-valkey:6379,channelPrefix=%s" (include "vinna.fullname" .ctx) .prefix -}}
{{- end -}}
{{- end }}

{{- define "vinna.backplaneEnabled" -}}
{{- $m := index .ctx.Values .key -}}
{{- if or $m.signalRBackplaneEnabled .ctx.Values.valkey.enabled }}true{{ else }}false{{ end -}}
{{- end }}

{{/*
Activity servers: every entry of the activityServer map merged over activityServerDefaults, with "name" = map key.
Entries set to null are skipped. "enabled" is taken from the entry if present (mergeOverwrite ignores false).
Sorted by name. Usage: {{ range (include "vinna.activityServers" $ | fromYamlArray) }}
*/}}
{{- define "vinna.activityServers" -}}
{{- $out := list -}}
{{- range $name, $entry := .Values.activityServer -}}
{{- if kindIs "map" $entry -}}
{{- $m := mergeOverwrite (deepCopy ($.Values.activityServerDefaults | default dict)) (deepCopy $entry) -}}
{{- if hasKey $entry "enabled" -}}{{- $_ := set $m "enabled" $entry.enabled -}}{{- end -}}
{{- $_ := set $m "name" $name -}}
{{- $out = append $out $m -}}
{{- end -}}
{{- end -}}
{{- toYaml $out -}}
{{- end }}
