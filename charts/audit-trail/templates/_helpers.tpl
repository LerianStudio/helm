{{/*
Expand the name of the chart.
*/}}
{{- define "audit-trail.name" -}}
{{- default "audit-trail" .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
*/}}
{{- define "audit-trail.fullname" -}}
{{- default (include "audit-trail.name" .) .Values.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create chart name and version as used by the chart label.
*/}}
{{- define "audit-trail.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create the app version
*/}}
{{- define "audit-trail.defaultTag" -}}
{{- default .Chart.AppVersion (index .Values "audit-trail").image.tag }}
{{- end -}}

{{/*
Return the valid version label
*/}}
{{- define "audit-trail.versionLabelValue" -}}
{{ regexReplaceAll "[^-A-Za-z0-9_.]" (include "audit-trail.defaultTag" .) "-" | trunc 63 | trimAll "-" | trimAll "_" | trimAll "." | quote }}
{{- end -}}

{{/*
Common labels
*/}}
{{- define "audit-trail.labels" -}}
helm.sh/chart: {{ include "audit-trail.chart" .context }}
{{ include "audit-trail.podLabels" . }}
{{- end }}

{{/*
Labels without helm.sh/chart, for the pod template: the chart version changes on
every release and would restart every pod each time.
*/}}
{{- define "audit-trail.podLabels" -}}
{{ include "audit-trail.selectorLabels" (dict "context" .context "component" .component "name" .name) }}
app.kubernetes.io/version: {{ include "audit-trail.versionLabelValue" .context }}
app.kubernetes.io/managed-by: {{ .context.Release.Service }}
{{- include "audit-trail.extraCommonLabels" .context }}
{{- end }}

{{/*
User-supplied .Values.commonLabels, one "key: value" per line, each line led by
a newline so it can be appended to a labels block. Never part of selectorLabels:
selectors are immutable and must not change with extra labels.
*/}}
{{- define "audit-trail.extraCommonLabels" -}}
{{- range $k, $v := .Values.commonLabels }}
{{ $k }}: {{ $v | quote }}
{{- end }}
{{- end }}

{{/*
Selector labels
*/}}
{{- define "audit-trail.selectorLabels" -}}
app.kubernetes.io/name: {{ include "audit-trail.name" .context }}
app.kubernetes.io/instance: {{ .context.Release.Name }}
{{- if .component }}
app.kubernetes.io/component: {{ .component }}
{{- end }}
{{- end }}

{{/*
Create the name of the service account to use
*/}}
{{- define "audit-trail.serviceAccountName" -}}
{{- if (index .Values "audit-trail").serviceAccount.create }}
{{- default (include "audit-trail.fullname" .) (index .Values "audit-trail").serviceAccount.name }}
{{- else }}
{{- default "default" (index .Values "audit-trail").serviceAccount.name }}
{{- end }}
{{- end }}

{{/*
Expand the namespace of the release.
Allows overriding it for multi-namespace deployments in combined charts.
*/}}
{{- define "global.namespace" -}}
{{- default .Release.Namespace .Values.namespaceOverride | trunc 63 | trimSuffix "-" -}}
{{- end }}

{{/*
Env entry reading a bundled subchart's password from its own Secret. `env` beats `envFrom`, so it wins
over anything inherited from the app Secret.
*/}}
{{- define "audit-trail.infraSecretRef" -}}
{{- $ctx := .context -}}
{{- $sub := .subchart -}}
{{- $vals := default dict (index $ctx.Values $sub) -}}
{{- $auth := default dict $vals.auth -}}
{{- /* Only the PostgreSQL subchart reads global.postgresql.auth, and it reads it before its own values. */ -}}
{{- $globalAuth := dict -}}
{{- if eq $sub "postgresql" }}{{ $globalAuth = dig "postgresql" "auth" dict (default dict $ctx.Values.global) }}{{ end -}}
{{- $secretName := "" -}}
{{- if or $globalAuth.existingSecret $auth.existingSecret -}}
{{- $secretName = $globalAuth.existingSecret | default $auth.existingSecret -}}
{{- else -}}
{{- $secretName = include "common.names.dependency.fullname" (dict "chartName" $sub "chartValues" $vals "context" $ctx) -}}
{{- $subNs := default $ctx.Release.Namespace $vals.namespaceOverride -}}
{{- $appNs := include "global.namespace" $ctx -}}
{{- if ne $subNs $appNs -}}
{{- fail (printf "audit-trail: the bundled %s keeps its password in namespace %q and the service runs in %q, and a pod reads no Secret of another namespace. Install the release in %q, set %s.namespaceOverride to it, or set %s.auth.existingSecret." $sub $subNs $appNs $appNs $sub $sub) -}}
{{- end -}}
{{- end -}}
{{- /* The key is renamable once an existing Secret is named; `.key` is the generated Secret's key and the fallback. */ -}}
{{- $key := .key -}}
{{- if and (eq $sub "postgresql") (or $globalAuth.existingSecret $auth.existingSecret) -}}
{{- $key = dig "secretKeys" "userPasswordKey" "" $globalAuth | default (dig "secretKeys" "userPasswordKey" $key $auth) -}}
{{- else if and (eq $sub "valkey") $auth.existingSecretPasswordKey -}}
{{- $key = $auth.existingSecretPasswordKey -}}
{{- end -}}
- name: {{ .envName }}
  valueFrom:
    secretKeyRef:
      name: {{ $secretName }}
      key: {{ $key }}
{{- end }}

{{/* Vendored from Bitnami common so dependency names render with every subchart disabled. */}}
{{- define "common.names.dependency.fullname" -}}
{{- if .chartValues.fullnameOverride -}}
{{- .chartValues.fullnameOverride | trunc 63 | trimSuffix "-" -}}
{{- else -}}
{{- $name := default .chartName .chartValues.nameOverride -}}
{{- if contains $name .context.Release.Name -}}
{{- .context.Release.Name | trunc 63 | trimSuffix "-" -}}
{{- else -}}
{{- printf "%s-%s" .context.Release.Name $name | trunc 63 | trimSuffix "-" -}}
{{- end -}}
{{- end -}}
{{- end -}}

{{/* The first image that also has a migrations runner image; an older tag is refused. */}}
{{- define "audit-trail.minImage" -}}1.0.0-beta.21{{- end -}}

{{/*
The service serves /health and /readyz on its API port only (no health port), so the preset is
`external`. Only drainSeconds and shutdownSeconds are values; they size the grace period and
the SHUTDOWN_* variables of the Deployment. The preset's preStop `sleep` is never rendered: the
image is distroless.
*/}}
{{- define "audit-trail.api.health" -}}
{{- $v := (index .Values "audit-trail") -}}
{{- $port := $v.service.port -}}
{{- $c := deepCopy $v -}}
{{- $_ := set $c "image" (dict "tag" (default .Chart.AppVersion (($v.image | default dict).tag))) -}}
{{- $h := dict "stack" "external" "livenessPath" "/health" "readinessPath" "/readyz" "port" $port -}}
{{- range $k := list "drainSeconds" "shutdownSeconds" -}}
{{- if hasKey ($c.health | default dict) $k }}{{ $_ := set $h $k (index $c.health $k) }}{{ end -}}
{{- end -}}
{{- include "lerian-common.health" (dict
      "name" "audit-trail" "component" $c "health" $h "port" $port
      "minImage" (include "audit-trail.minImage" .)
      "replicas" $v.replicaCount) -}}
{{- end -}}

{{/*
Datastore fallbacks when the operator sets no host and no mask, as YAML (read with fromYaml).
Bundled Postgres has no TLS ("disable"); an external one defaults to "require", since the service
refuses plaintext Postgres in production and lib-commons refuses it without ALLOW_INSECURE_TLS.
*/}}
{{- define "audit-trail.datastoreDefaults" -}}
{{- $pgHost := "" -}}
{{- $pgSsl := "require" -}}
{{- if and (ne (toString (dig "enabled" false .Values.postgresql)) "false") (not (dig "external" false .Values.postgresql)) -}}
{{- /* A subchart places its Services in its own namespaceOverride, else the release namespace. */ -}}
{{- $pgNs := default .Release.Namespace (dig "namespaceOverride" "" .Values.postgresql) | trunc 63 | trimSuffix "-" -}}
{{- $n := include "common.names.dependency.fullname" (dict "chartName" "postgresql" "chartValues" .Values.postgresql "context" .) -}}
{{- if eq (dig "architecture" "standalone" .Values.postgresql) "replication" -}}
{{- $n = printf "%s-%s" $n (dig "primary" "name" "primary" .Values.postgresql) | trunc 63 | trimSuffix "-" -}}
{{- end -}}
{{- $pgHost = printf "%s.%s.svc.cluster.local" $n $pgNs -}}
{{- $pgSsl = "disable" -}}
{{- end -}}
{{- $redisHost := "localhost:6379" -}}
{{- if and (ne (toString (dig "enabled" false .Values.valkey)) "false") (not (dig "external" false .Values.valkey)) -}}
{{- $vkNs := default .Release.Namespace (dig "namespaceOverride" "" .Values.valkey) | trunc 63 | trimSuffix "-" -}}
{{- $redisHost = printf "%s-primary.%s.svc.cluster.local:6379" (include "common.names.dependency.fullname" (dict "chartName" "valkey" "chartValues" .Values.valkey "context" .)) $vkNs -}}
{{- end -}}
pgHost: {{ $pgHost | quote }}
pgSsl: {{ $pgSsl | quote }}
redisHost: {{ $redisHost | quote }}
{{- end -}}

{{/*
The component's configmap as every template reads it, as YAML: null and empty values are dropped, so an
empty key means "unset" for the chart defaults and the global values alike. ENV_NAME and
AUDIT_CONSUMER_ENABLED start at their production values. ALLOW_INSECURE_OTEL and STREAMING_SASL_MECHANISM
keep a blank value: the first refuses the plaintext reason, the second turns SASL off.
*/}}
{{- define "audit-trail.configmap" -}}
{{- $out := dict "ENV_NAME" "production" "AUDIT_CONSUMER_ENABLED" "true" -}}
{{- range $k, $v := ((index .Values "audit-trail").configmap | default dict) -}}
{{- if and (not (kindIs "invalid" $v)) (or (ne (toString $v) "") (has $k (list "ALLOW_INSECURE_OTEL" "STREAMING_SASL_MECHANISM"))) -}}
{{- $_ := set $out $k (toString $v) -}}
{{- end -}}
{{- end -}}
{{- toYaml $out -}}
{{- end -}}
