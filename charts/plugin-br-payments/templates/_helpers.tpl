{{/*
================================================================================
PLUGIN BR PAYMENTS - HELM TEMPLATE HELPERS
================================================================================
The plugin runs API + worker logic in a SINGLE process (SERVICE_TYPE=both).
One Deployment, one pod. No separate worker Deployment.
================================================================================
*/}}

{{/*
================================================================================
NAME HELPERS
================================================================================
*/}}

{{/*
Top-level chart name.
*/}}
{{- define "plugin-br-payments.name" -}}
{{- default "plugin-br-payments" .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Application name (single deployment).
*/}}
{{- define "plugin-br-payments.fullname" -}}
{{- if .Values.fullnameOverride }}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- default "plugin-br-payments" .Values.app.name | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}

{{/*
================================================================================
CHART HELPERS
================================================================================
*/}}

{{- define "plugin-br-payments.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Resolve the application image tag (Chart.appVersion if app.image.tag is empty).
*/}}
{{- define "plugin-br-payments.defaultTag" -}}
{{- default .Chart.AppVersion .Values.app.image.tag }}
{{- end -}}

{{/*
Sanitize tag for use in app.kubernetes.io/version label.
*/}}
{{- define "plugin-br-payments.versionLabelValue" -}}
{{ regexReplaceAll "[^-A-Za-z0-9_.]" (include "plugin-br-payments.defaultTag" .) "-" | trunc 63 | trimAll "-" | trimAll "_" | trimAll "." | quote }}
{{- end -}}

{{/*
Health preset (probes, ports, env, grace, strategy, replicas, PDB). minImage is
the first image that serves /readyz on the health port.
*/}}
{{- define "plugin-br-payments.health" -}}
{{- include "lerian-common.health" (dict "name" (include "plugin-br-payments.fullname" .) "component" .Values.app "health" .Values.app.health "port" .Values.app.service.port "minImage" "1.2.0-beta.1" "replicas" .Values.app.replicaCount "autoscaling" .Values.app.autoscaling) -}}
{{- end }}

{{/*
================================================================================
LABEL HELPERS
================================================================================
*/}}

{{/*
Common labels.
Usage: {{ include "plugin-br-payments.labels" (dict "context" .) }}
*/}}
{{- define "plugin-br-payments.labels" -}}
helm.sh/chart: {{ include "plugin-br-payments.chart" .context }}
{{ include "plugin-br-payments.selectorLabels" (dict "context" .context) }}
app.kubernetes.io/version: {{ include "plugin-br-payments.versionLabelValue" .context }}
app.kubernetes.io/managed-by: {{ .context.Release.Service }}
app.kubernetes.io/part-of: plugin-br-payments
{{- end }}

{{/*
Selector labels.
*/}}
{{- define "plugin-br-payments.selectorLabels" -}}
app.kubernetes.io/name: {{ include "plugin-br-payments.name" .context }}
app.kubernetes.io/instance: {{ .context.Release.Name }}
{{- end }}

{{/*
================================================================================
SERVICE ACCOUNT HELPER
================================================================================
*/}}

{{- define "plugin-br-payments.serviceAccountName" -}}
{{- if .Values.app.serviceAccount.create }}
{{- default (include "plugin-br-payments.fullname" .) .Values.app.serviceAccount.name }}
{{- else }}
{{- default "default" .Values.app.serviceAccount.name }}
{{- end }}
{{- end }}

{{/*
================================================================================
NAMESPACE HELPER
================================================================================
*/}}

{{- define "global.namespace" -}}
{{- default .Release.Namespace .Values.namespaceOverride | trunc 63 | trimSuffix "-" -}}
{{- end }}

{{/*
infraSecretRef — emit a `- name: <envName> valueFrom: secretKeyRef: {name,key}` env entry
pointing at a Bitnami subchart's generated Secret (or the operator's existingSecret override).
Inputs (dict): context (root .), subchart ("postgresql"|"valkey"),
key (data key), envName (container env var name).
See docs/helm-chart-standard.md "Single-Source Infra Secrets".
*/}}
{{- define "plugin-br-payments.infraSecretRef" -}}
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
================================================================================
DEPENDENCY ENABLED HELPER
================================================================================
*/}}

{{- /*
"true" only when the bundled postgresql subchart is actually in play:
postgresql.enabled is not explicitly "false" AND postgresql.external is not
set. NOT `and (default true .Values.postgresql.enabled) ...` — Sprig's
`default` substitutes its fallback for ANY "empty" input, and a Go bool
`false` IS the zero value for its type, so `default true false` evaluates
to `true`. That silently discarded an explicit postgresql.enabled=false
override and made this helper report "bundled" even when a caller asked for
external Postgres, which is exactly the exclusivity this helper exists to
police (see templates/controlplane-migrations.yaml and
templates/bootstrap-postgres.yaml, which gate on this helper resolving to
"false" before ever running against a genuinely external Postgres).
*/}}
{{- define "postgresql.enabled" -}}
{{- if and (ne (.Values.postgresql.enabled | toString) "false") (not .Values.postgresql.external) -}}
true
{{- else -}}
false
{{- end -}}
{{- end -}}

{{- /*
Exclusivity guard between the bundled postgresql subchart and
global.externalPostgresDefinitions/postgresql.external, kept SEPARATE from
the "postgresql.enabled" helper above on purpose: that helper is an OR of two
flags (postgresql.enabled / postgresql.external) meant to answer "which host
does this release talk to", but Chart.yaml's dependency condition
(`condition: postgresql.enabled`) only ever reads the literal
.Values.postgresql.enabled — it has no idea postgresql.external exists. So an
operator who sets postgresql.external=true while leaving postgresql.enabled
at its default true gets a "postgresql.enabled" helper that answers "false"
(external) while Helm's own dependency condition still resolves true and
renders the bundled StatefulSet/Service/Secret anyway. A gate built on the
helper (templates/controlplane-migrations.yaml, templates/bootstrap-postgres.yaml)
would then wrongly believe it is safe to render external-database Jobs while
the bundled database is also present, producing the exact double-render/race
this chart's exclusivity gates exist to prevent — with zero warning.

This check is keyed on the SAME literal .Values.postgresql.enabled Chart.yaml
itself uses, not the helper, and it fails closed on EITHER of the two ways an
operator can signal "external": postgresql.external=true (README's documented
path — postgresql.enabled left at its default true, only .external flipped)
OR global.externalPostgresDefinitions.enabled=true. An earlier version of this
guard checked only the externalPostgresDefinitions.enabled arm and let
postgresql.enabled=true + postgresql.external=true through silently — the
exact contradictory combination this guard exists to catch, since Chart.yaml
would still render the bundled StatefulSet under it. Only actually turning off
the literal postgresql.enabled (or turning off both external signals) avoids
this fail().
*/}}
{{- define "plugin-br-payments.validatePostgresExclusivity" -}}
{{- if and .Values.postgresql.enabled (or .Values.postgresql.external .Values.global.externalPostgresDefinitions.enabled) }}
{{- fail "\n\nERROR: postgresql.enabled cannot be true at the same time as postgresql.external\n   or global.externalPostgresDefinitions.enabled.\n   Chart.yaml's postgresql dependency is gated on the literal postgresql.enabled\n   value alone (condition: postgresql.enabled), so leaving it at its default\n   true still renders the bundled PostgreSQL subchart even when\n   postgresql.external and/or global.externalPostgresDefinitions.enabled is\n   also set to true. Set postgresql.enabled: false to use an external Postgres\n   (postgresql.external / global.externalPostgresDefinitions), or leave both\n   postgresql.external and global.externalPostgresDefinitions.enabled false to\n   use the bundled one.\n" }}
{{- end }}
{{- end -}}

{{/*
================================================================================
VALIDATION HELPERS
================================================================================
ERRORS (fail) block deployment for truly required fields.
Mirrors the OUTBOX_ENABLED + provider/Midaz requirements documented in the
plugin-br-payments README.
================================================================================
*/}}

{{- define "plugin-br-payments.validateRequired" -}}
{{- include "plugin-br-payments.validateRetiredKeys" . -}}
{{- $multiTenantEnabled := eq (include "plugin-br-payments.multiTenantEnabled" .) "true" }}
{{- $svcType := .Values.app.configmap.SERVICE_TYPE | default "both" | toString }}
{{- $servesAPI := or (eq $svcType "both") (eq $svcType "api") }}
{{- $ownSecret := not .Values.app.useExistingSecret }}
{{- $cmAll := dict -}}
{{- range $k, $v := (.Values.app.configmap | default dict) }}{{- if not (kindIs "invalid" $v) }}{{- $_ := set $cmAll $k $v -}}{{- end }}{{- end }}
{{- $production := eq (include "lerian-common.globalValue" (dict "context" . "configmap" $cmAll "block" "env" "field" "name" "nativeKey" "ENV_NAME" "default" "production") | toString | lower) "production" }}

{{- if and .Values.app.useExistingSecret (not .Values.app.existingSecretName) }}
{{- fail "\n\nERROR: app.existingSecretName is REQUIRED when app.useExistingSecret=true.\n" }}
{{- end }}

{{/* BTG provider integration — required for any write operation */}}
{{- if not .Values.app.configmap.BTG_API_BASE_URL }}
{{- fail "\n\nERROR: app.configmap.BTG_API_BASE_URL is REQUIRED.\n   Set the BTG API base URL (e.g., https://api.btgpactual.com).\n" }}
{{- end }}

{{- if not .Values.app.configmap.BTG_AUTH_URL }}
{{- fail "\n\nERROR: app.configmap.BTG_AUTH_URL is REQUIRED.\n   Set the BTG OAuth2 token endpoint URL.\n" }}
{{- end }}

{{/* Renamed keys (MULTI_TENANCY_ENABLED and the five MULTI_TENANT_* the app
     deprecated with it, the BTG_CLIENT_* pair, the ONBOARDING/TRANSACTION URLs) are
     refused by validateRetiredKeys above, with the replacement named in the error. */}}

{{/* The provider OAuth2 pair — named for the ROLE, not the vendor (renamed from
     BTG_CLIENT_ID / BTG_CLIENT_SECRET; the old names are refused above). Required
     in SINGLE-TENANT only: in multi-tenant the pair is resolved per tenant from the
     credential row, nothing reads these two, and the app WARNs at boot for each one
     left set. Demanding them unconditionally made a valid multi-tenant deployment
     fail to render. */}}
{{- if and (not $multiTenantEnabled) $ownSecret }}
{{- if not .Values.app.secrets.PROVIDER_CLIENT_ID }}
{{- fail "\n\nERROR: app.secrets.PROVIDER_CLIENT_ID is REQUIRED in single-tenant mode.\n   Set the provider OAuth2 client ID in the secrets section.\n   (In multi-tenant it is resolved per tenant and must be left unset.)\n" }}
{{- end }}

{{- if not .Values.app.secrets.PROVIDER_CLIENT_SECRET }}
{{- fail "\n\nERROR: app.secrets.PROVIDER_CLIENT_SECRET is REQUIRED in single-tenant mode.\n   Set the provider OAuth2 client secret in the secrets section.\n   (In multi-tenant it is resolved per tenant and must be left unset.)\n" }}
{{- end }}
{{- if and (eq (include "plugin-br-payments.cfg" (dict "root" . "key" "MIDAZ_AUTH_ENABLED" "default" "true") | toString | lower) "true") (not (and .Values.app.secrets.PLUGIN_AUTH_CLIENT_ID .Values.app.secrets.PLUGIN_AUTH_CLIENT_SECRET)) }}
{{- fail "\n\nERROR: app.secrets.PLUGIN_AUTH_CLIENT_ID and PLUGIN_AUTH_CLIENT_SECRET are REQUIRED in single-tenant mode while MIDAZ_AUTH_ENABLED=true (the default).\n   The Midaz client exchanges them for a token at boot.\n" }}
{{- end }}
{{- end }}

{{/* Midaz Ledger URL: one URL serves onboarding and transaction. */}}
{{- if not .Values.app.configmap.MIDAZ_LEDGER_URL }}
{{- fail "\n\nERROR: app.configmap.MIDAZ_LEDGER_URL is REQUIRED.\n   Set the Midaz Ledger service URL (one URL serves onboarding and transaction).\n" }}
{{- end }}

{{/* License: the app refuses to boot without both, in every environment. */}}
{{- if not .Values.app.configmap.ORGANIZATION_IDS }}
{{- fail "\n\nERROR: app.configmap.ORGANIZATION_IDS is REQUIRED.\n   Set \"global\" or the comma-separated organization UUIDs the license covers.\n" }}
{{- end }}
{{- if and $ownSecret (not .Values.app.secrets.LICENSE_KEY) (not (include "plugin-br-payments.licenseSecret" .)) }}
{{- fail "\n\nERROR: app.secrets.LICENSE_KEY is REQUIRED unless app.licenseFile.existingSecret is set.\n   The app refuses to boot without a license in every environment.\n" }}
{{- end }}

{{/* PostgreSQL password is single-sourced from the postgresql subchart Secret
     (<release>-postgresql, key "password") via secretKeyRef; see
     docs/helm-chart-standard.md "Single-Source Infra Secrets". No gate here:
     for the bundled subchart the value is generated; for external Postgres the
     operator supplies postgresql.auth.existingSecret or app.secrets.POSTGRES_PASSWORD. */}}

{{/* Multi-tenant required fields when enabled */}}
{{- if $multiTenantEnabled }}
{{- $mtCm := dict -}}
{{- range $k, $v := (.Values.app.configmap | default dict) }}{{- if not (kindIs "invalid" $v) }}{{- $_ := set $mtCm $k $v -}}{{- end }}{{- end }}
{{- if not (include "lerian-common.globalValue" (dict "context" . "configmap" $mtCm "block" "multiTenant" "field" "url" "nativeKey" "MULTI_TENANT_URL" "default" "")) }}
{{- fail "\n\nERROR: MULTI_TENANT_URL is REQUIRED when MULTI_TENANT_ENABLED=true.\n   Set global.multiTenant.url (env-wide) or app.configmap.MULTI_TENANT_URL.\n" }}
{{- end }}
{{- if and $ownSecret (not .Values.app.secrets.MULTI_TENANT_SERVICE_API_KEY) }}
{{- fail "\n\nERROR: app.secrets.MULTI_TENANT_SERVICE_API_KEY is REQUIRED when MULTI_TENANT_ENABLED=true.\n" }}
{{- end }}
{{/* The app resolves this with strings.EqualFold(strings.TrimSpace(...), "vault")
     (internal/bootstrap/config.go) — case-insensitive AND trimmed. Match that
     trim-then-fold order here so a value like "Vault" or " vault " that boots
     fine in the app doesn't fail this chart's render gate. */}}
{{- if ne (trim (include "plugin-br-payments.cfg" (dict "root" . "key" "MULTI_TENANT_CREDENTIAL_SOURCE" "default" "vault")) | lower) "vault" }}
{{- fail "\n\nERROR: app.configmap.MULTI_TENANT_CREDENTIAL_SOURCE must be \"vault\" (case-insensitive, whitespace-trimmed) when MULTI_TENANT_ENABLED=true.\n   The application fails closed at boot for any other value (empty, a typo, or the retired \"tenant_manager\" spelling) — there is no fallback credential source.\n" }}
{{- end }}
{{/* Helm's `not` only catches empty-string/nil: an all-whitespace value like
     "   " would pass a bare `not` check and let the AWS SDK load with an
     empty effective region, failing later on the first Secrets Manager call
     instead of failing closed at render time. Validate the trimmed value. */}}
{{- if not (trim (.Values.app.configmap.AWS_REGION | default "" | toString)) }}
{{- fail "\n\nERROR: app.configmap.AWS_REGION is REQUIRED when MULTI_TENANT_ENABLED=true.\n   Read directly by the AWS SDK when building the Secrets Manager client for the per-tenant integrations bundle.\n" }}
{{- end }}
{{- if $servesAPI }}
{{- if not .Values.app.configmap.WEBHOOK_PUBLIC_BASE_URL }}
{{- fail "\n\nERROR: app.configmap.WEBHOOK_PUBLIC_BASE_URL is REQUIRED when MULTI_TENANT_ENABLED=true and SERVICE_TYPE serves the API.\n   The connect flow composes each tenant's webhook URL from it.\n" }}
{{- end }}
{{- if or (eq (include "postgresql.enabled" .) "true") (not .Values.app.controlplaneMigrations.enabled) }}
{{- fail "\n\nERROR: multi-tenant needs the control-plane tables that the controlplane-migrations Job creates; the app refuses to boot without them.\n   Use an external Postgres (postgresql.enabled=false, app.configmap.POSTGRES_HOST) and keep app.controlplaneMigrations.enabled=true.\n" }}
{{- end }}
{{- end }}
{{- end }}

{{/* Internal API key + credential encryption — required when worker runs in-process or as worker pod */}}
{{- if and $ownSecret (or (eq $svcType "both") (eq $svcType "worker")) }}
{{- if not .Values.app.secrets.INTERNAL_API_KEY }}
{{- fail "\n\nERROR: app.secrets.INTERNAL_API_KEY is REQUIRED when SERVICE_TYPE includes worker (\"both\" or \"worker\").\n   The plugin uses this key for cross-pod token retrieval.\n   Must be at least 32 characters. Generate with: openssl rand -hex 32\n" }}
{{- end }}
{{- if lt (len (.Values.app.secrets.INTERNAL_API_KEY | toString)) 32 }}
{{- fail "\n\nERROR: app.secrets.INTERNAL_API_KEY must be at least 32 characters.\n   Generate with: openssl rand -hex 32\n" }}
{{- end }}
{{- end }}

{{/* Credential encryption key: the worker, the multi-tenant API and every production boot read it. */}}
{{- if and $ownSecret (or (eq $svcType "both") (eq $svcType "worker") $multiTenantEnabled $production) (not .Values.app.secrets.CREDENTIAL_ENCRYPTION_KEY) }}
{{- fail "\n\nERROR: app.secrets.CREDENTIAL_ENCRYPTION_KEY is REQUIRED when SERVICE_TYPE includes worker (\"both\" or \"worker\"), when multi-tenant serves the API, or when ENV_NAME is production.\n   The plugin uses this key to encrypt provider OAuth credentials at rest.\n   Must be a base64-encoded AES-256 key (32 random bytes).\n   Generate with: openssl rand -base64 32\n" }}
{{- end }}

{{/* BTG webhook HMAC secret: the webhook route needs it wherever the API is served, and every production boot checks it; 32+ characters whenever set. */}}
{{- if $ownSecret }}
{{- $btgHmac := .Values.app.secrets.BTG_WEBHOOK_HMAC_SECRET | default "" | toString }}
{{- if and (or $production $servesAPI) (not $btgHmac) }}
{{- fail "\n\nERROR: app.secrets.BTG_WEBHOOK_HMAC_SECRET is REQUIRED wherever the API is served (SERVICE_TYPE \"both\" or \"api\") and on every pod when ENV_NAME is production.\n   The app refuses to boot without it. Must be at least 32 characters.\n   Generate with: openssl rand -hex 32\n" }}
{{- end }}
{{- if and $btgHmac (lt (len $btgHmac) 32) }}
{{- fail "\n\nERROR: app.secrets.BTG_WEBHOOK_HMAC_SECRET must be at least 32 characters.\n   Generate with: openssl rand -hex 32\n" }}
{{- end }}
{{- end }}

{{/* Bill consult audit HMAC key — the app refuses to boot without it wherever the
     consult route is served (SERVICE_TYPE "both" or "api"). Operator-provided with
     no subchart to source it from, so it is gated at render (docs/helm-chart-standard.md
     "Fail-loud credential gates"). Skipped with app.useExistingSecret: the key then
     lives in the operator's Secret, which the chart cannot read. The app also refuses
     the published example placeholders when ENV_NAME=production; that check stays
     in the app. */}}
{{- if and $servesAPI $ownSecret }}
{{- $consultKey := .Values.app.secrets.CONSULT_AUDIT_HMAC_KEY | default "" | toString }}
{{- if not $consultKey }}
{{- fail "\n\nERROR: app.secrets.CONSULT_AUDIT_HMAC_KEY is REQUIRED when SERVICE_TYPE serves the API (\"both\" or \"api\").\n   HMAC key of the bill consult audit's line fingerprint; the app refuses to boot without it.\n   Must be at least 32 characters, with no leading or trailing whitespace.\n   Generate with: openssl rand -hex 32 (outside local, source it from the platform secret manager)\n   or set app.useExistingSecret with a Secret that carries the key.\n" }}
{{- end }}
{{- if ne $consultKey (trim $consultKey) }}
{{- fail "\n\nERROR: app.secrets.CONSULT_AUDIT_HMAC_KEY must not have leading or trailing whitespace.\n   The app refuses it at boot. Generate with: openssl rand -hex 32\n" }}
{{- end }}
{{- if lt (len $consultKey) 32 }}
{{- fail "\n\nERROR: app.secrets.CONSULT_AUDIT_HMAC_KEY must be at least 32 characters.\n   Generate with: openssl rand -hex 32\n" }}
{{- end }}
{{- end }}

{{/* Valkey password (rate limiter). The app logs in as the default user with
     REDIS_PASSWORD. In production the password must be defined, never left for
     the subchart to generate: a renderer without cluster access (Argo CD) would
     generate a new one on every sync. Accepted: valkey.auth.existingSecret
     (preferred), valkey.auth.password, and for an external Valkey also
     app.secrets.REDIS_PASSWORD or the app.useExistingSecret Secret. */}}
{{- $vkAuth := (.Values.valkey | default dict).auth | default dict }}
{{- $vkBundled := eq (include "plugin-br-payments.valkeyBundled" .) "true" }}
{{- if and $vkBundled (ne (include "global.namespace" .) (include "plugin-br-payments.valkeyNamespace" .)) }}
{{- fail (printf "\n\nERROR: namespaceOverride %q differs from the namespace of the bundled Valkey (%q).\n   The app would read REDIS_PASSWORD from a Secret in another namespace and never start.\n   Drop namespaceOverride, or set valkey.enabled=false and point the app at an external Valkey.\n" (include "global.namespace" .) (include "plugin-br-payments.valkeyNamespace" .)) }}
{{- end }}
{{- with (and $vkBundled (include "plugin-br-payments.redisExplicitHost" .)) }}
{{- fail (printf "\n\nERROR: an external Valkey host (%q, from app.configmap.REDIS_HOST or datastores.redis.host) is set while Valkey is bundled (valkey.enabled=true).\n   The app would dial that host with the bundled Valkey's password. Set valkey.enabled=false to use the\n   external Valkey, or drop the host to use the bundled one. global.datastores.redis is ignored while bundled.\n" .) }}
{{- end }}
{{- if and $vkBundled .Values.app.secrets.REDIS_PASSWORD }}
{{- fail "\n\nERROR: app.secrets.REDIS_PASSWORD is not read with the bundled Valkey: the app reads the password from the Valkey Secret.\n   Set valkey.auth.existingSecret (preferred) or valkey.auth.password instead.\n" }}
{{- end }}
{{- if and $production (not $vkBundled) (not (include "plugin-br-payments.redisHost" .)) (or $vkAuth.existingSecret $vkAuth.password .Values.app.secrets.REDIS_PASSWORD) }}
{{- fail "\n\nERROR: a Valkey password is set but no REDIS_HOST resolves (valkey.enabled=false, production).\n   A password marks the move to an app image that counts its limits in Valkey, and in production\n   that image refuses to boot without REDIS_HOST. Set valkey.enabled=true for the bundled Valkey,\n   or set app.configmap.REDIS_HOST (or datastores.redis.host) for an external one.\n   While you defer Valkey, leave valkey.auth.existingSecret, valkey.auth.password\n   and app.secrets.REDIS_PASSWORD unset.\n" }}
{{- end }}
{{- if and $production (not $vkAuth.existingSecret) }}
{{- if and $vkBundled (not $vkAuth.password) }}
{{- fail "\n\nERROR: the Valkey password is REQUIRED in production (ENV_NAME / global.env.name \"production\", the default).\n   Set valkey.auth.existingSecret to a Secret holding it under valkey.auth.existingSecretPasswordKey\n   (default valkey-password), or valkey.auth.password. Left empty, the subchart would generate one\n   that a renderer without cluster access (Argo CD) regenerates on every sync.\n" }}
{{- end }}
{{- if and (not $vkBundled) (include "plugin-br-payments.redisHost" .) $ownSecret (not .Values.app.secrets.REDIS_PASSWORD) }}
{{- fail "\n\nERROR: the Valkey password is REQUIRED in production (ENV_NAME / global.env.name \"production\", the default).\n   With an external Valkey, set valkey.auth.existingSecret (key valkey.auth.existingSecretPasswordKey,\n   default valkey-password), app.secrets.REDIS_PASSWORD, or app.useExistingSecret with a Secret carrying REDIS_PASSWORD.\n" }}
{{- end }}
{{- end }}

{{/* Split-deployment API mode requires INTERNAL_WORKER_URL */}}
{{- if eq $svcType "api" }}
{{- if not .Values.app.configmap.INTERNAL_WORKER_URL }}
{{- fail "\n\nERROR: app.configmap.INTERNAL_WORKER_URL is REQUIRED when SERVICE_TYPE=\"api\".\n   API pods need to reach the worker pod's internal token endpoint.\n" }}
{{- end }}
{{- if and $ownSecret (not .Values.app.secrets.INTERNAL_API_KEY) }}
{{- fail "\n\nERROR: app.secrets.INTERNAL_API_KEY is REQUIRED when SERVICE_TYPE=\"api\".\n" }}
{{- end }}
{{- end }}

{{- end }}

{{/*
Generate annotation listing default-value warnings (non-blocking).
*/}}
{{- define "plugin-br-payments.secretWarnings" -}}
{{- $warnings := list -}}
{{- if .Values.postgresql.enabled -}}
{{- if eq (.Values.postgresql.auth.password | toString) "lerian" -}}
{{- $warnings = append $warnings "postgresql.auth.password is using default value 'lerian'" -}}
{{- end -}}
{{- end -}}
{{- if gt (len $warnings) 0 -}}
lerian.studio/security-warnings: {{ $warnings | join "; " | quote }}
{{- end -}}
{{- end -}}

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

{{/* Optional signed licence file: the Secret is mounted as a DIRECTORY (never
     subPath, so rotations propagate). Nil-safe for --reuse-values over old releases. */}}
{{- define "plugin-br-payments.licenseSecret" -}}
{{- (.Values.app.licenseFile | default dict).existingSecret | default "" -}}
{{- end -}}

{{- define "plugin-br-payments.licenseFileMount" -}}
{{- with include "plugin-br-payments.licenseSecret" . }}
volumeMounts:
  - name: license-file
    mountPath: /etc/lerian/license
    readOnly: true
{{- end }}
{{- end -}}

{{- define "plugin-br-payments.licenseFileVolume" -}}
{{- with include "plugin-br-payments.licenseSecret" . }}
- name: license-file
  secret:
    secretName: {{ . | quote }}
    items:
      - key: license
        path: license
{{- end }}
{{- end -}}
