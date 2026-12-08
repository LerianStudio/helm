{{/*
================================================================================
Configuration resolution (lerian-common masks).

The ConfigMap and Secret render a FIXED, template-owned key set (see
templates/configmap.yaml and templates/secrets.yaml); app.configmap.<KEY> and
app.secrets.<KEY> override one key each, and values.schema.json rejects any key
this chart does not render. Connection endpoints resolve through the
lerian-common masks, with the native key always winning:

  app.configmap.<KEY>  >  datastores.<type>.<field>  >  global.datastores.<type>.<field>
                       >  global.cloud preset  >  chart default

A null in an overlay means "unset": it falls through to the next tier (or, for
a key with no chart default, drops the key) instead of rendering an empty value,
which the application would read as set-but-empty rather than as its default.
================================================================================
*/}}

{{/*
plugin-br-payments.cfg — resolve ONE app.configmap key: the overlay value when it
is set and not null, else the chart default. Input dict: root, key, default.
*/}}
{{- define "plugin-br-payments.cfg" -}}
{{- $cm := .root.Values.app.configmap | default dict -}}
{{- if and (hasKey $cm .key) (not (kindIs "invalid" (index $cm .key))) -}}
{{- index $cm .key -}}
{{- else -}}
{{- .default -}}
{{- end -}}
{{- end -}}

{{/*
plugin-br-payments.bundledPostgresHost — the in-cluster Service of the bundled
postgresql subchart ("" when it is not enabled). Derived from the subchart's own
name helper, so it honours release-name collapse, nameOverride and
fullnameOverride; "-primary" in replication architecture.
*/}}
{{- define "plugin-br-payments.bundledPostgresHost" -}}
{{- if eq (include "postgresql.enabled" .) "true" -}}
{{- $pgFullname := include "common.names.dependency.fullname" (dict "chartName" "postgresql" "chartValues" (index .Values "postgresql") "context" .) -}}
{{- if eq (default "standalone" .Values.postgresql.architecture) "replication" -}}
{{- printf "%s-primary.%s.svc.cluster.local" $pgFullname (include "global.namespace" .) -}}
{{- else -}}
{{- printf "%s.%s.svc.cluster.local" $pgFullname (include "global.namespace" .) -}}
{{- end -}}
{{- end -}}
{{- end -}}

{{/*
plugin-br-payments.pg — resolve ONE Postgres field through the datastore mask.
The ConfigMap, the Deployment's wait-for-postgres init container, the bootstrap
Job and the control-plane migrations Job all call this, so the app and its
PreSync Jobs can never target different databases.
Input dict: root, field (host|port|user|name|ssl|replicaHost), nativeKey, default.
An empty host falls back to the bundled subchart's Service.
*/}}
{{- define "plugin-br-payments.pg" -}}
{{- $cm := dict -}}
{{- range $k, $v := (.root.Values.app.configmap | default dict) -}}
{{- if not (kindIs "invalid" $v) }}{{- $_ := set $cm $k $v -}}{{- end -}}
{{- end -}}
{{- $v := include "lerian-common.datastore.value" (dict "context" .root "configmap" $cm "type" "postgres" "field" .field "nativeKey" .nativeKey "default" .default) -}}
{{- if and (eq .field "host") (not $v) -}}
{{- $v = include "plugin-br-payments.bundledPostgresHost" .root -}}
{{- end -}}
{{- $v -}}
{{- end -}}

{{/* Shorthands for the five primary connection fields (defaults = the chart's
     historical values, so an install that sets nothing renders as before). */}}
{{- define "plugin-br-payments.pgHost" -}}{{ include "plugin-br-payments.pg" (dict "root" . "field" "host" "nativeKey" "POSTGRES_HOST" "default" "") }}{{- end -}}
{{- define "plugin-br-payments.pgPort" -}}{{ include "plugin-br-payments.pg" (dict "root" . "field" "port" "nativeKey" "POSTGRES_PORT" "default" "5432") }}{{- end -}}
{{- define "plugin-br-payments.pgUser" -}}{{ include "plugin-br-payments.pg" (dict "root" . "field" "user" "nativeKey" "POSTGRES_USER" "default" "plugin_br_payments") }}{{- end -}}
{{- define "plugin-br-payments.pgDb" -}}{{ include "plugin-br-payments.pg" (dict "root" . "field" "name" "nativeKey" "POSTGRES_DB" "default" "plugin_br_payments") }}{{- end -}}
{{- define "plugin-br-payments.pgSsl" -}}{{ include "plugin-br-payments.pg" (dict "root" . "field" "ssl" "nativeKey" "POSTGRES_SSLMODE" "default" "require") }}{{- end -}}

{{/*
plugin-br-payments.multiTenantEnabled — "true" when multi-tenancy is on, from
app.configmap.MULTI_TENANT_ENABLED or, env-wide, global.multiTenant.enabled.
The single gate every guard and Job reads.
*/}}
{{- define "plugin-br-payments.multiTenantEnabled" -}}
{{- $cm := dict -}}
{{- range $k, $v := (.Values.app.configmap | default dict) -}}
{{- if not (kindIs "invalid" $v) }}{{- $_ := set $cm $k $v -}}{{- end -}}
{{- end -}}
{{- $raw := include "lerian-common.globalValue" (dict "context" . "configmap" $cm "block" "multiTenant" "field" "enabled" "nativeKey" "MULTI_TENANT_ENABLED" "default" "") -}}
{{- if eq (toString $raw | trim | lower) "true" }}true{{ end -}}
{{- end -}}

{{/*
plugin-br-payments.valkeyBundled — "true" when the bundled valkey subchart is in
play: valkey.enabled is not explicitly "false", the same switch Helm deploys the
subchart on. Compared as a string for the reason "postgresql.enabled" documents.
*/}}
{{- define "plugin-br-payments.valkeyBundled" -}}
{{- $vk := .Values.valkey | default dict -}}
{{- if ne (toString $vk.enabled) "false" -}}
true
{{- else -}}
false
{{- end -}}
{{- end -}}

{{/*
plugin-br-payments.bundledValkeyHost — host:port of the bundled Valkey's primary
Service ("" when it is not bundled). Derived from the subchart's own name helper,
so it honours release-name collapse, nameOverride and fullnameOverride.
*/}}
{{- define "plugin-br-payments.bundledValkeyHost" -}}
{{- if eq (include "plugin-br-payments.valkeyBundled" .) "true" -}}
{{- $vkFullname := include "common.names.dependency.fullname" (dict "chartName" "valkey" "chartValues" (index .Values "valkey") "context" .) -}}
{{- printf "%s-primary.%s.svc.cluster.local:6379" $vkFullname (include "plugin-br-payments.valkeyNamespace" .) -}}
{{- end -}}
{{- end -}}

{{/*
plugin-br-payments.valkeyNamespace — the namespace the bundled valkey subchart
renders its Secret and Service into: its own valkey.namespaceOverride, else the
release namespace (the parent's namespaceOverride does not reach it).
*/}}
{{- define "plugin-br-payments.valkeyNamespace" -}}
{{- default .Release.Namespace ((.Values.valkey | default dict).namespaceOverride) | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{/*
plugin-br-payments.redis — resolve ONE Valkey field through the lerian-common
datastore mask (type redis), as plugin-br-bank-transfer does:
app.configmap.<nativeKey> > datastores.redis > global.datastores.redis >
global.cloud preset (aws/azure turn tls on) > default. A null value is "unset" at
every tier (app.configmap, datastores.redis, global.datastores.redis): it falls
through to the next one, while an explicit false still overrides. The resolver
only tests key presence, so null keys are dropped from each mask before the call:
the dedicated mask goes in as `dedicated`, the shared one through a context whose
global carries the filtered mask (global.cloud, read by the preset, is kept).
Input dict: root, field, nativeKey, default.
Used for an EXTERNAL Valkey only (valkey.enabled=false): see redisHost/redisTls.
*/}}
{{- define "plugin-br-payments.redis" -}}
{{- $cm := dict -}}
{{- range $k, $v := (.root.Values.app.configmap | default dict) -}}
{{- if not (kindIs "invalid" $v) }}{{- $_ := set $cm $k $v -}}{{- end -}}
{{- end -}}
{{- $dedicated := dict -}}
{{- range $k, $v := ((.root.Values.datastores | default dict).redis | default dict) -}}
{{- if not (kindIs "invalid" $v) }}{{- $_ := set $dedicated $k $v -}}{{- end -}}
{{- end -}}
{{- $global := deepCopy (.root.Values.global | default dict) -}}
{{- $sharedRedis := dict -}}
{{- range $k, $v := (($global.datastores | default dict).redis | default dict) -}}
{{- if not (kindIs "invalid" $v) }}{{- $_ := set $sharedRedis $k $v -}}{{- end -}}
{{- end -}}
{{- $_ := set $global "datastores" (dict "redis" $sharedRedis) -}}
{{- $ctx := dict "Values" (dict "global" $global) -}}
{{- include "lerian-common.datastore.value" (dict "context" $ctx "dedicated" (dict "redis" $dedicated) "configmap" $cm "type" "redis" "field" .field "nativeKey" .nativeKey "default" .default) -}}
{{- end -}}

{{/*
plugin-br-payments.redisHost — REDIS_HOST. One mode decides host, TLS and password:
- bundled (valkey.enabled=true): always the bundled Valkey's Service, the server
  whose Secret REDIS_PASSWORD reads. The env-wide global.datastores.redis and the
  global.cloud preset are ignored; an explicit app.configmap.REDIS_HOST or
  datastores.redis.host fails the render (validateRequired).
- external: the datastore mask, else "" (the key is then not rendered; in
  production the app refuses to boot without REDIS_HOST). The external password
  gate keys on this resolved host.
REDIS_USER has no chart default: the app logs in as the default user, as the
other Lerian charts do, and an overlay sets REDIS_USER only for an external
Valkey with a user of its own.
*/}}
{{- define "plugin-br-payments.redisHost" -}}
{{- if eq (include "plugin-br-payments.valkeyBundled" .) "true" -}}
{{- include "plugin-br-payments.bundledValkeyHost" . -}}
{{- else -}}
{{- include "plugin-br-payments.redis" (dict "root" . "field" "host" "nativeKey" "REDIS_HOST" "default" "") -}}
{{- end -}}
{{- end -}}

{{/*
plugin-br-payments.redisTls — REDIS_TLS. The bundled Valkey serves plaintext
(VALKEY_TLS_ENABLED "no"), so while it is bundled the value is "false" unless
app.configmap.REDIS_TLS sets it; the datastore masks and the global.cloud preset
apply to an external Valkey only.
*/}}
{{- define "plugin-br-payments.redisTls" -}}
{{- if eq (include "plugin-br-payments.valkeyBundled" .) "true" -}}
{{- include "plugin-br-payments.cfg" (dict "root" . "key" "REDIS_TLS" "default" "false") -}}
{{- else -}}
{{- include "plugin-br-payments.redis" (dict "root" . "field" "tls" "nativeKey" "REDIS_TLS" "default" "false") -}}
{{- end -}}
{{- end -}}

{{/*
plugin-br-payments.redisExplicitHost — an external Valkey host this chart's own
values name (app.configmap.REDIS_HOST, else datastores.redis.host), "" when none.
The env-wide global.datastores.redis.host is not counted: it is ignored while
Valkey is bundled.
*/}}
{{- define "plugin-br-payments.redisExplicitHost" -}}
{{- $native := index (.Values.app.configmap | default dict) "REDIS_HOST" -}}
{{- if and (not (kindIs "invalid" $native)) (toString $native) -}}
{{- $native -}}
{{- else -}}
{{- $local := (.Values.datastores | default dict).redis | default dict -}}
{{- with $local.host }}{{ . }}{{ end -}}
{{- end -}}
{{- end -}}

{{/*
plugin-br-payments.valkeyPasswordFromInfra — "true" when REDIS_PASSWORD comes from
a Valkey Secret rather than from the app Secret: the bundled subchart's own
Secret, or valkey.auth.existingSecret (bundled or external), mirroring how
POSTGRES_PASSWORD is sourced. Nil-aware on valkey.enabled.
*/}}
{{- define "plugin-br-payments.valkeyPasswordFromInfra" -}}
{{- $vk := .Values.valkey | default dict -}}
{{- $auth := $vk.auth | default dict -}}
{{- if or (and (eq (include "plugin-br-payments.valkeyBundled" .) "true") (ne (toString $auth.enabled) "false")) $auth.existingSecret -}}
true
{{- else -}}
false
{{- end -}}
{{- end -}}

{{/*
plugin-br-payments.valkeyPasswordKey — the data key REDIS_PASSWORD is read from:
valkey.auth.existingSecretPasswordKey when existingSecret is set, else the key
the subchart writes into its generated Secret (valkey-password).
*/}}
{{- define "plugin-br-payments.valkeyPasswordKey" -}}
{{- $auth := (.Values.valkey | default dict).auth | default dict -}}
{{- if $auth.existingSecret -}}
{{- $auth.existingSecretPasswordKey | default "valkey-password" -}}
{{- else -}}
valkey-password
{{- end -}}
{{- end -}}
