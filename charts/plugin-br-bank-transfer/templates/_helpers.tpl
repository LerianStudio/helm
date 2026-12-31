{{/*
Expand the name of the chart.
*/}}
{{- define "bank-transfer.name" -}}
{{- default (default "bank-transfer" .Values.nameOverride) | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name for bank-transfer.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
*/}}
{{- define "bank-transfer.fullname" -}}
{{- default (include "bank-transfer.name" .) .Values.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create chart name and version as used by the chart label.
*/}}
{{- define "bank-transfer.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create bank-transfer app version
*/}}
{{- define "bank-transfer.defaultTag" -}}
{{- default .Chart.AppVersion .Values.bankTransfer.image.tag }}
{{- end -}}

{{/*
"true" from the first version that refuses to boot without streaming.
A tag that is not SemVer is not held to it.
*/}}
{{- define "bank-transfer.streamingRequired" -}}
{{- $tag := toString (include "bank-transfer.defaultTag" .) -}}
{{- if and (regexMatch "^v?[0-9]+\\.[0-9]+\\.[0-9]+(-[0-9A-Za-z.-]+)?(\\+[0-9A-Za-z.-]+)?$" $tag) (ge ((semver $tag).Compare (semver "4.0.0-beta.3")) 0) -}}true{{- end -}}
{{- end }}

{{/*
"true" for the spellings the app parses as true (strconv.ParseBool, trimmed). Input: the value.
*/}}
{{- define "bank-transfer.isTrue" -}}
{{- if has (trim (toString .)) (list "1" "t" "T" "TRUE" "true" "True") -}}true{{- end -}}
{{- end }}

{{/*
PDB spec and rollout strategy come from the health preset; an operator override fails the render.
*/}}
{{- define "bank-transfer.presetOwned" -}}
{{- range $k := list "minAvailable" "maxUnavailable" -}}
{{- if hasKey ($.Values.bankTransfer.pdb | default dict) $k -}}{{- fail (printf "bank-transfer: bankTransfer.pdb.%s is owned by the health preset (PDB maxUnavailable 1); remove it" $k) -}}{{- end -}}
{{- end -}}
{{- if hasKey .Values.bankTransfer "deploymentUpdate" -}}{{- fail "bank-transfer: bankTransfer.deploymentUpdate is owned by the health preset (RollingUpdate, maxUnavailable 0); remove it" -}}{{- end -}}
{{- end }}

{{/*
Health preset (probes, ports, env, grace, strategy, replicas, PDB, HPA floor). minImage is the first image
that serves /health, /readyz and /metrics on the health port. The effective tag (explicit, else appVersion)
is handed to the preset so a tag inherited from appVersion is guarded too.
*/}}
{{- define "bank-transfer.health" -}}
{{- include "bank-transfer.presetOwned" . -}}
{{- $c := deepCopy .Values.bankTransfer -}}
{{- $_ := set $c "image" (dict "tag" (include "bank-transfer.defaultTag" .)) -}}
{{- include "lerian-common.health" (dict "name" (include "bank-transfer.fullname" .) "component" $c "health" .Values.bankTransfer.health "port" .Values.bankTransfer.service.port "minImage" "3.6.0-beta.9" "replicas" .Values.bankTransfer.replicaCount "autoscaling" .Values.bankTransfer.autoscaling) -}}
{{- end }}

{{/*
Return valid bank-transfer version label
*/}}
{{- define "bank-transfer.versionLabelValue" -}}
{{ regexReplaceAll "[^-A-Za-z0-9_.]" (include "bank-transfer.defaultTag" .) "-" | trunc 63 | trimAll "-" | trimAll "_" | trimAll "." | quote }}
{{- end -}}

{{/*
Common labels
*/}}
{{- define "bank-transfer.labels" -}}
{{ if not .podTemplate }}helm.sh/chart: {{ include "bank-transfer.chart" .context }}
{{ end }}{{ include "bank-transfer.selectorLabels" (dict "context" .context "component" .component "name" .name) }}
app.kubernetes.io/version: {{ include "bank-transfer.versionLabelValue" .context }}
app.kubernetes.io/managed-by: {{ .context.Release.Service }}
{{- end }}

{{/*
Selector labels
*/}}
{{- define "bank-transfer.selectorLabels" -}}
app.kubernetes.io/name: {{ include "bank-transfer.name" .context }}
app.kubernetes.io/instance: {{ .context.Release.Name }}
{{- if .component }}
app.kubernetes.io/component: {{ .component }}
{{- end }}
{{- end }}

{{/*
Create the name of the service account to use
*/}}
{{- define "bank-transfer.serviceAccountName" -}}
{{- if .Values.bankTransfer.serviceAccount.create }}
{{- default (include "bank-transfer.fullname" .) .Values.bankTransfer.serviceAccount.name }}
{{- else }}
{{- default "default" .Values.bankTransfer.serviceAccount.name }}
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
A flag that defaults to "true". Sprig `default` treats an explicit boolean false
as empty, so a bool is rendered as-is. Input: the value.
*/}}
{{- define "bank-transfer.flagDefaultTrue" -}}
{{- if kindIs "bool" . }}{{ . }}{{ else }}{{ . | default "true" }}{{ end -}}
{{- end }}

{{/*
bank-transfer.infraSecretRef — emit a `- name: <envName> valueFrom: secretKeyRef: {name,key}`
entry pointing at a Bitnami subchart's generated Secret (or the operator's existingSecret
override). Inputs (dict): context (root .), subchart, key, envName.
See docs/helm-chart-standard.md "Single-Source Infra Secrets".
*/}}
{{- define "bank-transfer.infraSecretRef" -}}
{{- $ctx := .context -}}
{{- $sub := .subchart -}}
{{- $auth := default dict (index $ctx.Values $sub "auth") -}}
{{- $secretName := "" -}}
{{- if $auth.existingSecret -}}
{{- $secretName = $auth.existingSecret -}}
{{- else -}}
{{- $secretName = include "common.names.dependency.fullname" (dict "chartName" $sub "chartValues" (index $ctx.Values $sub) "context" $ctx) -}}
{{- end -}}
- name: {{ .envName }}
  valueFrom:
    secretKeyRef:
      name: {{ $secretName }}
      key: {{ .key }}
{{- end }}

{{/*
bank-transfer.migrationPostgresPassword — POSTGRES_PASSWORD for the migration-only Secret.
migration-secret.yaml renders ONLY on the EXTERNAL Postgres path (the bundled subchart path
never renders it; it reads the subchart Secret via secretKeyRef instead), so there is no
subchart Secret to single-source from here and the operator MUST supply the password. Kept as
a named gate helper (not an inline `required` in the Secret template) per
docs/helm-chart-standard.md "Single-Source Infra Secrets" so the dual-secret static check passes.
*/}}
{{- define "bank-transfer.migrationPostgresPassword" -}}
{{- $secrets := get (.Values.bankTransfer | default dict) "secrets" | default dict -}}
{{- required "bankTransfer.secrets.POSTGRES_PASSWORD is required when migrations run against external PostgreSQL with a chart-managed Secret" (get $secrets "POSTGRES_PASSWORD") -}}
{{- end }}

{{/*
bank-transfer.postgresInternal — true when the bundled Bitnami postgresql subchart provides the
DB. It decides where migrations run: the hook Job (external) or the app pods (bundled).
*/}}
{{- define "bank-transfer.postgresInternal" -}}
{{- $pg := default dict .Values.postgresql -}}
{{- and (eq (lower (toString $pg.enabled)) "true") (ne (lower (toString $pg.external)) "true") -}}
{{- end }}

{{/*
bank-transfer.mongoInternal — true when the bundled Bitnami mongodb subchart provides the DB.
*/}}
{{- define "bank-transfer.mongoInternal" -}}
{{- $mongo := default dict .Values.mongodb -}}
{{- if and (ne (toString $mongo.enabled) "false") (not $mongo.external) -}}true{{- else -}}false{{- end -}}
{{- end }}

{{/*
bank-transfer.mongoEnv — the MongoDB connection env. The app reads only MONGO_URI. Bundled, the
deployment assembles it from a MONGO_PASSWORD env (secretKeyRef on the subchart Secret, or
mongodb.auth.existingSecret, key mongodb-passwords) via $(MONGO_PASSWORD) expansion. kubelet
expands $(VAR) only in literal env values, from envFrom and earlier env entries, so an explicit
bankTransfer.secrets.MONGO_URI that holds $(VAR) (no credential) is emitted here, after
MONGO_PASSWORD; an inline-credential one reaches the pod from the app Secret instead.
User and authSource are mongodb.auth.usernames[0] / databases[0]; the host tracks the subchart's
Bitnami fullname. Input (dict): context (root .).
*/}}
{{- define "bank-transfer.mongoEnv" -}}
{{- $ctx := .context -}}
{{- $mongo := default dict $ctx.Values.mongodb -}}
{{- $mongoAuth := default dict $mongo.auth -}}
{{- $mongoFullname := include "common.names.dependency.fullname" (dict "chartName" "mongodb" "chartValues" $mongo "context" $ctx) -}}
{{- $internal := eq (include "bank-transfer.mongoInternal" $ctx) "true" -}}
{{- $uri := $ctx.Values.bankTransfer.secrets.MONGO_URI | default "" -}}
{{- $ref := contains "$(" $uri -}}
{{- if not $ctx.Values.bankTransfer.useExistingSecret }}
{{- if or (and $internal (not $uri)) (and $ref (or $internal $mongoAuth.existingSecret)) }}
- name: MONGO_PASSWORD
  valueFrom:
    secretKeyRef:
      name: {{ $mongoAuth.existingSecret | default $mongoFullname }}
      key: mongodb-passwords
{{- end }}
{{- if $ref }}
- name: MONGO_URI
  value: {{ $uri | quote }}
{{- else if and $internal (not $uri) }}
- name: MONGO_URI
  value: {{ printf "mongodb://%s:$(MONGO_PASSWORD)@%s.%s.svc.cluster.local:27017/?authSource=%s" (first $mongoAuth.usernames) $mongoFullname (include "global.namespace" $ctx) (first $mongoAuth.databases) | quote }}
{{- end }}
{{- end }}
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
Optional signed licence file: the Secret is mounted as a DIRECTORY at
/etc/lerian/license (never subPath, so rotations propagate).
*/}}
{{- define "bank-transfer.licenseSecret" -}}
{{- ((.Values.bankTransfer.licenseFile | default dict).existingSecret | default "") -}}
{{- end }}

{{/*
LICENSE_KEY as the app receives it from values (secrets, else extraEnvVars). The
PreSync migrator cannot read the app Secret yet, so the hook Secret below copies it.
*/}}
{{- define "bank-transfer.licenseKeyValue" -}}
{{- ((.Values.bankTransfer.secrets | default dict).LICENSE_KEY | default (get (.Values.bankTransfer.extraEnvVars | default dict) "LICENSE_KEY") | default "" | toString) -}}
{{- end }}

{{- define "bank-transfer.licenseHookName" -}}
{{- printf "%s-license-hook" (include "bank-transfer.fullname" . | trunc 50 | trimSuffix "-") -}}
{{- end }}

{{- define "bank-transfer.licenseFileMount" -}}
{{- if include "bank-transfer.licenseSecret" . }}
- name: license-file
  mountPath: /etc/lerian/license
  readOnly: true
{{- end }}
{{- end }}

{{- define "bank-transfer.licenseFileVolume" -}}
{{- with include "bank-transfer.licenseSecret" . }}
- name: license-file
  secret:
    secretName: {{ . | quote }}
    items:
      - key: license
        path: license
{{- end }}
{{- end }}
