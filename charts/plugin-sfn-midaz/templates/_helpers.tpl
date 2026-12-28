{{/*
Expand the name of the chart.
*/}}
{{- define "plugin-sfn-midaz.name" -}}
{{- default "plugin-sfn-midaz" .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name for boilerplate.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
*/}}
{{- define "plugin-sfn-midaz.fullname" -}}
{{- default (include "plugin-sfn-midaz.name" .) .Values.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create chart name and version as used by the chart label.
*/}}
{{- define "plugin-sfn-midaz.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create boilerplate app version
*/}}
{{- define "plugin-sfn-midaz.defaultTag" -}}
{{- default .Chart.AppVersion (index .Values "plugin-sfn-midaz").image.tag }}
{{- end -}}

{{/*
Return valid boilerplate version label
*/}}
{{- define "plugin-sfn-midaz.versionLabelValue" -}}
{{ regexReplaceAll "[^-A-Za-z0-9_.]" (include "plugin-sfn-midaz.defaultTag" .) "-" | trunc 63 | trimAll "-" | trimAll "_" | trimAll "." | quote }}
{{- end -}}

{{/*
Common labels
*/}}
{{- define "plugin-sfn-midaz.labels" -}}
helm.sh/chart: {{ include "plugin-sfn-midaz.chart" .context }}
{{ include "plugin-sfn-midaz.selectorLabels" (dict "context" .context "component" .component "name" .name) }}
app.kubernetes.io/version: {{ include "plugin-sfn-midaz.versionLabelValue" .context }}
app.kubernetes.io/managed-by: {{ .context.Release.Service }}
{{- end }}

{{/*
Selector labels
*/}}
{{- define "plugin-sfn-midaz.selectorLabels" -}}
app.kubernetes.io/name: {{ include "plugin-sfn-midaz.name" .context }}
app.kubernetes.io/instance: {{ .context.Release.Name }}
{{- if .component }}
app.kubernetes.io/component: {{ .component }}
{{- end }}
{{- end }}

{{/*
Create the name of the service account to use
*/}}
{{- define "plugin-sfn-midaz.serviceAccountName" -}}
{{- if (index .Values "plugin-sfn-midaz").serviceAccount.create }}
{{- default (include "plugin-sfn-midaz.fullname" .) (index .Values "plugin-sfn-midaz").serviceAccount.name }}
{{- else }}
{{- default "default" (index .Values "plugin-sfn-midaz").serviceAccount.name }}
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
Env entry reading a datastore password straight from the bundled subchart's own
Secret. Used only when that subchart is enabled: the app's own Secret then never
carries a duplicate of the password, and nothing has to be kept in sync.

`env` beats `envFrom` in Kubernetes for the same variable name, so emitting this
alongside the existing `envFrom: secretRef` is what makes the subchart's
password win over anything inherited from the app Secret.
*/}}
{{- define "plugin-sfn-midaz.infraSecretRef" -}}
{{- $ctx := .context -}}
{{- $sub := .subchart -}}
{{- $vals := default dict (index $ctx.Values $sub) -}}
{{- $auth := default dict $vals.auth -}}
{{- $globalAuth := dig $sub "auth" dict (default dict $ctx.Values.global) -}}
{{/*
Secret name, in the same precedence the Bitnami subcharts themselves use:
the subchart's own auth.existingSecret, then the global.<sub>.auth.existingSecret
form, then the name the subchart generates. Resolving only the first would point
at a generated Secret that was never created whenever an operator supplied their
own through either of the other two.
*/}}
{{- $secretName := "" -}}
{{- if $auth.existingSecret -}}
{{- $secretName = $auth.existingSecret -}}
{{- else if $globalAuth.existingSecret -}}
{{- $secretName = $globalAuth.existingSecret -}}
{{- else -}}
{{- $secretName = include "common.names.dependency.fullname" (dict "chartName" $sub "chartValues" $vals "context" $ctx) -}}
{{- end -}}
{{/*
Key name. `.key` is only the fallback: both subcharts let the key be renamed,
and a hardcoded one resolves to a missing key that blocks startup.
  postgresql -> auth.secretKeys.userPasswordKey  (default "password")
  valkey     -> auth.existingSecretPasswordKey   (honoured with an existing secret)
*/}}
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

{{/*
Vendored from Bitnami common (charts/common/templates/_names.tpl) so infra
Secret/Service names render even when all bundled subcharts are disabled
(external-infra path). Self-contained: no other common.* helpers required.
*/}}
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
Health preset for the API (lerian-common.health): probes, drain env, grace,
rollout, PDB and HPA floor. 4.2.0-beta.1 is the first image serving HEALTH_PORT.
*/}}
{{- define "plugin-sfn-midaz.health" -}}
{{- include "lerian-common.health" (dict
      "name" "plugin-sfn-midaz"
      "component" (index .Values "plugin-sfn-midaz")
      "health" (index .Values "plugin-sfn-midaz").health
      "port" (index .Values "plugin-sfn-midaz").service.port
      "minImage" "1.0.0-beta.1"
      "replicas" (index .Values "plugin-sfn-midaz").replicaCount
      "autoscaling" (index .Values "plugin-sfn-midaz").autoscaling
    ) -}}
{{- end }}

{{/*
Fail-loud credential gate for the external Postgres bootstrap Job. The bootstrap
path only runs against an external server, so there is no bundled subchart Secret
to source these passwords from: when no useExistingSecret.name is given, the
operator must supply the inline password, or the render fails here.
Usage: include "plugin-sfn-midaz.bootstrapPasswordRequired" (dict "creds" <credentials map> "path" "<values path>")
*/}}
{{- define "plugin-sfn-midaz.bootstrapPasswordRequired" -}}
{{- $pw := .creds.password | default "" -}}
{{- if not $pw -}}
{{- fail (printf "\n\nERROR: %s.password is required when the PostgreSQL bootstrap Job runs without %s.useExistingSecret.name (the Job needs it to create the app database and role)." .path .path) -}}
{{- end -}}
{{- $pw -}}
{{- end -}}
