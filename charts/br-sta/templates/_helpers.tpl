{{/*
Expand the name of the chart.
*/}}
{{- define "br-sta.name" -}}
{{- default "br-sta" .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Base fully qualified name. The shared ConfigMap and Secret use it verbatim; each
component appends its own suffix (br-sta-manager, br-sta-worker, ...).
*/}}
{{- define "br-sta.fullname" -}}
{{- default (include "br-sta.name" .) .Values.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create chart name and version as used by the chart label.
*/}}
{{- define "br-sta.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Expand the namespace of the release. Overridable for multi-namespace layouts.
*/}}
{{- define "global.namespace" -}}
{{- default .Release.Namespace .Values.namespaceOverride | trunc 63 | trimSuffix "-" -}}
{{- end }}

{{/*
Name of the service account to use (shared by every workload of the release).
*/}}
{{- define "br-sta.serviceAccountName" -}}
{{- if .Values.serviceAccount.create }}
{{- default (include "br-sta.fullname" .) .Values.serviceAccount.name }}
{{- else }}
{{- default "default" .Values.serviceAccount.name }}
{{- end }}
{{- end }}

{{/*
br-sta.componentFullname — "<fullname>-<component>". Input: dict root, component.
*/}}
{{- define "br-sta.componentFullname" -}}
{{- printf "%s-%s" (include "br-sta.fullname" .root | trunc 50 | trimSuffix "-") .component | trunc 63 | trimSuffix "-" -}}
{{- end }}

{{/*
br-sta.managerServiceName — the manager Service name: manager.service.name when
set (e.g. to keep a pre-existing in-cluster address), else <fullname>-manager.
*/}}
{{- define "br-sta.managerServiceName" -}}
{{- (.Values.manager.service | default dict).name | default (include "br-sta.componentFullname" (dict "root" . "component" "manager")) | trunc 63 | trimSuffix "-" -}}
{{- end }}

{{/*
br-sta.managerPort — the port the manager container listens on (SERVER_ADDRESS
and containerPort). manager.containerPort, else manager.service.port, else 4028.
*/}}
{{- define "br-sta.managerPort" -}}
{{- .Values.manager.containerPort | default (.Values.manager.service | default dict).port | default 4028 -}}
{{- end }}

{{/*
Selector labels for one component (stable across image bumps). Each component
selects only its own pods, so the manager PDB never matches a Job or the worker.
Input: dict root, component.
*/}}
{{- define "br-sta.selectorLabels" -}}
app.kubernetes.io/name: {{ include "br-sta.name" .root }}
app.kubernetes.io/instance: {{ .root.Release.Name }}
app.kubernetes.io/component: {{ .component }}
{{- end }}

{{/*
Common labels for one component. Input: dict root, component.
*/}}
{{- define "br-sta.labels" -}}
helm.sh/chart: {{ include "br-sta.chart" .root }}
{{ include "br-sta.selectorLabels" . }}
app.kubernetes.io/version: {{ .root.Chart.AppVersion | quote }}
app.kubernetes.io/managed-by: {{ .root.Release.Service }}
{{- end }}

{{/*
Labels for the shared (component-less) ConfigMap / Secret / ServiceAccount.
*/}}
{{- define "br-sta.sharedLabels" -}}
helm.sh/chart: {{ include "br-sta.chart" . }}
app.kubernetes.io/name: {{ include "br-sta.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{/*
Labels for a bootstrap Job: its OWN app.kubernetes.io/name, so no component
selector (Deployment, PDB) ever matches its pods. Input: dict root, name, component.
*/}}
{{- define "br-sta.jobLabels" -}}
helm.sh/chart: {{ include "br-sta.chart" .root }}
app.kubernetes.io/name: {{ .name }}
app.kubernetes.io/instance: {{ .root.Release.Name }}
app.kubernetes.io/managed-by: {{ .root.Release.Service }}
app.kubernetes.io/component: {{ .component }}
{{- end }}

{{/*
br-sta.secretName — the shared app Secret (chart-managed, or the operator's).
*/}}
{{- define "br-sta.secretName" -}}
{{- $c := .Values.common -}}
{{- if $c.useExistingSecret -}}
{{- required "\n\nERROR: br-sta: common.existingSecretName must be set when common.useExistingSecret is true.\n" $c.existingSecretName -}}
{{- else -}}
{{- include "br-sta.fullname" . -}}
{{- end -}}
{{- end }}

{{/*
br-sta.jobName — "<base>-<hash8>": a bootstrap Job named after a hash of its own
spec. A changed spec (new image tag, new bucket list) is a NEW Job, so the
immutable spec.template never blocks an upgrade, and an unchanged spec keeps
its name (no re-run). Input: dict base, spec (the rendered spec string).
*/}}
{{- define "br-sta.jobName" -}}
{{- printf "%s-%s" (.base | trunc 54 | trimSuffix "-") (.spec | sha256sum | trunc 8) -}}
{{- end }}

{{/*
Collapse-aware subchart resource name. Kept as a 1-line alias to the library
helper so bundled-subchart Secret/Service names follow the Bitnami rule.
*/}}
{{- define "common.names.dependency.fullname" -}}
{{- include "lerian-common.dependency.fullname" . -}}
{{- end -}}

{{/*
==============================================================================
Bundled-subchart state. `enabled` uses the nil-aware comparison from the chart
standard (an explicit `false` must not coerce back to true).
  postgresEnabled / valkeyEnabled: the subchart renders (host derivation).
  postgresInternal / valkeyInternal: the app reads the subchart Secret.
==============================================================================
*/}}
{{- define "br-sta.postgresEnabled" -}}
{{- $pg := .Values.postgresql | default dict -}}
{{- ternary "true" "false" (eq (toString $pg.enabled) "true") -}}
{{- end -}}

{{- define "br-sta.valkeyEnabled" -}}
{{- $vk := .Values.valkey | default dict -}}
{{- ternary "true" "false" (eq (toString $vk.enabled) "true") -}}
{{- end -}}

{{- define "br-sta.postgresInternal" -}}
{{- $pg := .Values.postgresql | default dict -}}
{{- ternary "true" "false" (and (eq (toString $pg.enabled) "true") (not $pg.external)) -}}
{{- end -}}

{{- define "br-sta.valkeyInternal" -}}
{{- $vk := .Values.valkey | default dict -}}
{{- $vkAuth := $vk.auth | default dict -}}
{{- ternary "true" "false" (and (eq (toString $vk.enabled) "true") (not $vk.external) (ne (toString $vkAuth.enabled) "false")) -}}
{{- end -}}

{{/*
Bundled SeaweedFS (seaweedfs subchart). The subchart names its Services after
`seaweedfs.name` (nameOverride | "seaweedfs", NOT release-prefixed) and deploys
into the release namespace.
*/}}
{{- define "br-sta.seaweedfsEnabled" -}}
{{- ternary "true" "false" (eq (toString (.Values.seaweedfs | default dict).enabled) "true") -}}
{{- end -}}

{{- define "br-sta.seaweedfsName" -}}
{{- $sw := .Values.seaweedfs | default dict -}}
{{- default "seaweedfs" $sw.nameOverride | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{- define "br-sta.seaweedfsS3Endpoint" -}}
{{- $sw := .Values.seaweedfs | default dict -}}
{{- $s3 := $sw.s3 | default dict -}}
{{- $filerS3 := ($sw.filer | default dict).s3 | default dict -}}
{{- $port := ternary ($s3.port | default 8333) ($filerS3.port | default 8333) (eq (toString $s3.enabled) "true") -}}
{{- printf "http://%s-s3.%s.svc.cluster.local:%v" (include "br-sta.seaweedfsName" .) .Release.Namespace $port -}}
{{- end -}}

{{/*
Bundled Redpanda (redpanda subchart). It names its Services after
fullnameOverride, else the RELEASE name (no suffix). Internal Kafka listener
port = listeners.kafka.port (9093).
*/}}
{{- define "br-sta.redpandaEnabled" -}}
{{- ternary "true" "false" (eq (toString (.Values.redpandaBundle | default dict).enabled) "true") -}}
{{- end -}}

{{- define "br-sta.redpandaBrokers" -}}
{{- $rp := .Values.redpanda | default dict -}}
{{- $name := $rp.fullnameOverride | default .Release.Name | trunc 63 | trimSuffix "-" -}}
{{- $port := (($rp.listeners | default dict).kafka | default dict).port | default 9093 -}}
{{- printf "%s.%s.svc.cluster.local.:%v" $name .Release.Namespace $port -}}
{{- end -}}

{{/*
Bundled mock STA server (templates/bundle/mock-sta.yaml).
mockStaHost: the host[:port] the STA client dials (port omitted on 80, the
scheme default for http).
*/}}
{{- define "br-sta.mockStaEnabled" -}}
{{- ternary "true" "false" (eq (toString (.Values.mockSta | default dict).enabled) "true") -}}
{{- end -}}

{{- define "br-sta.mockStaHost" -}}
{{- $port := toString ((.Values.mockSta.service | default dict).port | default 80) -}}
{{- $host := printf "%s.%s.svc.cluster.local" (include "br-sta.componentFullname" (dict "root" . "component" "mock-sta")) (include "global.namespace" .) -}}
{{- if eq $port "80" -}}{{- $host -}}{{- else -}}{{- printf "%s:%s" $host $port -}}{{- end -}}
{{- end -}}

{{/*
br-sta.streamingGlobal — the global.streaming block handed to
lerian-common.streaming.env. With the bundled Redpanda on and no
global.streaming.brokers, it injects the derived brokers at the global tier, so
common.configmap.STREAMING_BROKERS still wins and an explicit global value is
untouched.
*/}}
{{- define "br-sta.streamingGlobal" -}}
{{- $gs := deepCopy (((.Values.global | default dict).streaming) | default dict) -}}
{{- if and (eq (include "br-sta.redpandaEnabled" .) "true") (not $gs.brokers) -}}
{{- $_ := set $gs "brokers" (include "br-sta.redpandaBrokers" .) -}}
{{- end -}}
{{- toYaml $gs -}}
{{- end -}}

{{/*
br-sta.saslUserFromSecret — "true" when STREAMING_SASL_USERNAME is NOT set in the
ConfigMap / global.streaming but the Secret carries it (common.secrets, or an
operator Secret via common.useExistingSecret).
*/}}
{{- define "br-sta.saslUserFromSecret" -}}
{{- $cm := .Values.common.configmap | default dict -}}
{{- $g := (.Values.global | default dict).streaming | default dict -}}
{{- $inCm := or (hasKey $cm "STREAMING_SASL_USERNAME") $g.saslUsername -}}
{{- $inSecret := or (index (.Values.common.secrets | default dict) "STREAMING_SASL_USERNAME") .Values.common.useExistingSecret -}}
{{- if and (not $inCm) $inSecret -}}true{{- else -}}false{{- end -}}
{{- end -}}

{{/*
br-sta.podEnvList — one component's explicit pod `env:` entries on top of
envFrom, as a YAML list: one secretKeyRef entry per common.secretRefs.<KEY>
({name, key[, optional]}), sorted by KEY, followed by that component's
extraEnvVars verbatim. extraEnvVars wins on a name clash (the secretRefs entry
is dropped, so server-side apply never sees a duplicate). Every consumer that
inspects "what reaches the pod explicitly" reads this list through
br-sta.componentExtraEnv. Input: dict root, component (manager | worker), skip
(opt: names the chart already emits as explicit env — br-sta.appEnv's
subchart-single-sourced passwords — whose secretRefs entry is dropped too).
*/}}
{{- define "br-sta.podEnvList" -}}
{{- $extra := (index .root.Values .component | default dict).extraEnvVars | default list -}}
{{- $names := dict -}}
{{- range $extra -}}{{- if .name -}}{{- $_ := set $names .name true -}}{{- end -}}{{- end -}}
{{- range (.skip | default list) -}}{{- $_ := set $names . true -}}{{- end -}}
{{- $out := list -}}
{{- $refs := .root.Values.common.secretRefs | default dict -}}
{{- range $k := keys $refs | sortAlpha -}}
{{- $r := index $refs $k | default dict -}}
{{- if not (hasKey $names $k) -}}
{{- if or (not $r.name) (not $r.key) -}}
{{- fail (printf "\n\nERROR: br-sta: common.secretRefs.%s needs both name and key (the Kubernetes Secret and its data key).\n" $k) -}}
{{- end -}}
{{- $ref := dict "name" $r.name "key" $r.key -}}
{{- if hasKey $r "optional" -}}{{- $_ := set $ref "optional" $r.optional -}}{{- end -}}
{{- $out = append $out (dict "name" $k "valueFrom" (dict "secretKeyRef" $ref)) -}}
{{- end -}}
{{- end -}}
{{- toYaml (concat $out $extra) -}}
{{- end -}}

{{/*
br-sta.migrationsPgRef — the {name, key[, optional]} secretKeyRef the migrations
Job reads POSTGRES_PASSWORD from when common.secretRefs.POSTGRES_PASSWORD is set,
so the Job follows the same credential as the app pods; "" otherwise. It yields
to the stronger migration sources (migrations.useExistingSecret, the Postgres
subchart Secret, migrations.postgres.password). The referenced Secret is
operator-managed: it must exist before the pre-install/PreSync hook runs.
*/}}
{{- define "br-sta.migrationsPgRef" -}}
{{- $r := index (.Values.common.secretRefs | default dict) "POSTGRES_PASSWORD" | default dict -}}
{{- $pgAuth := (.Values.postgresql | default dict).auth | default dict -}}
{{- $pgFromSubchart := or (eq (include "br-sta.postgresInternal" .) "true") $pgAuth.existingSecret -}}
{{- $mpPw := ((.Values.migrations | default dict).postgres | default dict).password -}}
{{- if and $r.name $r.key (not .Values.migrations.useExistingSecret) (not $pgFromSubchart) (not $mpPw) -}}
{{- $ref := dict "name" $r.name "key" $r.key -}}
{{- if hasKey $r "optional" -}}{{- $_ := set $ref "optional" $r.optional -}}{{- end -}}
{{- toYaml $ref -}}
{{- end -}}
{{- end -}}

{{/*
br-sta.componentExtraEnv — one component's explicit pod env (br-sta.podEnvList:
common.secretRefs + extraEnvVars) as a YAML map {NAME: value}, with
"__valueFrom__" for entries sourced via valueFrom.
Input: dict root, component (manager | worker).
*/}}
{{- define "br-sta.componentExtraEnv" -}}
{{- $out := dict -}}
{{- range (include "br-sta.podEnvList" . | fromYamlArray) -}}
{{- if .name -}}
{{- if hasKey . "valueFrom" -}}
{{- $_ := set $out .name "__valueFrom__" -}}
{{- else -}}
{{- $_ := set $out .name (toString (.value | default "")) -}}
{{- end -}}
{{- end -}}
{{- end -}}
{{- toYaml $out -}}
{{- end -}}

{{/*
br-sta.extraEnv — the extraEnvVars entries that reach EVERY enabled app pod:
the intersection of manager.extraEnvVars and worker.extraEnvVars (only the
enabled components count). Both binaries read the same configuration, so a
key set on one pod only must not satisfy the fail-fast gates (nor suppress the
chart's own Secret copy) for the other, and every pod must carry the SAME
value (a mismatch — e.g. an empty literal on one pod — does not count, and the
migrations Job never inherits a conflicting setting). Output: YAML map {NAME: value | "__valueFrom__"}.
*/}}
{{- define "br-sta.extraEnv" -}}
{{- $maps := list -}}
{{- range $comp := list "manager" "worker" -}}
{{- if (index $.Values $comp | default dict).enabled -}}
{{- $maps = append $maps (include "br-sta.componentExtraEnv" (dict "root" $ "component" $comp) | fromYaml | default dict) -}}
{{- end -}}
{{- end -}}
{{- $out := dict -}}
{{- if $maps -}}
{{- range $k, $v := first $maps -}}
{{- $inAll := true -}}
{{- range $m := rest $maps -}}
{{- if not (hasKey $m $k) -}}{{- $inAll = false -}}
{{- else if ne (toString (index $m $k)) (toString $v) -}}{{- $inAll = false -}}
{{- end -}}
{{- end -}}
{{- if $inAll -}}{{- $_ := set $out $k $v -}}{{- end -}}
{{- end -}}
{{- end -}}
{{- toYaml $out -}}
{{- end -}}

{{/*
br-sta.provided — "true" when env KEY reaches the pods from ANY source: the
resolved ConfigMap value passed in (value), common.secrets.<KEY>, or an
extraEnvVars entry every enabled app pod receives (br-sta.extraEnv). Inputs:
context, key, value (opt).
*/}}
{{- define "br-sta.provided" -}}
{{- $ctx := .context -}}
{{- $x := include "br-sta.extraEnv" $ctx | fromYaml -}}
{{- $s := $ctx.Values.common.secrets | default dict -}}
{{- if or (trim (toString (.value | default ""))) (index $s .key) (index $x .key) -}}
true
{{- end -}}
{{- end -}}

{{/*
br-sta.envName — the deployment environment, single-sourced for ENV_NAME and
the default OTEL_RESOURCE_DEPLOYMENT_ENVIRONMENT. Precedence:
common.configmap.ENV_NAME > global.env.name > "production". The app's production
gates fire on exactly "production" (fail-closed default).
*/}}
{{- define "br-sta.envName" -}}
{{- include "lerian-common.globalValue" (dict "context" . "configmap" (.Values.common.configmap | default dict) "block" "env" "field" "name" "nativeKey" "ENV_NAME" "default" "production") -}}
{{- end -}}

{{/*
br-sta.devClass — "true" when the env name is one of the app's
development-class names (the image's development class: development, develop,
dev, local, test; case-insensitive). Only there does the app accept
PLUGIN_AUTH_ENABLED=false, and only there does the chart render its dev-only
bundles.
*/}}
{{- define "br-sta.devClass" -}}
{{- $env := lower (trim (include "br-sta.envName" .)) -}}
{{- ternary "true" "false" (has $env (list "development" "develop" "dev" "local" "test")) -}}
{{- end -}}

{{/*
br-sta.production — "true" when ENV_NAME is exactly "production": the app's
production validators (TLS, license, mandatory audit transport, transfer bucket)
key off that literal.
*/}}
{{- define "br-sta.production" -}}
{{- ternary "true" "false" (eq (include "br-sta.envName" .) "production") -}}
{{- end -}}

{{- define "br-sta.isTrue" -}}
{{- ternary "true" "false" (has (toString .) (list "true" "1" "t" "T" "TRUE" "True")) -}}
{{- end -}}

{{- /* lib-commons commons/security.go parseBool: trim, lower-case, true|1|yes|on. For keys the image reads there. */ -}}
{{- define "br-sta.libTrue" -}}
{{- ternary "true" "false" (has (lower (trim (toString .))) (list "true" "1" "yes" "on")) -}}
{{- end -}}

{{- define "br-sta.multiTenantEnabled" -}}
{{- $cm := .Values.common.configmap | default dict -}}
{{- include "br-sta.isTrue" (include "lerian-common.globalValue" (dict "context" . "configmap" $cm "block" "multiTenant" "field" "enabled" "nativeKey" "MULTI_TENANT_ENABLED" "default" "false")) -}}
{{- end -}}

{{/*
br-sta.authEnabled — PLUGIN_AUTH_ENABLED. configmap > global.auth.enabled >
"false" in a development-class environment, "true" everywhere else. The app
refuses a blank value, so the chart always renders one.
*/}}
{{- define "br-sta.authEnabled" -}}
{{- $cm := .Values.common.configmap | default dict -}}
{{- $default := ternary "false" "true" (eq (include "br-sta.devClass" .) "true") -}}
{{- include "lerian-common.globalValue" (dict "context" . "configmap" $cm "block" "auth" "field" "enabled" "nativeKey" "PLUGIN_AUTH_ENABLED" "default" $default) -}}
{{- end -}}

{{/*
br-sta.postgres — the resolved primary Postgres connection as YAML
{host, port, user, name, ssl}, shared by the app ConfigMap and the migrations
Job so the two can never drift. Mask precedence (lerian-common.datastore.value):
configmap.POSTGRES_* > common.datastores.postgres > global.datastores.postgres
> global.cloud preset > default. The host defaults to the bundled subchart
Service only when postgresql.enabled; ssl defaults to "disable" for the bundled
(plaintext) subchart and "require" otherwise. The database/user default to
br_sta: the migration runner only accepts [a-zA-Z_][a-zA-Z0-9_]* database names.
*/}}
{{- define "br-sta.postgres" -}}
{{- $cm := .Values.common.configmap | default dict -}}
{{- $ded := .Values.common.datastores | default dict -}}
{{- $dv := "lerian-common.datastore.value" -}}
{{- $bundled := eq (include "br-sta.postgresEnabled" .) "true" -}}
{{- $hostDefault := "" -}}
{{- if $bundled -}}
{{- $hostDefault = printf "%s.%s.svc.cluster.local." (include "common.names.dependency.fullname" (dict "chartName" "postgresql" "chartValues" .Values.postgresql "context" .)) (include "global.namespace" .) -}}
{{- end -}}
host: {{ include $dv (dict "context" . "dedicated" $ded "configmap" $cm "type" "postgres" "field" "host" "nativeKey" "POSTGRES_HOST" "default" $hostDefault) | quote }}
port: {{ include $dv (dict "context" . "dedicated" $ded "configmap" $cm "type" "postgres" "field" "port" "nativeKey" "POSTGRES_PORT" "default" "5432") | quote }}
user: {{ include $dv (dict "context" . "dedicated" $ded "configmap" $cm "type" "postgres" "field" "user" "nativeKey" "POSTGRES_USER" "default" "br_sta") | quote }}
name: {{ include $dv (dict "context" . "dedicated" $ded "configmap" $cm "type" "postgres" "field" "name" "nativeKey" "POSTGRES_NAME" "default" "br_sta") | quote }}
ssl: {{ include $dv (dict "context" . "dedicated" $ded "configmap" $cm "type" "postgres" "field" "ssl" "nativeKey" "POSTGRES_SSLMODE" "default" (ternary "disable" "require" $bundled)) | quote }}
{{- end -}}

{{/*
br-sta.minImage — the first image that serves HEALTH_PORT through commons/health
(the first release candidate; a beta of the same version compares below it, so
the preset refuses a beta).
*/}}
{{- define "br-sta.minImage" -}}1.5.0-rc.6{{- end -}}

{{/*
br-sta.minMultiTenantImage — the first image that isolates tenants: rc.6 and rc.7
do not read MULTI_TENANT_ENABLED (they boot single-tenant), rc.8 and rc.9 refuse
it outside development, rc.10 binds each client's database and streaming.
*/}}
{{- define "br-sta.minMultiTenantImage" -}}1.5.0-rc.10{{- end -}}

{{/* br-sta.minKMSImage — the first image that accepts MASTER_KEY_PROVIDER=aws-kms (1.6.x refuses any provider but envvar at boot). */}}
{{- define "br-sta.minKMSImage" -}}1.7.0-beta.8{{- end -}}

{{/* br-sta.managerTag / br-sta.workerTag — the image tag each component runs (root context). */}}
{{- define "br-sta.managerTag" -}}{{ .Values.manager.image.tag | default .Chart.AppVersion }}{{- end -}}
{{- define "br-sta.workerTag" -}}{{ .Values.worker.image.tag | default .Values.manager.image.tag | default .Chart.AppVersion }}{{- end -}}

{{/* br-sta.isSemver — "true" when the tag (a string) is SemVer. */}}
{{- define "br-sta.isSemver" -}}{{- if regexMatch "^v?[0-9]+\\.[0-9]+\\.[0-9]+(-[0-9A-Za-z.-]+)?(\\+[0-9A-Za-z.-]+)?$" (toString .) -}}true{{- end -}}{{- end -}}

{{/* br-sta.tagBelow — "true" when dict tag is SemVer and sorts below dict min; a non-SemVer tag never is. A "@digest" suffix is ignored. */}}
{{- define "br-sta.tagBelow" -}}
{{- $t := first (splitList "@" (toString .tag)) -}}
{{- if and (include "br-sta.isSemver" $t) (lt ((semver $t).Compare (semver .min)) 0) -}}true{{- end -}}
{{- end -}}

{{/*
br-sta.health — the health preset (lerian-common.health) of one component, read
with fromYaml: probes, HEALTH_PORT 8099, drain, grace, rollout strategy, HPA
floor, PDB policy and the manager's `health` Service port. The preset refuses
probes, grace and HEALTH_PORT / SHUTDOWN_* in the values. Input: dict root,
component (manager | worker).
*/}}
{{- define "br-sta.health" -}}
{{- $v := .root.Values -}}
{{- if eq .component "manager" -}}
{{- include "lerian-common.health" (dict "name" "br-sta-manager" "component" $v.manager "health" $v.manager.health "port" (include "br-sta.managerPort" .root) "minImage" (include "br-sta.minImage" .root) "replicas" $v.manager.replicaCount "autoscaling" $v.manager.autoscaling) -}}
{{- else -}}
{{- include "lerian-common.health" (dict "name" "br-sta-worker" "component" $v.worker "health" $v.worker.health "minImage" (include "br-sta.minImage" .root)) -}}
{{- end -}}
{{- end -}}

{{/*
br-sta.allowInsecureTLS — lib-commons' plaintext bypass for Postgres.
configmap > common.security.allowInsecureTls > "true" only with the bundled
(plaintext) Postgres, else "false".
*/}}
{{- define "br-sta.allowInsecureTLS" -}}
{{- $cm := .Values.common.configmap | default dict -}}
{{- include "lerian-common.cfgValue" (dict "configmap" $cm "nativeKey" "ALLOW_INSECURE_TLS" "params" .Values.common.security "field" "allowInsecureTls" "default" (include "br-sta.postgresEnabled" .)) -}}
{{- end -}}

{{/*
br-sta.allowInsecureRedis — the lib's plaintext bypass for the installation's
Valkey. configmap > common.security.allowInsecureRedis > "true" only with the
bundled (plaintext) Valkey, else "false": the image dials TLS unless it is true.
*/}}
{{- define "br-sta.allowInsecureRedis" -}}
{{- $cm := .Values.common.configmap | default dict -}}
{{- $e := toString (index (include "br-sta.extraEnv" . | fromYaml) "ALLOW_INSECURE_REDIS" | default "") -}}
{{- if and $e (ne $e "__valueFrom__") -}}{{- $e -}}{{- else -}}
{{- include "lerian-common.cfgValue" (dict "configmap" $cm "nativeKey" "ALLOW_INSECURE_REDIS" "params" .Values.common.security "field" "allowInsecureRedis" "default" (include "br-sta.valkeyEnabled" .)) -}}
{{- end -}}
{{- end -}}

{{/*
br-sta.kv — emit ONE ConfigMap line resolved through lerian-common.cfgValue
(configmap.<k> > params.<f> > d). With opt=true the line is omitted when the
resolved value is empty (optional keys the app treats "unset" and "" alike,
whose envDefault must keep applying, or whose mere presence changes behavior).
Inputs (dict): cm, p (params map), f (field), k (env key), d (default), opt.
*/}}
{{- define "br-sta.kv" -}}
{{- $v := include "lerian-common.cfgValue" (dict "configmap" .cm "nativeKey" .k "params" .p "field" .f "default" (toString (.d | default ""))) -}}
{{- if or (not .opt) $v }}
{{ .k }}: {{ $v | quote }}
{{- end -}}
{{- end -}}

{{/*
br-sta.objectStorage — the resolved transfer + audit-export object storage as
YAML, plus the Reporter bucket (the ConfigMap only: the bucket Job never
creates it, the Reporter owns it). Shared by the ConfigMap and the Job. The audit-export endpoint,
region and path style default to the transfer ones (one S3 backend is the
common case); its bucket is separate. Server-side encryption defaults to AES256
for both buckets: the image refuses a blank value, and "none" outside a
development-class environment.
*/}}
{{- define "br-sta.objectStorage" -}}
{{- $cm := .Values.common.configmap | default dict -}}
{{- $ded := .Values.common.objectStorage | default dict -}}
{{- $sse := .Values.common.objectStorageSse | default dict -}}
{{- $osv := "lerian-common.objectStorage.value" -}}
{{- $bundled := eq (include "br-sta.seaweedfsEnabled" .) "true" -}}
{{- $epDefault := ternary (include "br-sta.seaweedfsS3Endpoint" .) "" $bundled -}}
{{- $ep := include $osv (dict "context" . "dedicated" $ded "configmap" $cm "name" "sta" "field" "endpoint" "nativeKey" "TRANSFER_S3_ENDPOINT" "default" $epDefault) -}}
{{- $region := include $osv (dict "context" . "dedicated" $ded "configmap" $cm "name" "sta" "field" "region" "nativeKey" "TRANSFER_S3_REGION" "default" "us-east-1") -}}
{{- $path := include $osv (dict "context" . "dedicated" $ded "configmap" $cm "name" "sta" "field" "usePathStyle" "nativeKey" "TRANSFER_S3_PATH_STYLE" "default" (ternary "true" "false" $bundled)) -}}
transferBucket: {{ include $osv (dict "context" . "dedicated" $ded "configmap" $cm "name" "sta" "field" "bucket" "nativeKey" "TRANSFER_OBJECT_STORAGE_BUCKET" "default" "") | quote }}
reporterBucket: {{ include $osv (dict "context" . "dedicated" $ded "configmap" $cm "name" "reporter" "field" "bucket" "nativeKey" "REPORTER_OBJECT_STORAGE_BUCKET" "default" "") | quote }}
transferEndpoint: {{ $ep | quote }}
transferRegion: {{ $region | quote }}
transferPathStyle: {{ $path | quote }}
transferSse: {{ include "lerian-common.cfgValue" (dict "configmap" $cm "nativeKey" "TRANSFER_OBJECT_STORAGE_SSE_ALGORITHM" "params" $sse "field" "transfer" "default" "AES256") | quote }}
auditBucket: {{ include $osv (dict "context" . "dedicated" $ded "configmap" $cm "name" "staAuditExports" "field" "bucket" "nativeKey" "AUDIT_EXPORT_GENERATOR_S3_BUCKET" "default" "") | quote }}
auditEndpoint: {{ include $osv (dict "context" . "dedicated" $ded "configmap" $cm "name" "staAuditExports" "field" "endpoint" "nativeKey" "AUDIT_EXPORT_GENERATOR_S3_ENDPOINT" "default" $ep) | quote }}
auditRegion: {{ include $osv (dict "context" . "dedicated" $ded "configmap" $cm "name" "staAuditExports" "field" "region" "nativeKey" "AUDIT_EXPORT_GENERATOR_S3_REGION" "default" $region) | quote }}
auditPathStyle: {{ include $osv (dict "context" . "dedicated" $ded "configmap" $cm "name" "staAuditExports" "field" "usePathStyle" "nativeKey" "AUDIT_EXPORT_GENERATOR_S3_PATH_STYLE" "default" $path) | quote }}
auditSse: {{ include "lerian-common.cfgValue" (dict "configmap" $cm "nativeKey" "AUDIT_EXPORT_GENERATOR_S3_SSE_ALGORITHM" "params" $sse "field" "auditExports" "default" "AES256") | quote }}
{{- end -}}

{{/*
br-sta.licenseFileSecret — the Secret holding a signed licence file under the key
`license`, "" when unset. Mounted as a directory (never subPath, so a rotation
propagates) at /etc/lerian/license; LICENSE_FILE_PATH points at its `license` key
and wins over LICENSE_KEY.
*/}}
{{- define "br-sta.licenseFileSecret" -}}
{{- ((.Values.common.licenseFile | default dict).existingSecret) | default "" -}}
{{- end -}}

{{/*
br-sta.valkeyCaSecret — {name, key} of the Secret holding the Valkey CA PEM, YAML,
"" when unset. Mounted at /etc/br-sta/tls/valkey-ca.pem, the path the image reads;
without it system trust applies.
*/}}
{{- define "br-sta.valkeyCaSecret" -}}
{{- $r := (.Values.common.redis | default dict).caSecret | default dict -}}
{{- if $r.name -}}
{{- dict "name" $r.name "key" ($r.key | default "ca.pem") | toYaml -}}
{{- end -}}
{{- end -}}

{{/*
br-sta.podVolumes / br-sta.podVolumeMounts — the licence-file and Valkey CA
Secrets, then the component's extraVolumes / extraVolumeMounts, as YAML lists
("" when none). Input: dict root, component (manager | worker).
*/}}
{{- define "br-sta.podVolumes" -}}
{{- $out := list -}}
{{- with include "br-sta.licenseFileSecret" .root -}}
{{- $out = append $out (dict "name" "license-file" "secret" (dict "secretName" . "items" (list (dict "key" "license" "path" "license")))) -}}
{{- end -}}
{{- with include "br-sta.valkeyCaSecret" .root | fromYaml -}}
{{- $out = append $out (dict "name" "valkey-ca" "secret" (dict "secretName" .name "items" (list (dict "key" .key "path" "valkey-ca.pem")))) -}}
{{- end -}}
{{- $out = concat $out ((index .root.Values .component).extraVolumes | default list) -}}
{{- if $out -}}{{- toYaml $out -}}{{- end -}}
{{- end -}}

{{- define "br-sta.podVolumeMounts" -}}
{{- $out := list -}}
{{- if include "br-sta.licenseFileSecret" .root -}}
{{- $out = append $out (dict "name" "license-file" "mountPath" "/etc/lerian/license" "readOnly" true) -}}
{{- end -}}
{{- if include "br-sta.valkeyCaSecret" .root -}}
{{- $out = append $out (dict "name" "valkey-ca" "mountPath" "/etc/br-sta/tls" "readOnly" true) -}}
{{- end -}}
{{- $out = concat $out ((index .root.Values .component).extraVolumeMounts | default list) -}}
{{- if $out -}}{{- toYaml $out -}}{{- end -}}
{{- end -}}

{{/*
br-sta.configmapData — every SHARED app env key the chart models (manager +
worker), as ConfigMap `data` lines (blank lines are dropped by the caller).
Dependency connections go through the lerian-common masks/env helpers; every
other key goes through lerian-common.cfgValue (via br-sta.kv). A key the image
does not read is not modeled. Contract source: the br-sta image 1.5
(internal/bootstrap config and config/.env.example).
*/}}
{{- define "br-sta.configmapData" -}}
{{- $ := . -}}
{{- $c := .Values.common -}}
{{- $cm := $c.configmap | default dict -}}
{{- $dv := "lerian-common.datastore.value" -}}
{{- $kv := "br-sta.kv" -}}
{{- $dsDed := $c.datastores | default dict -}}
{{- $envName := include "br-sta.envName" . -}}
{{- $mtOn := eq (include "br-sta.multiTenantEnabled" .) "true" -}}
{{- $pg := include "br-sta.postgres" . | fromYaml -}}
{{- $os := include "br-sta.objectStorage" . | fromYaml -}}
{{- $mockOn := eq (include "br-sta.mockStaEnabled" .) "true" -}}
# --- Application -------------------------------------------------------------
ENV_NAME: {{ $envName | quote }}
{{ include $kv (dict "cm" $cm "p" $c.app "f" "logLevel" "k" "LOG_LEVEL" "d" "info") }}
{{ include $kv (dict "cm" $cm "p" $c.app "f" "systemplaneEnabled" "k" "SYSTEMPLANE_ENABLED" "d" "false") }}
{{ include $kv (dict "cm" $cm "p" $c.app "f" "infraConnectTimeoutSec" "k" "INFRA_CONNECT_TIMEOUT_SEC" "d" "30") }}
{{ include $kv (dict "cm" $cm "p" $c.app "f" "circuitBreakerEnabled" "k" "CIRCUIT_BREAKER_ENABLED" "d" "false") }}
{{ include $kv (dict "cm" $cm "p" $c.app "f" "configApiEnabled" "k" "CONFIG_API_ENABLED" "opt" true) }}
# --- HTTP server + CORS --------------------------------------------------------
{{ include $kv (dict "cm" $cm "p" $c.server "f" "address" "k" "SERVER_ADDRESS" "d" (printf "0.0.0.0:%v" (include "br-sta.managerPort" .))) }}
{{ include $kv (dict "cm" $cm "p" $c.server "f" "bodyLimitBytes" "k" "HTTP_BODY_LIMIT_BYTES" "d" "104857600") }}
{{ include $kv (dict "cm" $cm "p" $c.server "f" "tlsTerminatedUpstream" "k" "TLS_TERMINATED_UPSTREAM" "d" "false") }}
{{ include $kv (dict "cm" $cm "p" $c.server "f" "tlsCertFile" "k" "SERVER_TLS_CERT_FILE" "opt" true) }}
{{ include $kv (dict "cm" $cm "p" $c.server "f" "tlsKeyFile" "k" "SERVER_TLS_KEY_FILE" "opt" true) }}
{{ include $kv (dict "cm" $cm "p" $c.server "f" "trustedProxies" "k" "SERVER_TRUSTED_PROXIES" "d" "") }}
{{ include $kv (dict "cm" $cm "p" $c.cors "f" "allowedOrigins" "k" "CORS_ALLOWED_ORIGINS" "d" "") }}
{{ include $kv (dict "cm" $cm "p" $c.cors "f" "allowedMethods" "k" "CORS_ALLOWED_METHODS" "d" "GET,POST,PUT,PATCH,DELETE,OPTIONS") }}
{{ include $kv (dict "cm" $cm "p" $c.cors "f" "allowedHeaders" "k" "CORS_ALLOWED_HEADERS" "d" "Origin,Content-Type,Accept,Authorization,X-Request-ID,X-Idempotency") }}
{{ include $kv (dict "cm" $cm "p" $c.cors "f" "exposeHeaders" "k" "CORS_EXPOSE_HEADERS" "d" "") }}
{{ include $kv (dict "cm" $cm "p" $c.cors "f" "allowCredentials" "k" "CORS_ALLOW_CREDENTIALS" "d" "false") }}
# --- lib-commons security toggles -------------------------------------------
ALLOW_INSECURE_TLS: {{ include "br-sta.allowInsecureTLS" . | quote }}
ALLOW_INSECURE_REDIS: {{ include "br-sta.allowInsecureRedis" . | quote }}
{{ include $kv (dict "cm" $cm "p" $c.security "f" "allowCorsWildcard" "k" "ALLOW_CORS_WILDCARD" "opt" true) }}
{{ include $kv (dict "cm" $cm "p" $c.security "f" "allowInsecureOtel" "k" "ALLOW_INSECURE_OTEL" "opt" true) }}
# --- License (lib-license-go); LICENSE_KEY lives in the Secret ------------------
{{- if include "br-sta.licenseFileSecret" . }}
LICENSE_FILE_PATH: "/etc/lerian/license/license"
{{- end }}
# --- Multi-tenant (lerian-common.multiTenant.env; secrets via multiTenant.secret) --
MULTI_TENANT_ENABLED: {{ include "lerian-common.globalValue" (dict "context" $ "configmap" $cm "block" "multiTenant" "field" "enabled" "nativeKey" "MULTI_TENANT_ENABLED" "default" "false") | quote }}
{{- /* Tenant-manager client tuning as grouped params (common.multiTenant.*): the
   library helper reads only native keys, so a set field is injected as its
   native key unless common.configmap already carries it (native still wins). */}}
{{- $mtCm := deepCopy $cm }}
{{- range $pair := list (list "maxTenantPools" "MULTI_TENANT_MAX_TENANT_POOLS") (list "idleTimeoutSec" "MULTI_TENANT_IDLE_TIMEOUT_SEC") (list "timeoutSec" "MULTI_TENANT_TIMEOUT") (list "cacheTtlSec" "MULTI_TENANT_CACHE_TTL_SEC") (list "connectionsCheckIntervalSec" "MULTI_TENANT_CONNECTIONS_CHECK_INTERVAL_SEC") (list "circuitBreakerThreshold" "MULTI_TENANT_CIRCUIT_BREAKER_THRESHOLD") (list "circuitBreakerTimeoutSec" "MULTI_TENANT_CIRCUIT_BREAKER_TIMEOUT_SEC") (list "allowInsecureHttp" "MULTI_TENANT_ALLOW_INSECURE_HTTP") }}
{{- if and (hasKey ($c.multiTenant | default dict) (index $pair 0)) (not (hasKey $cm (index $pair 1))) }}
{{- $_ := set $mtCm (index $pair 1) (toString (index $c.multiTenant (index $pair 0))) }}
{{- end }}
{{- end }}
{{ include "lerian-common.multiTenant.env" (dict "context" $ "configmap" $mtCm "enabled" $mtOn "requiredUrl" true "requiredRedisHost" true "emitRedis" true "emitRedisCaCert" true "emitPool" true "emitCache" true "emitAllowInsecure" true) }}
# --- PostgreSQL: the installation's database in both modes (lerian-common.datastore.value) --
POSTGRES_HOST: {{ $pg.host | quote }}
POSTGRES_PORT: {{ $pg.port | quote }}
POSTGRES_USER: {{ $pg.user | quote }}
POSTGRES_NAME: {{ $pg.name | quote }}
POSTGRES_SSLMODE: {{ $pg.ssl | quote }}
{{ include $kv (dict "cm" $cm "p" $c.postgres "f" "maxOpenConns" "k" "POSTGRES_MAX_OPEN_CONNS" "d" "25") }}
{{ include $kv (dict "cm" $cm "p" $c.postgres "f" "maxIdleConns" "k" "POSTGRES_MAX_IDLE_CONNS" "d" "5") }}
{{ include $kv (dict "cm" $cm "p" $c.postgres "f" "connMaxLifetimeMins" "k" "POSTGRES_CONN_MAX_LIFETIME_MINS" "d" "30") }}
{{ include $kv (dict "cm" $cm "p" $c.postgres "f" "connMaxIdleTimeMins" "k" "POSTGRES_CONN_MAX_IDLE_TIME_MINS" "d" "5") }}
{{ include $kv (dict "cm" $cm "p" $c.postgres "f" "connectTimeoutSec" "k" "POSTGRES_CONNECT_TIMEOUT_SEC" "d" "10") }}
{{- $replicaHost := include $dv (dict "context" $ "dedicated" $dsDed "configmap" $cm "type" "postgres" "field" "replicaHost" "nativeKey" "POSTGRES_REPLICA_HOST" "default" "") }}
{{- if $replicaHost }}
POSTGRES_REPLICA_HOST: {{ $replicaHost | quote }}
POSTGRES_REPLICA_PORT: {{ include $dv (dict "context" $ "dedicated" $dsDed "configmap" $cm "type" "postgres" "field" "port" "nativeKey" "POSTGRES_REPLICA_PORT" "default" $pg.port) | quote }}
POSTGRES_REPLICA_USER: {{ include $dv (dict "context" $ "dedicated" $dsDed "configmap" $cm "type" "postgres" "field" "user" "nativeKey" "POSTGRES_REPLICA_USER" "default" $pg.user) | quote }}
POSTGRES_REPLICA_NAME: {{ (hasKey $cm "POSTGRES_REPLICA_NAME" | ternary (index $cm "POSTGRES_REPLICA_NAME") $pg.name) | quote }}
POSTGRES_REPLICA_SSLMODE: {{ include $dv (dict "context" $ "dedicated" $dsDed "configmap" $cm "type" "postgres" "field" "ssl" "nativeKey" "POSTGRES_REPLICA_SSLMODE" "default" $pg.ssl) | quote }}
{{- end }}
# --- Valkey (lerian-common.datastore.value); REDIS_PASSWORD lives in the Secret ------
{{- $redisHostDefault := "" }}
{{- if eq (include "br-sta.valkeyEnabled" .) "true" }}
{{- $redisHostDefault = printf "%s-primary.%s.svc.cluster.local.:6379" (include "common.names.dependency.fullname" (dict "chartName" "valkey" "chartValues" .Values.valkey "context" .)) (include "global.namespace" .) }}
{{- end }}
REDIS_HOST: {{ include $dv (dict "context" $ "dedicated" $dsDed "configmap" $cm "type" "redis" "field" "host" "nativeKey" "REDIS_HOST" "default" $redisHostDefault) | quote }}
# --- Streaming: business facts on lerian.streaming.br-sta (lerian-common.streaming.env); always on --
{{- /* lib-streaming (v4, internal/kafkasec) reads STREAMING_TOPIC_AUTO_PROVISION
   straight from the env at producer Build — both binaries: it tries to create the
   app's own topics (lerian.streaming.br-sta + .dlq); a denied CreateTopics is a
   WARN, never a boot failure. false for brokers provisioned through IaC. */}}
STREAMING_TOPIC_AUTO_PROVISION: {{ include "lerian-common.globalValue" (dict "context" $ "configmap" $cm "block" "streaming" "field" "topicAutoProvision" "nativeKey" "STREAMING_TOPIC_AUTO_PROVISION" "default" "true") | quote }}
{{ include $kv (dict "cm" $cm "p" $c.streaming "f" "cloudeventsSource" "k" "STREAMING_CLOUDEVENTS_SOURCE" "opt" true) }}
{{ include $kv (dict "cm" $cm "p" $c.streaming "f" "clientId" "k" "STREAMING_CLIENT_ID" "opt" true) }}
{{ include $kv (dict "cm" $cm "p" $c.streaming "f" "cbFailureRatio" "k" "STREAMING_CB_FAILURE_RATIO" "opt" true) }}
{{ include $kv (dict "cm" $cm "p" $c.streaming "f" "cbMinRequests" "k" "STREAMING_CB_MIN_REQUESTS" "opt" true) }}
{{ include $kv (dict "cm" $cm "p" $c.streaming "f" "cbTimeoutSec" "k" "STREAMING_CB_TIMEOUT_S" "opt" true) }}
{{ include $kv (dict "cm" $cm "p" $c.streaming "f" "closeTimeoutSec" "k" "STREAMING_CLOSE_TIMEOUT_S" "opt" true) }}
{{- /* STREAMING_SASL_USERNAME may live in the Secret (common.secrets or an existing
   Secret): the library requires it in the ConfigMap/global when a mechanism is set,
   so it is fed a placeholder and that line is dropped — the Secret value is what
   the pods see. */}}
{{- $strmCm := deepCopy $cm }}
{{- $userFromSecret := eq (include "br-sta.saslUserFromSecret" .) "true" }}
{{- if $userFromSecret }}{{- $_ := set $strmCm "STREAMING_SASL_USERNAME" "from-secret" }}{{- end }}
{{- $strmOut := include "lerian-common.streaming.env" (dict "context" (dict "Values" (dict "global" (dict "streaming" (include "br-sta.streamingGlobal" . | fromYaml)))) "enabled" true "configmap" $strmCm) }}
{{- if $userFromSecret }}{{- $strmOut = regexReplaceAll "(?m)^STREAMING_SASL_USERNAME: .*$" $strmOut "" }}{{- end }}
{{ $strmOut }}
{{- /* Multi-tenant without static brokers: lerian-common.streaming.env emits nothing, but the
   tenant producer still reads these two from the pod env. */}}
{{- if and $mtOn (not (contains "STREAMING_BROKERS:" $strmOut)) }}
STREAMING_TLS_ENABLED: {{ include "lerian-common.globalValue" (dict "context" $ "configmap" $cm "block" "streaming" "field" "tlsEnabled" "nativeKey" "STREAMING_TLS_ENABLED" "default" "false") | quote }}
STREAMING_SASL_ALLOW_PLAINTEXT: {{ include "lerian-common.globalValue" (dict "context" $ "configmap" $cm "block" "streaming" "field" "saslAllowPlaintext" "nativeKey" "STREAMING_SASL_ALLOW_PLAINTEXT" "default" "false") | quote }}
{{- end }}
# --- Inbound auth (plugin-access-manager); the app refuses a blank switch --------
PLUGIN_AUTH_ENABLED: {{ include "br-sta.authEnabled" . | quote }}
PLUGIN_AUTH_HOST: {{ include "lerian-common.globalValue" (dict "context" $ "configmap" $cm "block" "auth" "field" "host" "nativeKey" "PLUGIN_AUTH_HOST" "default" "") | quote }}
{{ include $kv (dict "cm" $cm "p" $c.auth "f" "trustedProxies" "k" "TRUSTED_PROXIES" "d" "") }}
# --- Access-manager declaration publisher (lib-auth, manager only) ----------------
{{ include $kv (dict "cm" $cm "p" $c.identity "f" "declarationEnabled" "k" "IDP_DECLARATION_ENABLED" "d" "false") }}
{{ include $kv (dict "cm" $cm "p" $c.identity "f" "host" "k" "IDP_HOST" "opt" true) }}
{{ include $kv (dict "cm" $cm "p" $c.identity "f" "m2mClientId" "k" "IDP_M2M_CLIENT_ID" "opt" true) }}
# --- OpenTelemetry (lerian-common.otel.env) ------------------------------------
{{ include "lerian-common.otel.env" (dict "context" $ "configmap" $cm "enabledDefault" "false" "endpointDefault" "localhost:4317" "deploymentEnvironmentDefault" $envName) }}
{{ include $kv (dict "cm" $cm "p" $c.observability "f" "serviceName" "k" "OTEL_RESOURCE_SERVICE_NAME" "opt" true) }}
{{ include $kv (dict "cm" $cm "p" $c.observability "f" "libraryName" "k" "OTEL_LIBRARY_NAME" "opt" true) }}
# --- Swagger (the app forces it off in production) ----------------------------
{{ include $kv (dict "cm" $cm "p" $c.swagger "f" "enabled" "k" "SWAGGER_ENABLED" "d" "false") }}
{{ include $kv (dict "cm" $cm "p" $c.swagger "f" "host" "k" "SWAGGER_HOST" "opt" true) }}
{{ include $kv (dict "cm" $cm "p" $c.swagger "f" "schemes" "k" "SWAGGER_SCHEMES" "opt" true) }}
# --- Credential envelope encryption; MASTER_KEYS lives in the Secret ------------
{{ include $kv (dict "cm" $cm "p" $c.credentials "f" "masterKeyVersion" "k" "MASTER_KEY_VERSION" "d" "v1") }}
# --- BACEN upstream + STA client redirect (dev/test mock only) -----------------
{{ include $kv (dict "cm" $cm "p" $c.bacen "f" "environment" "k" "BACEN_ENVIRONMENT" "d" "homologation") }}
{{- /* A set STA_* key activates the app's mock profile (and relaxes the production
   trust-store readiness gate), so they render only when set or derived from the
   bundled mock. */}}
{{ include $kv (dict "cm" $cm "p" $c.sta "f" "scheme" "k" "STA_SCHEME" "d" (ternary "http" "" $mockOn) "opt" true) }}
{{ include $kv (dict "cm" $cm "p" $c.sta "f" "fileHost" "k" "STA_FILE_HOST" "d" (ternary (include "br-sta.mockStaHost" .) "" $mockOn) "opt" true) }}
{{ include $kv (dict "cm" $cm "p" $c.sta "f" "passwordHost" "k" "STA_PASSWORD_HOST" "d" (ternary (include "br-sta.mockStaHost" .) "" $mockOn) "opt" true) }}
# --- BACEN transfers + object storage (lerian-common.objectStorage.value); keys in the Secret --
TRANSFER_OBJECT_STORAGE_BUCKET: {{ $os.transferBucket | quote }}
REPORTER_OBJECT_STORAGE_BUCKET: {{ $os.reporterBucket | quote }}
TRANSFER_S3_ENDPOINT: {{ $os.transferEndpoint | quote }}
TRANSFER_S3_REGION: {{ $os.transferRegion | quote }}
TRANSFER_S3_PATH_STYLE: {{ $os.transferPathStyle | quote }}
TRANSFER_OBJECT_STORAGE_SSE_ALGORITHM: {{ $os.transferSse | quote }}
{{ include $kv (dict "cm" $cm "p" $c.transfer "f" "schedulerEnabled" "k" "TRANSFER_SCHEDULER_ENABLED" "d" "true") }}
{{ include $kv (dict "cm" $cm "p" $c.transfer "f" "inboundEnabled" "k" "TRANSFER_INBOUND_ENABLED" "d" "false") }}
{{ include $kv (dict "cm" $cm "p" $c.transfer "f" "maxFileSizeBytes" "k" "TRANSFER_MAX_FILE_SIZE_BYTES" "opt" true) }}
{{ include $kv (dict "cm" $cm "p" $c.transfer "f" "inboundMaxFileSizeBytes" "k" "TRANSFER_INBOUND_MAX_FILE_SIZE_BYTES" "opt" true) }}
{{ include $kv (dict "cm" $cm "p" $c.transfer "f" "inboundExtractMaxExpansionRatio" "k" "TRANSFER_INBOUND_EXTRACT_MAX_EXPANSION_RATIO" "opt" true) }}
{{ include $kv (dict "cm" $cm "p" $c.transfer "f" "inboundExtractMaxExtractedBytes" "k" "TRANSFER_INBOUND_EXTRACT_MAX_EXTRACTED_BYTES" "opt" true) }}
{{ include $kv (dict "cm" $cm "p" $c.transfer "f" "chunkSizeBytes" "k" "TRANSFER_CHUNK_SIZE_BYTES" "opt" true) }}
{{ include $kv (dict "cm" $cm "p" $c.transfer "f" "maxAttempts" "k" "TRANSFER_MAX_ATTEMPTS" "opt" true) }}
{{ include $kv (dict "cm" $cm "p" $c.transfer "f" "ttlHours" "k" "TRANSFER_TTL_HOURS" "opt" true) }}
{{ include $kv (dict "cm" $cm "p" $c.transfer "f" "pollIntervalSeconds" "k" "TRANSFER_POLL_INTERVAL_SECONDS" "opt" true) }}
{{ include $kv (dict "cm" $cm "p" $c.transfer "f" "workerConcurrency" "k" "TRANSFER_WORKER_CONCURRENCY" "opt" true) }}
{{- /* The manager serves audit-export downloads from the bucket the worker writes. */}}
AUDIT_EXPORT_GENERATOR_S3_BUCKET: {{ $os.auditBucket | quote }}
AUDIT_EXPORT_GENERATOR_S3_ENDPOINT: {{ $os.auditEndpoint | quote }}
AUDIT_EXPORT_GENERATOR_S3_REGION: {{ $os.auditRegion | quote }}
AUDIT_EXPORT_GENERATOR_S3_PATH_STYLE: {{ $os.auditPathStyle | quote }}
AUDIT_EXPORT_GENERATOR_S3_SSE_ALGORITHM: {{ $os.auditSse | quote }}
{{- end -}}

{{/*
br-sta.workerConfigmapData — the worker-only keys, rendered into the worker
ConfigMap that envFrom loads AFTER the shared one (a key here wins for the
worker). Every job toggle is explicit so the worker's behavior is readable from
the rendered ConfigMap; tuning knobs are emitted only when set (the app
envDefaults apply otherwise).
*/}}
{{- define "br-sta.workerConfigmapData" -}}
{{- $w := .Values.worker -}}
{{- $cm := $w.configmap | default dict -}}
{{- $kv := "br-sta.kv" -}}
# --- Main port bind (WorkerMode: /health and /version; readiness is on HEALTH_PORT) --
{{ include $kv (dict "cm" $cm "p" dict "f" "address" "k" "SERVER_ADDRESS" "d" (printf "0.0.0.0:%v" ($w.port | default 4029))) }}
# --- Scheduler (leader-gated BACEN verdict polling + maintenance jobs) -----------
{{- $s := $w.scheduler | default dict }}
{{ include $kv (dict "cm" $cm "p" $s "f" "enabled" "k" "SCHEDULER_ENABLED" "d" "true") }}
{{ include $kv (dict "cm" $cm "p" $s "f" "leaderTtlSeconds" "k" "SCHEDULER_LEADER_TTL_SECONDS" "opt" true) }}
{{ include $kv (dict "cm" $cm "p" $s "f" "heartbeatSeconds" "k" "SCHEDULER_HEARTBEAT_SECONDS" "opt" true) }}
{{ include $kv (dict "cm" $cm "p" $s "f" "retentionIntervalHours" "k" "SCHEDULER_RETENTION_INTERVAL_HOURS" "opt" true) }}
{{ include $kv (dict "cm" $cm "p" $s "f" "quarantineRetentionDays" "k" "SCHEDULER_QUARANTINE_RETENTION_DAYS" "opt" true) }}
{{ include $kv (dict "cm" $cm "p" $s "f" "filingSweepEnabled" "k" "SCHEDULER_FILING_SWEEP_ENABLED" "d" "false") }}
{{ include $kv (dict "cm" $cm "p" $s "f" "filingSweepIntervalMinutes" "k" "SCHEDULER_FILING_SWEEP_INTERVAL_MINUTES" "opt" true) }}
{{ include $kv (dict "cm" $cm "p" $s "f" "filingSweepAgeMinutes" "k" "SCHEDULER_FILING_SWEEP_AGE_MINUTES" "opt" true) }}
{{ include $kv (dict "cm" $cm "p" $s "f" "filingSweepBatchLimit" "k" "SCHEDULER_FILING_SWEEP_BATCH_LIMIT" "opt" true) }}
{{ include $kv (dict "cm" $cm "p" $w.credentials "f" "recoveryOnBoot" "k" "CREDENTIALS_RECOVERY_ON_BOOT" "d" "true") }}
# --- Audit hash-chain verifier + export generator ---------------------------------
{{- $av := $w.auditVerifier | default dict }}
{{ include $kv (dict "cm" $cm "p" $av "f" "enabled" "k" "AUDIT_VERIFIER_ENABLED" "d" "true") }}
{{ include $kv (dict "cm" $cm "p" $av "f" "intervalHours" "k" "AUDIT_VERIFIER_INTERVAL_HOURS" "opt" true) }}
{{ include $kv (dict "cm" $cm "p" $av "f" "sampleRows" "k" "AUDIT_VERIFIER_SAMPLE_ROWS" "opt" true) }}
{{- $ae := $w.auditExportGenerator | default dict }}
{{ include $kv (dict "cm" $cm "p" $ae "f" "intervalSec" "k" "AUDIT_EXPORT_GENERATOR_INTERVAL_SEC" "opt" true) }}
{{ include $kv (dict "cm" $cm "p" $ae "f" "batchSize" "k" "AUDIT_EXPORT_GENERATOR_BATCH_SIZE" "opt" true) }}
{{ include $kv (dict "cm" $cm "p" $ae "f" "objectPrefix" "k" "AUDIT_EXPORT_GENERATOR_OBJECT_PREFIX" "opt" true) }}
{{- end -}}

{{/*
br-sta.secretData — the chart-modeled Secret keys (stringData lines).
Infra passwords are written only for EXTERNAL infra without an
<subchart>.auth.existingSecret (the bundled Bitnami path is single-sourced from
the subchart Secret via secretKeyRef on the Deployments). Streaming and
multi-tenant keys come from the lerian-common companion helpers, which also fail
fast when a required one is missing. Production keeps these in a Secret the chart
does not own (common.secretRefs or common.useExistingSecret).
*/}}
{{- define "br-sta.secretData" -}}
{{- $c := .Values.common -}}
{{- $s := $c.secrets | default dict -}}
{{- $cm := $c.configmap | default dict -}}
{{- $x := include "br-sta.extraEnv" . | fromYaml -}}
{{- $pgAuth := (.Values.postgresql | default dict).auth | default dict -}}
{{- $vkAuth := (.Values.valkey | default dict).auth | default dict -}}
{{- $pgInternal := eq (include "br-sta.postgresInternal" .) "true" -}}
{{- $vkInternal := eq (include "br-sta.valkeyInternal" .) "true" -}}
{{- if and (not $pgInternal) (not $pgAuth.existingSecret) $s.POSTGRES_PASSWORD }}
POSTGRES_PASSWORD: {{ $s.POSTGRES_PASSWORD | quote }}
{{- end }}
{{- if and (not $vkInternal) (not $vkAuth.existingSecret) $s.REDIS_PASSWORD }}
REDIS_PASSWORD: {{ $s.REDIS_PASSWORD | quote }}
{{- end }}
{{- range $k := list "POSTGRES_REPLICA_PASSWORD" "MASTER_KEYS" "LICENSE_KEY" "AWS_ACCESS_KEY_ID" "AWS_SECRET_ACCESS_KEY" "IDP_M2M_CLIENT_SECRET" }}
{{- with index $s $k }}
{{ $k }}: {{ . | quote }}
{{- end }}
{{- end }}
{{- /* Streaming SASL password / CA cert, with the mechanism and username resolved
   with the same configmap-over-global precedence as the ConfigMap. When the
   password already reaches the pods as an explicit extraEnvVars entry, the
   helper's fail-fast is skipped and only the CA is copied here. */}}
{{- $gs := (.Values.global | default dict).streaming | default dict }}
{{- $saslMech := $gs.saslMechanism | default "" }}
{{- if hasKey $cm "STREAMING_SASL_MECHANISM" }}{{- $saslMech = index $cm "STREAMING_SASL_MECHANISM" }}{{- end }}
{{- $saslUser := $gs.saslUsername | default "" }}
{{- if hasKey $cm "STREAMING_SASL_USERNAME" }}{{- $saslUser = index $cm "STREAMING_SASL_USERNAME" }}{{- end }}
{{- if hasKey $x "STREAMING_SASL_PASSWORD" }}
{{- with $s.STREAMING_TLS_CA_CERT }}
STREAMING_TLS_CA_CERT: {{ . | quote }}
{{- end }}
{{- else }}
{{- if eq (include "br-sta.saslUserFromSecret" .) "true" }}{{- $saslUser = "from-secret" }}{{- end }}
{{ include "lerian-common.streaming.secret" (dict "context" . "secrets" $s "secretName" (include "br-sta.fullname" .) "valuesPrefix" "common.secrets." "mode" "stringData" "enabled" true "useExistingSecret" false "saslMechanism" $saslMech "saslUsername" $saslUser) }}
{{- end }}
{{- /* Multi-tenant service API key (required when MT is on) + tenant Redis password. */}}
{{- $mtOn := eq (include "br-sta.multiTenantEnabled" .) "true" }}
{{- if hasKey $x "MULTI_TENANT_SERVICE_API_KEY" }}
{{- with $s.MULTI_TENANT_REDIS_PASSWORD }}
MULTI_TENANT_REDIS_PASSWORD: {{ . | quote }}
{{- end }}
{{- else }}
{{ include "lerian-common.multiTenant.secret" (dict "context" . "secrets" $s "secretName" (include "br-sta.fullname" .) "valuesPrefix" "common.secrets." "mode" "stringData" "enabled" $mtOn "useExistingSecret" false) }}
{{- end }}
{{- end -}}

{{/*
br-sta.required — fail with an actionable message when KEY does not reach the
pods from any source. Inputs: context, key, value (resolved ConfigMap value,
opt), secret (bool: the key is a credential, so useExistingSecret satisfies it),
why (condition text), set (where to set it).
*/}}
{{- define "br-sta.required" -}}
{{- $ctx := .context -}}
{{- $key := .key -}}
{{- /* An explicit empty literal in a pod's extraEnvVars overrides every other
   source for that pod (env beats envFrom), so it is a missing value there. */ -}}
{{- range $comp := list "manager" "worker" -}}
{{- if (index $ctx.Values $comp | default dict).enabled -}}
{{- $cx := include "br-sta.componentExtraEnv" (dict "root" $ctx "component" $comp) | fromYaml | default dict -}}
{{- if and (hasKey $cx $key) (not (trim (toString (index $cx $key)))) -}}
{{- fail (printf "\n\nERROR: br-sta: %s is set to an empty value in %s.extraEnvVars, which overrides the ConfigMap/Secret for that pod.\n  set: a non-empty value (or remove the entry)\n" $key $comp) -}}
{{- end -}}
{{- end -}}
{{- end -}}
{{- $skip := and .secret $ctx.Values.common.useExistingSecret -}}
{{- if and (not $skip) (not (include "br-sta.provided" (dict "context" $ctx "key" .key "value" .value))) -}}
{{- fail (printf "\n\nERROR: br-sta: %s is required %s.\n  set: %s\n  (or pass it as an extraEnvVars entry on BOTH manager and worker%s)\n" .key .why .set (ternary " / via common.useExistingSecret" "" (eq (toString .secret) "true"))) -}}
{{- end -}}
{{- end -}}

{{/*
br-sta.bundleGuard — the Redpanda bundle (single plaintext broker) and the mock
STA server (a BACEN stand-in) are dev-only and refused outside a
development-class environment. The postgresql / valkey / seaweedfs bundles are
allowed, as in the sibling charts, but NOTES.txt warns.
*/}}
{{- define "br-sta.bundleGuard" -}}
{{- if ne (include "br-sta.devClass" .) "true" -}}
{{- $bad := list -}}
{{- if eq (include "br-sta.redpandaEnabled" .) "true" -}}{{- $bad = append $bad "redpandaBundle / redpanda (single broker, no TLS, no SASL)" -}}{{- end -}}
{{- if eq (include "br-sta.mockStaEnabled" .) "true" -}}{{- $bad = append $bad "mockSta (a BACEN STA simulator: transfers would never reach BACEN)" -}}{{- end -}}
{{- if $bad -}}
{{- fail (printf "\n\nERROR: br-sta: dev-only bundle enabled outside a development-class environment (ENV_NAME=%q):\n  - %s\n  Use an external Kafka/Redpanda (global.streaming) and the real BACEN STA, or set global.env.name to development|develop|dev|local|test for a dev install (values-dev.yaml).\n" (include "br-sta.envName" .) (join "\n  - " $bad)) -}}
{{- end -}}
{{- end -}}
{{- end -}}

{{/*
br-sta.sensitiveKeys — the credentials: they live in a Secret (common.secrets for
development, common.secretRefs / common.useExistingSecret elsewhere), never in a
ConfigMap or as a literal extraEnvVars value.
*/}}
{{- define "br-sta.sensitiveKeys" -}}
{{- list "POSTGRES_PASSWORD" "POSTGRES_REPLICA_PASSWORD" "REDIS_PASSWORD" "MASTER_KEYS" "LICENSE_KEY" "STREAMING_SASL_PASSWORD" "STREAMING_TLS_CA_CERT" "MULTI_TENANT_SERVICE_API_KEY" "MULTI_TENANT_REDIS_PASSWORD" "AWS_ACCESS_KEY_ID" "AWS_SECRET_ACCESS_KEY" "IDP_M2M_CLIENT_SECRET" | toJson -}}
{{- end -}}

{{/*
br-sta.validate — fail-fast gates mirroring the image's boot validation
(internal/bootstrap config_validation.go, config_auth_switch.go,
config_object_sse.go, config_streaming.go, config_multitenant.go,
tls_enforcement.go, valkey.go), so a values mistake fails the render instead of
CrashLooping the pods. Invoked from the shared ConfigMap.
*/}}
{{- define "br-sta.validate" -}}
{{- $ := . -}}
{{- $c := .Values.common -}}
{{- $s := $c.secrets | default dict -}}
{{- include "br-sta.bundleGuard" . -}}
{{- range $k := include "br-sta.sensitiveKeys" . | fromJsonArray -}}
{{- if hasKey ($c.configmap | default dict) $k -}}
{{- fail (printf "\n\nERROR: br-sta: %s is a credential: it cannot be set in common.configmap (a ConfigMap is plaintext).\n  set: common.secretRefs.%s (a Secret the chart does not own), common.useExistingSecret, or common.secrets.%s for development\n" $k $k $k) -}}
{{- end -}}
{{- if hasKey ($.Values.worker.configmap | default dict) $k -}}
{{- fail (printf "\n\nERROR: br-sta: %s is a credential: it cannot be set in worker.configmap (a ConfigMap is plaintext).\n  set: common.secretRefs.%s, common.useExistingSecret, or common.secrets.%s for development\n" $k $k $k) -}}
{{- end -}}
{{- range $comp := list "manager" "worker" -}}
{{- range $e := (index $.Values $comp).extraEnvVars | default list -}}
{{- if and (eq $e.name $k) (hasKey $e "value") -}}
{{- fail (printf "\n\nERROR: br-sta: %s is a credential: %s.extraEnvVars must reference a Secret (valueFrom), not carry a literal value.\n  set: common.secretRefs.%s or common.useExistingSecret\n" $k $comp $k) -}}
{{- end -}}
{{- end -}}
{{- end -}}
{{- end -}}
{{- $data := include "br-sta.configmapData" . | fromYaml -}}
{{- $req := "br-sta.required" -}}
{{- $prod := eq (include "br-sta.production" .) "true" -}}
{{- $devClass := eq (include "br-sta.devClass" .) "true" -}}
{{- $envName := include "br-sta.envName" . -}}
{{- $mtOn := eq (include "br-sta.multiTenantEnabled" .) "true" -}}
{{- $isTrue := "br-sta.isTrue" -}}
{{- /* The image reads these as true or false only (lib-commons SetConfigFromEnvVars, no case folding, no 1/t). The chart takes only the exact strings, so its own branches read the same value the pod does. */ -}}
{{- $telemetryEnv := include "lerian-common.globalValue" (dict "context" . "configmap" ($c.configmap | default dict) "block" "observability" "field" "enabled" "nativeKey" "ENABLE_TELEMETRY" "default" "false") -}}
{{- range $k := list "MULTI_TENANT_ENABLED" "STREAMING_TLS_ENABLED" "STREAMING_SASL_ALLOW_PLAINTEXT" "MULTI_TENANT_ALLOW_INSECURE_HTTP" "MULTI_TENANT_REDIS_TLS" "IDP_DECLARATION_ENABLED" "STREAMING_TOPIC_AUTO_PROVISION" "ENABLE_TELEMETRY" -}}
{{- $bv := toString (ternary $telemetryEnv (index $data $k | default "") (eq $k "ENABLE_TELEMETRY")) -}}
{{- if not (has $bv (list "" "true" "false")) -}}
{{- fail (printf "\n\nERROR: br-sta: %s must be exactly true or false (got %q): the image reads no 1, t or uppercase spelling, and the chart takes no padded one.\n" $k $bv) -}}
{{- end -}}
{{- end -}}
{{- /* Inbound auth switch. */ -}}
{{- $auth := toString (index $data "PLUGIN_AUTH_ENABLED") -}}
{{- if not (has $auth (list "true" "false")) -}}
{{- fail (printf "\n\nERROR: br-sta: PLUGIN_AUTH_ENABLED must be exactly \"true\" or \"false\" (got %q).\n  set: global.auth.enabled\n" $auth) -}}
{{- end -}}
{{- if eq $auth "false" -}}
{{- if not $devClass -}}
{{- fail (printf "\n\nERROR: br-sta: PLUGIN_AUTH_ENABLED=false is only accepted in a development-class environment (development, develop, dev, local, test); ENV_NAME=%q.\n  set: global.auth.enabled=true + global.auth.host, or global.env.name for a dev install\n" $envName) -}}
{{- end -}}
{{- else -}}
{{- include $req (dict "context" $ "key" "PLUGIN_AUTH_HOST" "value" (index $data "PLUGIN_AUTH_HOST") "why" (printf "when PLUGIN_AUTH_ENABLED=true (the chart default outside a development-class environment; ENV_NAME=%q)" $envName) "set" "global.auth.host") -}}
{{- end -}}
{{- if and $mtOn (ne $auth "true") -}}
{{- fail "\n\nERROR: br-sta: PLUGIN_AUTH_ENABLED must be true when MULTI_TENANT_ENABLED=true.\n  set: global.auth.enabled=true + global.auth.host\n" -}}
{{- end -}}
{{- /* CORS origin "*": lib-commons' CORS middleware falls back to deny-all in silence
   unless ALLOW_CORS_WILDCARD=true. */ -}}
{{- if and (has "*" (splitList "," (nospace (toString (index $data "CORS_ALLOWED_ORIGINS"))))) (ne (include "br-sta.libTrue" (index $data "ALLOW_CORS_WILDCARD" | default "")) "true") -}}
{{- fail "\n\nERROR: br-sta: CORS_ALLOWED_ORIGINS is \"*\" without ALLOW_CORS_WILDCARD=true (lib-commons' CORS middleware would silently fall back to deny-all).\n  set: common.cors.allowedOrigins to the real origins (recommended), or common.security.allowCorsWildcard=true\n" -}}
{{- end -}}
{{- /* Server TLS: both files or neither. */ -}}
{{- if ne (empty (index $data "SERVER_TLS_CERT_FILE")) (empty (index $data "SERVER_TLS_KEY_FILE")) -}}
{{- fail "\n\nERROR: br-sta: SERVER_TLS_CERT_FILE and SERVER_TLS_KEY_FILE must be set together.\n  set: common.server.tlsCertFile + common.server.tlsKeyFile\n" -}}
{{- end -}}
{{- /* Valkey: the installation's, required in both modes; the image dials TLS unless ALLOW_INSECURE_REDIS. */ -}}
{{- /* A 1.0.x values file that sets a retired plaintext-Valkey key (REDIS_TLS) is ignored by the image, which dials TLS. */ -}}
{{- if ne (include "br-sta.libTrue" (include "br-sta.allowInsecureRedis" .)) "true" -}}
{{- range $p := list (list "global.datastores.redis.tls" (dig "datastores" "redis" "tls" "" (.Values.global | default dict))) (list "common.datastores.redis.tls" (dig "datastores" "redis" "tls" "" (.Values.common | default dict))) (list "common.configmap.REDIS_TLS" (dig "REDIS_TLS" "" ($c.configmap | default dict))) -}}
{{- $v := toString (index $p 1) -}}
{{- if and $v (ne (include $isTrue $v) "true") -}}
{{- fail (printf "\n\nERROR: br-sta: %s=%s is retired and ignored: the image dials TLS to Valkey unless ALLOW_INSECURE_REDIS is true, so a plaintext Valkey would stay unreachable while the pods report Ready.\n  set: common.security.allowInsecureRedis=true for a plaintext Valkey, or delete the key and use a TLS Valkey\n" (index $p 0) $v) -}}
{{- end -}}
{{- end -}}
{{- end -}}
{{- include $req (dict "context" $ "key" "REDIS_HOST" "value" (index $data "REDIS_HOST") "why" "in both tenancy modes (the installation's Valkey; or enable the bundled valkey subchart)" "set" "global.datastores.redis.host (host:port)") -}}
{{- $vkAuth := (.Values.valkey | default dict).auth | default dict -}}
{{- if not (or (eq (include "br-sta.valkeyInternal" .) "true") $vkAuth.existingSecret) -}}
{{- include $req (dict "context" $ "key" "REDIS_PASSWORD" "secret" true "why" "in both tenancy modes (the image refuses a blank password)" "set" "common.secrets.REDIS_PASSWORD (or common.secretRefs.REDIS_PASSWORD)") -}}
{{- end -}}
{{- /* Object-storage encryption: AES256 anywhere, none only in a development-class environment. */ -}}
{{- range $p := list (list "TRANSFER_OBJECT_STORAGE_SSE_ALGORITHM" "common.objectStorageSse.transfer") (list "AUDIT_EXPORT_GENERATOR_S3_SSE_ALGORITHM" "common.objectStorageSse.auditExports") -}}
{{- $sse := lower (trim (toString (index $data (index $p 0)))) -}}
{{- if not (has $sse (list "aes256" "none")) -}}
{{- fail (printf "\n\nERROR: br-sta: %s must be AES256 or none (got %q).\n  set: %s\n" (index $p 0) (toString (index $data (index $p 0))) (index $p 1)) -}}
{{- end -}}
{{- if and (eq $sse "none") (not $devClass) -}}
{{- fail (printf "\n\nERROR: br-sta: %s=none is only accepted in a development-class environment; ENV_NAME=%q.\n  set: %s=AES256\n" (index $p 0) $envName (index $p 1)) -}}
{{- end -}}
{{- end -}}
{{- /* Credential envelope encryption: envvar reads key material from MASTER_KEYS; aws-kms
   takes it from the KMS key of each institution and reads no MASTER_KEYS. The manager and the
   worker open the same stored credentials, so the provider keys have one source:
   common.configmap. Every other source is refused. */ -}}
{{- $kmsKeys := list "KMS_AWS_KEY_ROLE_ARN" "KMS_AWS_KEY_NAMESPACE" -}}
{{- range $k := prepend $kmsKeys "MASTER_KEY_PROVIDER" -}}
{{- range $src := list (list "worker.configmap" ($.Values.worker.configmap | default dict)) (list "common.secrets" $s) (list "common.secretRefs" ($c.secretRefs | default dict)) (list "manager extraEnvVars" (include "br-sta.componentExtraEnv" (dict "root" $ "component" "manager") | fromYaml | default dict)) (list "worker extraEnvVars" (include "br-sta.componentExtraEnv" (dict "root" $ "component" "worker") | fromYaml | default dict)) -}}
{{- if hasKey (index $src 1) $k -}}
{{- fail (printf "\n\nERROR: br-sta: %s is not accepted in %s.\n  set it in common.configmap\n" $k (index $src 0)) -}}
{{- end -}}
{{- end -}}
{{- end -}}
{{- $provider := toString (index ($c.configmap | default dict) "MASTER_KEY_PROVIDER" | default "") -}}
{{- if not (has $provider (list "" "envvar" "aws-kms")) -}}
{{- fail (printf "\n\nERROR: br-sta: MASTER_KEY_PROVIDER must be envvar, aws-kms or blank (got %q).\n" $provider) -}}
{{- end -}}
{{- if eq $provider "aws-kms" -}}
{{- range $k := $kmsKeys -}}
{{- if not (trim (toString (index ($c.configmap | default dict) $k | default ""))) -}}
{{- fail (printf "\n\nERROR: br-sta: %s is required with MASTER_KEY_PROVIDER=aws-kms.\n  set: common.configmap.%s\n" $k $k) -}}
{{- end -}}
{{- end -}}
{{- range $comp := ternary (list "manager" "worker") (list "manager") $.Values.worker.enabled -}}
{{- $tag := include (printf "br-sta.%sTag" $comp) $ -}}
{{- if include "br-sta.tagBelow" (dict "tag" $tag "min" (include "br-sta.minKMSImage" $)) -}}
{{- fail (printf "\n\nERROR: br-sta: the %s image %s refuses to boot with MASTER_KEY_PROVIDER=aws-kms below %s.\n  set: %s.image.tag, or MASTER_KEY_PROVIDER=envvar\n" $comp $tag (include "br-sta.minKMSImage" $) $comp) -}}
{{- end -}}
{{- end -}}
{{- end -}}
{{- if ne $provider "aws-kms" -}}
{{- $keyVersion := trim (toString (index $data "MASTER_KEY_VERSION")) -}}
{{- if not $keyVersion -}}
{{- fail "\n\nERROR: br-sta: MASTER_KEY_VERSION is required (the active version inside MASTER_KEYS).\n  set: common.credentials.masterKeyVersion\n" -}}
{{- end -}}
{{- include $req (dict "context" $ "key" "MASTER_KEYS" "secret" true "why" "(the credential envelope-encryption key material: the manager aborts boot without it)" "set" "common.secrets.MASTER_KEYS (\"v1:<64 hex chars>\"), or common.secretRefs.MASTER_KEYS") -}}
{{- $mk := toString ($s.MASTER_KEYS | default "") -}}
{{- /* Shape check only on literal key material: an AVP <path:...> or any <placeholder>
   is resolved outside Helm. */ -}}
{{- if and $mk (not (contains "<" $mk)) (not $c.useExistingSecret) -}}
{{- $versions := list -}}
{{- range $entry := splitList "," $mk -}}
{{- $entry = trim $entry -}}
{{- if $entry -}}
{{- $parts := splitList ":" $entry -}}
{{- if or (lt (len $parts) 2) (not (trim (first $parts))) (not (trim (join ":" (rest $parts)))) -}}
{{- fail "\n\nERROR: br-sta: MASTER_KEYS must be a comma-separated list of \"version:key\" entries.\n  set: common.secrets.MASTER_KEYS\n" -}}
{{- end -}}
{{- $keyMaterial := trim (join ":" (rest $parts)) -}}
{{- if not (regexMatch "^([0-9a-fA-F]{2})+$" $keyMaterial) -}}
{{- fail (printf "\n\nERROR: br-sta: MASTER_KEYS entry %q is not hex-encoded key material. Generate one with: openssl rand -hex 32\n  set: common.secrets.MASTER_KEYS\n" (trim (first $parts))) -}}
{{- end -}}
{{- $versions = append $versions (trim (first $parts)) -}}
{{- end -}}
{{- end -}}
{{- if not (has $keyVersion $versions) -}}
{{- fail (printf "\n\nERROR: br-sta: MASTER_KEY_VERSION=%q must reference a key present in MASTER_KEYS (versions: %s).\n  set: common.credentials.masterKeyVersion or common.secrets.MASTER_KEYS\n" $keyVersion (join ", " $versions)) -}}
{{- end -}}
{{- end -}}
{{- end -}}
{{- /* The installation's Postgres, in both tenancy modes. */ -}}
{{- include $req (dict "context" $ "key" "POSTGRES_HOST" "value" (index $data "POSTGRES_HOST") "why" "in both tenancy modes (the installation's database; or enable the bundled postgresql subchart)" "set" "global.datastores.postgres.host") -}}
{{- $pgAuth := (.Values.postgresql | default dict).auth | default dict -}}
{{- $pgExternal := and (ne (include "br-sta.postgresInternal" .) "true") (not $pgAuth.existingSecret) -}}
{{- if $prod -}}
{{- if $pgExternal -}}
{{- include $req (dict "context" $ "key" "POSTGRES_PASSWORD" "secret" true "why" "in production (ENV_NAME=production)" "set" "common.secrets.POSTGRES_PASSWORD (or common.secretRefs.POSTGRES_PASSWORD)") -}}
{{- end -}}
{{- if eq (lower (toString (index $data "POSTGRES_SSLMODE"))) "disable" -}}
{{- fail "\n\nERROR: br-sta: POSTGRES_SSLMODE=disable is not allowed in production.\n  set: global.datastores.postgres.ssl (require | verify-ca | verify-full)\n" -}}
{{- end -}}
{{- if eq (lower (toString (index $data "POSTGRES_REPLICA_SSLMODE" | default ""))) "disable" -}}
{{- fail "\n\nERROR: br-sta: POSTGRES_REPLICA_SSLMODE=disable is not allowed in production.\n" -}}
{{- end -}}
{{- end -}}
{{- /* Transfer bucket: the worker needs it in every environment, the manager in production. */ -}}
{{- if or $prod .Values.worker.enabled -}}
{{- include $req (dict "context" $ "key" "TRANSFER_OBJECT_STORAGE_BUCKET" "value" (index $data "TRANSFER_OBJECT_STORAGE_BUCKET") "why" (ternary "in production (the bucket that holds both transfer directions)" "when the worker is enabled (it holds both transfer directions in every environment)" $prod) "set" "global.objectStorage.sta.bucket (or common.objectStorage.sta.bucket)") -}}
{{- end -}}
{{- /* Reporter bucket: the worker copies each approved artifact from it into the transfer bucket. */ -}}
{{- if .Values.worker.enabled -}}
{{- $key := "REPORTER_OBJECT_STORAGE_BUCKET" -}}
{{- $bucket := index $data $key -}}
{{- if and (not $c.useExistingSecret) (index $s $key) -}}{{- $bucket = index $s $key -}}{{- end -}}
{{- $workerConfig := .Values.worker.configmap | default dict -}}
{{- if hasKey $workerConfig $key -}}{{- $bucket = index $workerConfig $key -}}{{- end -}}
{{- $workerEnv := include "br-sta.componentExtraEnv" (dict "root" . "component" "worker") | fromYaml | default dict -}}
{{- if hasKey $workerEnv $key -}}{{- $bucket = index $workerEnv $key -}}{{- end -}}
{{- if not (trim (toString ($bucket | default ""))) -}}
{{- fail "\n\nERROR: br-sta: REPORTER_OBJECT_STORAGE_BUCKET is required when the worker is enabled.\n  set: global.objectStorage.reporter.bucket, common.objectStorage.reporter.bucket, worker.configmap or worker.extraEnvVars\n" -}}
{{- end -}}
{{- end -}}
{{- /* License: required in EVERY environment. LICENSE_FILE_PATH (a signed file in a
   Secret) wins over LICENSE_KEY. */ -}}
{{- if not (include "br-sta.licenseFileSecret" .) -}}
{{- include $req (dict "context" $ "key" "LICENSE_KEY" "secret" true "why" "in every environment (the app refuses to boot without a license; there is no unlicensed mode)" "set" "common.secrets.LICENSE_KEY, common.secretRefs.LICENSE_KEY or common.licenseFile.existingSecret") -}}
{{- end -}}
{{- /* Streaming has no off switch. Single-tenant needs the brokers; multi-tenant
   takes them from the Tenant Manager. Outside development the leg must be TLS + SASL. */ -}}
{{- if not $mtOn -}}
{{- include $req (dict "context" $ "key" "STREAMING_BROKERS" "value" (index $data "STREAMING_BROKERS") "why" "in single-tenant mode (fact delivery has no off switch)" "set" "global.streaming.brokers (or enable the bundled redpanda for a dev install)") -}}
{{- end -}}
{{- if and (not $devClass) (index $data "STREAMING_BROKERS") -}}
{{- if ne (include $isTrue (index $data "STREAMING_TLS_ENABLED" | default "")) "true" -}}
{{- fail (printf "\n\nERROR: br-sta: STREAMING_TLS_ENABLED must be true outside a development-class environment (ENV_NAME=%q).\n  set: global.streaming.tlsEnabled=true\n" $envName) -}}
{{- end -}}
{{- if not (trim (toString (index $data "STREAMING_SASL_MECHANISM" | default ""))) -}}
{{- fail (printf "\n\nERROR: br-sta: a SASL mechanism is required outside a development-class environment (ENV_NAME=%q).\n  set: global.streaming.saslMechanism + saslUsername (and common.secrets.STREAMING_SASL_PASSWORD or common.secretRefs.STREAMING_SASL_PASSWORD)\n" $envName) -}}
{{- end -}}
{{- end -}}
{{- if and (not $devClass) (eq (include $isTrue (index $data "STREAMING_SASL_ALLOW_PLAINTEXT" | default "")) "true") -}}
{{- fail "\n\nERROR: br-sta: STREAMING_SASL_ALLOW_PLAINTEXT=true is refused outside a development-class environment (a client's SASL credential must cross the wire encrypted).\n  set: global.streaming.saslAllowPlaintext=false\n" -}}
{{- end -}}
{{- $ceSource := index $data "STREAMING_CLOUDEVENTS_SOURCE" | default "" -}}
{{- if and (hasKey $data "STREAMING_CLOUDEVENTS_SOURCE") (ne (toString $ceSource) "br-sta") -}}
{{- fail (printf "\n\nERROR: br-sta: STREAMING_CLOUDEVENTS_SOURCE must be left unset or equal \"br-sta\" exactly (got %q): the topic and the Kafka ACLs derive from it and the app refuses to boot otherwise.\n" (toString $ceSource)) -}}
{{- end -}}
{{- /* Multi-tenant: the Tenant Manager client, and TLS on every leg outside development
   (tls_enforcement.go ValidateMultiTenantTLS). */ -}}
{{- if $mtOn -}}
{{- range $p := list (list "manager" (include "br-sta.managerTag" $)) (list "worker" (include "br-sta.workerTag" $)) -}}
{{- if and (or (eq (index $p 0) "manager") $.Values.worker.enabled) (include "br-sta.tagBelow" (dict "tag" (index $p 1) "min" (include "br-sta.minMultiTenantImage" $))) -}}
{{- fail (printf "\n\nERROR: br-sta: the %s image %s does not isolate tenants: multi-tenant mode needs %s or later.\n  set: %s.image.tag, or global.multiTenant.enabled=false\n" (index $p 0) (index $p 1) (include "br-sta.minMultiTenantImage" $) (index $p 0)) -}}
{{- end -}}
{{- end -}}
{{- if not (has (lower $envName) (list "development" "staging" "production")) -}}
{{- fail (printf "\n\nERROR: br-sta: ENV_NAME must be development, staging or production when MULTI_TENANT_ENABLED=true (got %q).\n  set: global.env.name\n" $envName) -}}
{{- end -}}
{{- if and (eq (include $isTrue (index $data "MULTI_TENANT_ALLOW_INSECURE_HTTP" | default "")) "true") (not $devClass) -}}
{{- fail "\n\nERROR: br-sta: MULTI_TENANT_ALLOW_INSECURE_HTTP=true is only accepted in a development-class environment.\n" -}}
{{- end -}}
{{- if not $devClass -}}
{{- range $k := list "POSTGRES_SSLMODE" "POSTGRES_REPLICA_SSLMODE" -}}
{{- $mode := lower (toString (index $data $k | default "")) -}}
{{- if and $mode (not (has $mode (list "require" "verify-ca" "verify-full"))) -}}
{{- fail (printf "\n\nERROR: br-sta: %s=%s is refused in multi-tenant mode outside a development-class environment: TLS is required (require | verify-ca | verify-full).\n" $k $mode) -}}
{{- end -}}
{{- end -}}
{{- range $k := list "TRANSFER_S3_ENDPOINT" "AUDIT_EXPORT_GENERATOR_S3_ENDPOINT" -}}
{{- $ep := toString (index $data $k | default "") -}}
{{- if and $ep (not (hasPrefix "https://" (lower $ep))) -}}
{{- fail (printf "\n\nERROR: br-sta: %s must be an https:// endpoint in multi-tenant mode outside a development-class environment (blank is the AWS default).\n" $k) -}}
{{- end -}}
{{- end -}}
{{- if ne (include $isTrue (index $data "MULTI_TENANT_REDIS_TLS" | default "")) "true" -}}
{{- fail "\n\nERROR: br-sta: MULTI_TENANT_REDIS_TLS must be true in multi-tenant mode outside a development-class environment.\n  set: global.multiTenant.redisTls=true\n" -}}
{{- end -}}
{{- if eq (include "br-sta.libTrue" (index $data "ALLOW_INSECURE_REDIS")) "true" -}}
{{- fail "\n\nERROR: br-sta: ALLOW_INSECURE_REDIS=true is refused in multi-tenant mode outside a development-class environment.\n  set: common.security.allowInsecureRedis=false (and a TLS Valkey)\n" -}}
{{- end -}}
{{- end -}}
{{- end -}}
{{- /* Access-manager declaration publisher. */ -}}
{{- if eq (include $isTrue (index $data "IDP_DECLARATION_ENABLED")) "true" -}}
{{- include $req (dict "context" $ "key" "IDP_HOST" "value" (index $data "IDP_HOST") "why" "when IDP_DECLARATION_ENABLED=true" "set" "common.identity.host") -}}
{{- include $req (dict "context" $ "key" "IDP_M2M_CLIENT_ID" "value" (index $data "IDP_M2M_CLIENT_ID") "why" "when IDP_DECLARATION_ENABLED=true" "set" "common.identity.m2mClientId") -}}
{{- include $req (dict "context" $ "key" "IDP_M2M_CLIENT_SECRET" "secret" true "why" "when IDP_DECLARATION_ENABLED=true" "set" "common.secrets.IDP_M2M_CLIENT_SECRET (or common.secretRefs.IDP_M2M_CLIENT_SECRET)") -}}
{{- end -}}
{{- end -}}

{{/*
br-sta.waitScript — the wait-for-dependencies initContainer script: Postgres
only, the one Startup dependency of the image (the installation's database, in
both tenancy modes). Valkey, the broker and the buckets are reported by the pod,
never awaited: a manager rescheduled during an outage serves with a 503 on the
routes that need them instead of sitting in Init.
*/}}
{{- define "br-sta.waitScript" -}}
if [ -n "$POSTGRES_HOST" ]; then
  echo "waiting for postgres $POSTGRES_HOST:${POSTGRES_PORT:-5432}...";
  until nc -z "$POSTGRES_HOST" "${POSTGRES_PORT:-5432}"; do echo "postgres not ready, waiting..."; sleep 5; done;
fi;
echo "dependencies ready"
{{- end -}}

{{/*
br-sta.appEnv — the explicit `env:` entries of the manager and worker pods: bundled (or existingSecret) infra passwords single-sourced from the
subchart Secrets, and the node-local OTLP endpoint. Input: dict root, component.
*/}}
{{- define "br-sta.appEnv" -}}
{{- $component := .component -}}
{{- with .root -}}
{{- $cm := .Values.common.configmap | default dict -}}
{{- /* This pod's own extraEnvVars: an explicit endpoint there replaces the
   node-local default for this pod only. */ -}}
{{- $x := include "br-sta.componentExtraEnv" (dict "root" . "component" $component) | fromYaml | default dict -}}
{{- $pgAuth := (.Values.postgresql | default dict).auth | default dict -}}
{{- if or (eq (include "br-sta.postgresInternal" .) "true") $pgAuth.existingSecret }}
{{ include "lerian-common.infraSecretRef" (dict "context" . "subchart" "postgresql" "key" "password" "envName" "POSTGRES_PASSWORD") }}
{{- end }}
{{- $vkAuth := (.Values.valkey | default dict).auth | default dict }}
{{- if or (eq (include "br-sta.valkeyInternal" .) "true") $vkAuth.existingSecret }}
{{ include "lerian-common.infraSecretRef" (dict "context" . "subchart" "valkey" "key" "valkey-password" "envName" "REDIS_PASSWORD") }}
{{- end }}
{{- /* Telemetry on and NO explicit endpoint (configmap / global.observability /
   extraEnvVars): ship to the node-local collector at http://$(HOST_IP):4317. */}}
{{- $telemetry := eq (include "br-sta.isTrue" (include "lerian-common.globalValue" (dict "context" . "configmap" $cm "block" "observability" "field" "enabled" "nativeKey" "ENABLE_TELEMETRY" "default" "false"))) "true" }}
{{- $obs := (.Values.global | default dict).observability | default dict }}
{{- if and $telemetry (not (or (hasKey $cm "OTEL_EXPORTER_OTLP_ENDPOINT") $obs.otlpEndpoint (hasKey $x "OTEL_EXPORTER_OTLP_ENDPOINT"))) }}
{{- /* ALLOW_INSECURE_OTEL is a modeled setting: the worker's own configmap (worker
   pod), then common.configmap, then common.security.allowInsecureOtel, then
   global.observability.allowInsecureOtel, then the node-local reason; lerian-common
   resolves it and emits the one env entry. A key in this pod's extraEnvVars or a
   non-empty common.secrets value (the legacy routes; the Secret
   only while the model is unset) still stands, so the helper adds
   no duplicate then. An existing Secret (common.useExistingSecret) is not visible to the
   chart, so a value there is overridden by this entry; set the configmap key instead. */}}
{{- /* Chosen by presence, not merged: sprig merge fills an empty value from the next
   map, which would turn a worker refusal ("") into the common value. null is unset. */}}
{{- $otelCm := dict }}
{{- $otelSources := list (dict "map" (ternary (.Values.worker.configmap | default dict) dict (eq $component "worker")) "key" "ALLOW_INSECURE_OTEL") (dict "map" $cm "key" "ALLOW_INSECURE_OTEL") (dict "map" (.Values.common.security | default dict) "key" "allowInsecureOtel") }}
{{- range $otelSources }}
{{- if and (not (hasKey $otelCm "ALLOW_INSECURE_OTEL")) (hasKey .map .key) (not (kindIs "invalid" (index .map .key))) }}
{{- $_ := set $otelCm "ALLOW_INSECURE_OTEL" (index .map .key) }}
{{- end }}
{{- end }}
{{- /* The model wins over the Secret: a configmap, knob or global value (a refusal too) keeps the entry. */}}
{{- $otelModelSet := or (not (kindIs "invalid" (index $otelCm "ALLOW_INSECURE_OTEL"))) (not (kindIs "invalid" (index ((.Values.global | default dict).observability | default dict) "allowInsecureOtel"))) }}
{{- $legacyAllow := or (hasKey $x "ALLOW_INSECURE_OTEL") (and (not $otelModelSet) (not .Values.common.useExistingSecret) (ne (toString (index (.Values.common.secrets | default dict) "ALLOW_INSECURE_OTEL" | default "")) "")) }}
{{ include "lerian-common.otel.podEnv" (dict "context" . "configmap" $otelCm "port" 4317 "allowInsecure" (not $legacyAllow)) }}
{{- end }}
{{- end -}}
{{- end -}}

{{/*
br-sta.presyncAnnotations — hook annotations for the migrations Secret (weight -2)
and Job (weight -1) against EXTERNAL Postgres: the database already exists, so the
app never boots unmigrated, under Helm (pre-install/pre-upgrade) and ArgoCD
(PreSync) alike. Helm deletes both after the hook phase succeeds (the Secret is
still there while the Job reads it, since Helm runs the hooks in weight order and
only then applies the delete policy). ArgoCD keeps the Secret for the whole PreSync
phase (BeforeHookCreation only). Input: weight, deletePolicy (ArgoCD).
*/}}
{{- define "br-sta.presyncAnnotations" -}}
helm.sh/hook: pre-install,pre-upgrade
helm.sh/hook-weight: {{ .weight | quote }}
helm.sh/hook-delete-policy: before-hook-creation,hook-succeeded
argocd.argoproj.io/hook: PreSync
argocd.argoproj.io/hook-weight: {{ .weight | quote }}
argocd.argoproj.io/hook-delete-policy: {{ .deletePolicy | default "BeforeHookCreation,HookSucceeded" }}
{{- end -}}

{{/*
br-sta.jobPodSecurity — PSS-restricted container securityContext for the
bootstrap Jobs. Input: uid.
*/}}
{{- define "br-sta.jobContainerSecurity" -}}
runAsNonRoot: true
runAsUser: {{ .uid | default 65532 }}
runAsGroup: {{ .uid | default 65532 }}
allowPrivilegeEscalation: false
readOnlyRootFilesystem: true
capabilities:
  drop:
    - ALL
seccompProfile:
  type: RuntimeDefault
{{- end -}}

{{/*
br-sta.meshAnnotations — run a service-mesh proxy as a native sidecar so a Job
can complete (Istio / Linkerd); inert without a mesh.
*/}}
{{- define "br-sta.meshAnnotations" -}}
sidecar.istio.io/nativeSidecar: "true"
config.alpha.linkerd.io/proxy-enable-native-sidecar: "true"
{{- end -}}
