{{/*
Expand the name of the chart.
*/}}
{{- define "charter.name" -}}
{{- default "charter" .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
*/}}
{{- define "charter.fullname" -}}
{{- default (include "charter.name" .) .Values.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create chart name and version as used by the chart label.
*/}}
{{- define "charter.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create the app version
*/}}
{{- define "charter.defaultTag" -}}
{{- default .Chart.AppVersion .Values.charter.image.tag }}
{{- end -}}

{{/*
Return the valid version label
*/}}
{{- define "charter.versionLabelValue" -}}
{{ regexReplaceAll "[^-A-Za-z0-9_.]" (include "charter.defaultTag" .) "-" | trunc 63 | trimAll "-" | trimAll "_" | trimAll "." | quote }}
{{- end -}}

{{/*
Common labels
*/}}
{{- define "charter.labels" -}}
helm.sh/chart: {{ include "charter.chart" .context }}
{{ include "charter.podLabels" . }}
{{- end }}

{{/*
Labels without helm.sh/chart, for the pod template: the chart version changes on
every release and would restart every pod each time.
*/}}
{{- define "charter.podLabels" -}}
{{ include "charter.selectorLabels" (dict "context" .context "component" .component "name" .name) }}
app.kubernetes.io/version: {{ include "charter.versionLabelValue" .context }}
app.kubernetes.io/managed-by: {{ .context.Release.Service }}
{{- include "charter.extraCommonLabels" .context }}
{{- end }}

{{/*
User-supplied .Values.commonLabels, one "key: value" per line, each line led by
a newline so it can be appended to a labels block. Never part of selectorLabels:
selectors are immutable and must not change with extra labels.
*/}}
{{- define "charter.extraCommonLabels" -}}
{{- range $k, $v := .Values.commonLabels }}
{{ $k }}: {{ $v | quote }}
{{- end }}
{{- end }}

{{/*
Selector labels
*/}}
{{- define "charter.selectorLabels" -}}
app.kubernetes.io/name: {{ include "charter.name" .context }}
app.kubernetes.io/instance: {{ .context.Release.Name }}
{{- if .component }}
app.kubernetes.io/component: {{ .component }}
{{- end }}
{{- end }}

{{/*
Create the name of the service account to use
*/}}
{{- define "charter.serviceAccountName" -}}
{{- if .Values.charter.serviceAccount.create }}
{{- default (include "charter.fullname" .) .Values.charter.serviceAccount.name }}
{{- else }}
{{- default "default" .Values.charter.serviceAccount.name }}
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
{{- define "charter.infraSecretRef" -}}
{{- $ctx := .context -}}
{{- $sub := .subchart -}}
{{- $vals := default dict (index $ctx.Values $sub) -}}
{{- $auth := default dict $vals.auth -}}
{{- $globalAuth := dig $sub "auth" dict (default dict $ctx.Values.global) -}}
{{- /* Secret name, in the subchart's own precedence: auth.existingSecret, global.<sub>.auth.existingSecret, generated. */ -}}
{{- $secretName := "" -}}
{{- if $auth.existingSecret -}}
{{- $secretName = $auth.existingSecret -}}
{{- else if $globalAuth.existingSecret -}}
{{- $secretName = $globalAuth.existingSecret -}}
{{- else -}}
{{- $secretName = include "common.names.dependency.fullname" (dict "chartName" $sub "chartValues" $vals "context" $ctx) -}}
{{- end -}}
{{- /* The key is renamable in both subcharts; `.key` is only the fallback. */ -}}
{{- $key := .key -}}
{{- if eq $sub "postgresql" -}}
{{- $key = dig "secretKeys" "userPasswordKey" $key $auth -}}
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

{{/*
Health preset (lerian-common.health) for the service: probes, ports, env, grace,
rollout strategy, PDB, HPA floor and the API's internal health Service port. Read with fromYaml.
minImage is the first image that serves HEALTH_PORT. It moves with values image.tag and Chart appVersion.
The effective tag (explicit, else appVersion) is handed to the preset so a tag inherited from appVersion is guarded too.
*/}}
{{- define "charter.minImage" -}}1.0.0-beta.1{{- end -}}

{{- define "charter.health" -}}
{{- $c := deepCopy .values -}}
{{- $_ := set $c "image" (dict "tag" (default .context.Chart.AppVersion ((.values.image | default dict).tag))) -}}
{{- include "lerian-common.health" (dict
      "name" .name "component" $c "health" .values.health "port" .port
      "minImage" (include "charter.minImage" .context)
      "replicas" .values.replicaCount "autoscaling" .values.autoscaling) -}}
{{- end -}}

{{- define "charter.api.health" -}}
{{- $v := .Values.charter -}}
{{- include "charter.health" (dict "context" . "name" "charter" "values" $v "port" $v.service.port) -}}
{{- end -}}

{{/*
Datastore fallbacks when the operator sets no host and no mask, as YAML (read with fromYaml).
Bundled Postgres has no TLS ("disable"); an external one defaults to "require", since the service
refuses plaintext Postgres in production and lib-commons refuses it without ALLOW_INSECURE_TLS.
*/}}
{{- define "charter.datastoreDefaults" -}}
{{- $pgHost := "" -}}
{{- $pgSsl := "require" -}}
{{- if and (ne (toString (dig "enabled" false .Values.postgresql)) "false") (not (dig "external" false .Values.postgresql)) -}}
{{- $n := include "common.names.dependency.fullname" (dict "chartName" "postgresql" "chartValues" .Values.postgresql "context" .) -}}
{{- if eq (dig "architecture" "standalone" .Values.postgresql) "replication" -}}
{{- $n = printf "%s-%s" $n (dig "primary" "name" "primary" .Values.postgresql) -}}
{{- end -}}
{{- $pgHost = printf "%s.%s.svc.cluster.local" $n (include "global.namespace" .) -}}
{{- $pgSsl = "disable" -}}
{{- end -}}
{{- $redisHost := "localhost:6379" -}}
{{- if and (ne (toString (dig "enabled" false .Values.valkey)) "false") (not (dig "external" false .Values.valkey)) -}}
{{- $redisHost = printf "%s-primary.%s.svc.cluster.local:6379" (include "common.names.dependency.fullname" (dict "chartName" "valkey" "chartValues" .Values.valkey "context" .)) (include "global.namespace" .) -}}
{{- end -}}
pgHost: {{ $pgHost | quote }}
pgSsl: {{ $pgSsl | quote }}
redisHost: {{ $redisHost | quote }}
{{- end -}}

{{/*
A mode switch resolved like the rest of charter.configmap: a key set there wins over charter.<field>.enabled.
Prints "true" or nothing.
*/}}
{{- define "charter.modeEnabled" -}}
{{- $cm := .context.Values.charter.configmap | default dict -}}
{{- $v := .default -}}
{{- if and (hasKey $cm .key) (ne (toString (index $cm .key)) "") (ne (toString (index $cm .key)) "<nil>") }}{{ $v = index $cm .key }}{{ end -}}
{{- if eq (toString $v) "true" }}true{{ end -}}
{{- end -}}
