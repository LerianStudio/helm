{{/*
br-ccs boot contract.

The app refuses to boot on a set of values that `helm lint` and `helm template`
used to accept: the operator only found out when the pod crash-looped, one
variable at a time. Each check below mirrors one boot refusal of the app, so the
same mistake now fails at render time with the variable to fix. App references
are to the bootstrap package of the br-ccs image.

Values are read the way templates/configmap.yaml renders them: a key in
brCcs.extraEnvVars wins, then brCcs.configmap, then the chart default.
Secret keys are refused in brCcs.extraEnvVars: it renders into the ConfigMap.
With brCcs.useExistingSecret the Secret is not visible here, so the checks on
secret values are skipped and the app stays the last gate for them.
*/}}

{{/* br-ccs.envValue — effective value of one env key (extraEnvVars > configmap > default). */}}
{{- define "br-ccs.envValue" -}}
{{- $extra := .context.Values.brCcs.extraEnvVars | default dict -}}
{{- $cm := .context.Values.brCcs.configmap | default dict -}}
{{- if hasKey $extra .key -}}
{{- $v := index $extra .key -}}{{- if not (kindIs "invalid" $v) -}}{{- toString $v | trim -}}{{- end -}}
{{- else if and (hasKey $cm .key) (not (kindIs "invalid" (index $cm .key))) (ne (toString (index $cm .key)) "") -}}
{{- toString (index $cm .key) | trim -}}
{{- else -}}
{{- toString (.default | default "") | trim -}}
{{- end -}}
{{- end -}}

{{/* br-ccs.cmValue — one brCcs.configmap key as the ConfigMap renders it: a
     present value as a string, a YAML boolean false included; "" when unset. */}}
{{- define "br-ccs.cmValue" -}}
{{- $cm := .context.Values.brCcs.configmap | default dict -}}
{{- if and (hasKey $cm .key) (not (kindIs "invalid" (index $cm .key))) -}}
{{- toString (index $cm .key) -}}
{{- end -}}
{{- end -}}

{{/* br-ccs.secretValue — effective value of one key the app reads from the Secret.
     A non-secret key (a client id) may come from extraEnvVars; a secret key in
     extraEnvVars is refused by check 0. */}}
{{- define "br-ccs.secretValue" -}}
{{- $extra := .context.Values.brCcs.extraEnvVars | default dict -}}
{{- $s := .context.Values.brCcs.secrets | default dict -}}
{{- if hasKey $extra .key -}}
{{- $v := index $extra .key -}}{{- if not (kindIs "invalid" $v) -}}{{- toString $v | trim -}}{{- end -}}
{{- else -}}
{{- toString (index $s .key | default "") | trim -}}
{{- end -}}
{{- end -}}

{{/* br-ccs.valkeyBundled — "true" when the bundled valkey subchart serves Redis:
     the subchart is on and REDIS_HOST is empty or exactly its Service name.
     Any other REDIS_HOST (configmap, datastores, global, extraEnvVars) is
     external Redis, even with the subchart left on. */}}
{{- define "br-ccs.valkeyBundled" -}}
{{- $vk := .Values.valkey | default dict -}}
{{- if and (ne (toString $vk.enabled) "false") (not $vk.external) -}}
{{- $defaultHost := include "br-ccs.valkey.defaultHost" . -}}
{{- $host := include "lerian-common.datastore.value" (dict "context" . "dedicated" (.Values.brCcs.datastores | default dict) "configmap" (.Values.brCcs.configmap | default dict) "type" "redis" "field" "host" "nativeKey" "REDIS_HOST" "default" $defaultHost) -}}
{{- $extra := .Values.brCcs.extraEnvVars | default dict -}}
{{- if hasKey $extra "REDIS_HOST" -}}{{- $host = toString (index $extra "REDIS_HOST") -}}{{- end -}}
{{- if has (trim $host) (list "" $defaultHost) -}}true{{- end -}}
{{- end -}}
{{- end -}}

{{/* br-ccs.streamingValue — one streaming key the way lerian-common.streaming.env
     resolves it: extraEnvVars, else a PRESENT brCcs.configmap key (an empty or null
     one included), else the global.streaming field. Trimmed string. */}}
{{- define "br-ccs.streamingValue" -}}
{{- $extra := .context.Values.brCcs.extraEnvVars | default dict -}}
{{- $cm := .context.Values.brCcs.configmap | default dict -}}
{{- $v := (((.context.Values.global | default dict).streaming | default dict) | dig .field "") -}}
{{- if hasKey $extra .key -}}{{- $v = index $extra .key -}}{{- else if hasKey $cm .key -}}{{- $v = index $cm .key -}}{{- end -}}
{{- if not (kindIs "invalid" $v) -}}{{- toString $v | trim -}}{{- end -}}
{{- end -}}

{{- define "br-ccs.validateBootContract" -}}
{{- $ctx := . -}}
{{- $useExisting := .Values.brCcs.useExistingSecret -}}
{{- $devNames := list "development" "develop" "dev" "local" "test" -}}
{{- $envRaw := include "br-ccs.envValue" (dict "context" $ctx "key" "ENV_NAME" "default" "production") -}}
{{- $envName := lower $envRaw -}}
{{- $isDev := has $envName $devNames -}}
{{- /* ENV_NAME feeds the logger (shared/envclass LoggerEnvironment): a
       development-class name in any case (local included), otherwise one of
       the zap profiles lib-observability accepts, byte-exact. "homolog" or "Production" render
       fine and the boot fails with "invalid environment". */ -}}
{{- if not (or $isDev (has $envRaw (list "production" "staging" "uat"))) -}}
{{- fail (printf "br-ccs: ENV_NAME=%q is not accepted by the app logger. Use production, staging or uat (lowercase), or a development name (development, develop, dev, local, test)." $envRaw) -}}
{{- end -}}
{{- $isProd := eq $envName "production" -}}
{{- $mt := include "br-ccs.multiTenantEnabled" $ctx -}}
{{- $extra := .Values.brCcs.extraEnvVars | default dict -}}
{{- $cm := .Values.brCcs.configmap | default dict -}}

{{- /* 0. Secret keys belong in brCcs.secrets: every brCcs.extraEnvVars entry is
       rendered into the ConfigMap, in plaintext for anyone who reads it. Checked
       with useExistingSecret too. The list is every credential the Secret
       renders (templates/secrets.yaml and the lerian-common streaming and
       multi-tenant blocks it includes): passwords, keys, tokens, client
       secrets. Ids, access-key ids and CA certificates are not credentials. */ -}}
{{- $secretKeys := list "LICENSE_KEY" "CCS_CRYPTO_MASTER_KEY" "POSTGRES_PASSWORD" "POSTGRES_REPLICA_PASSWORD" "REDIS_PASSWORD" "MULTI_TENANT_REDIS_PASSWORD" "STREAMING_SASL_PASSWORD" "MULTI_TENANT_SERVICE_API_KEY" "OBJECT_STORAGE_STA_SECRET_KEY" "OBJECT_STORAGE_CCS_SECRET_KEY" "REPORTER_CLIENT_SECRET" "STA_CLIENT_SECRET" "CRM_CLIENT_SECRET" "IDP_M2M_CLIENT_SECRET" "MES_GATEWAY_CLIENT_SECRET" "MES_WEBHOOK_SECRET" "MES_WEBHOOK_SECRET_PREVIOUS" -}}
{{- range $k := $secretKeys -}}
{{- if hasKey $extra $k -}}
{{- fail (printf "br-ccs: %s is a secret: set it in brCcs.secrets, not brCcs.extraEnvVars (extraEnvVars renders into the ConfigMap in plaintext)." $k) -}}
{{- end -}}
{{- end -}}

{{- /* 0a. The app reads the Valkey CA only from the file the chart mounts from
       brCcs.valkeyCaSecret; a CA in the Secret never reaches it and the TLS
       handshake fails. */ -}}
{{- if index (.Values.brCcs.secrets | default dict) "REDIS_CA_CERT" -}}
{{- fail "br-ccs: brCcs.secrets.REDIS_CA_CERT is not read by the app. Put the Valkey CA (PEM) in a Secret under the key valkey-ca.pem and name it in brCcs.valkeyCaSecret." -}}
{{- end -}}

{{- /* 0b. Booleans the app parses strictly (lib-commons v7.26.0 commons/os.go
        parseEnvBool): exactly "true" or "false" after trimming, so "1", "t",
        "TRUE" or "yes" render fine and are refused at boot. Empty keeps the
        chart or app default. */ -}}
{{- range $b := list (dict "key" "CIRCUIT_BREAKER_ENABLED" "default" "true") (dict "key" "CCS_DETAIL_MESSAGE_EMIT_ENABLED" "default" "") -}}
{{- $v := include "br-ccs.envValue" (dict "context" $ctx "key" $b.key "default" $b.default) -}}
{{- if and $v (not (has $v (list "true" "false"))) -}}
{{- fail (printf "br-ccs: %s must be exactly \"true\" or \"false\" (the app refuses any other spelling at boot); got %q." $b.key $v) -}}
{{- end -}}
{{- end -}}

{{- /* 1. Inbound auth switch (shared/envclass ResolveAuthSwitch, config.go:957).
       Exactly "true" or "false"; "false" only in a development-class ENV_NAME. */ -}}
{{- $auth := "" -}}
{{- if hasKey $extra "PLUGIN_AUTH_ENABLED" -}}
{{- $auth = toString (index $extra "PLUGIN_AUTH_ENABLED") | trim -}}
{{- else -}}
{{- $auth = include "lerian-common.globalValue" (dict "context" $ctx "configmap" $cm "block" "auth" "field" "enabled" "nativeKey" "PLUGIN_AUTH_ENABLED" "default" "true") | trim -}}
{{- end -}}
{{- if not (has $auth (list "true" "false")) -}}
{{- fail (printf "br-ccs: PLUGIN_AUTH_ENABLED must be exactly \"true\" or \"false\" (got %q). Set brCcs.configmap.PLUGIN_AUTH_ENABLED or global.auth.enabled." $auth) -}}
{{- end -}}
{{- if and (eq $auth "false") (or $mt (not $isDev)) -}}
{{- fail (printf "br-ccs: PLUGIN_AUTH_ENABLED=false is only accepted with a development ENV_NAME (development, develop, dev, local, test) in single-tenant mode; got ENV_NAME=%q, multi-tenant=%v. Set PLUGIN_AUTH_ENABLED=\"true\" and PLUGIN_AUTH_HOST." $envName (ne $mt "")) -}}
{{- end -}}

{{- /* 2. With auth on: PLUGIN_AUTH_HOST and, in single-tenant mode, the Reporter
       and STA M2M pairs, even with STA_ENABLED=false (config_validation.go:234-318);
       multi-tenant reads each client's pair from the Secrets Manager. */ -}}
{{- if eq $auth "true" -}}
{{- $authHost := "" -}}
{{- if hasKey $extra "PLUGIN_AUTH_HOST" -}}
{{- $authHost = toString (index $extra "PLUGIN_AUTH_HOST") | trim -}}
{{- else -}}
{{- $authHost = include "lerian-common.globalValue" (dict "context" $ctx "configmap" $cm "block" "auth" "field" "host" "nativeKey" "PLUGIN_AUTH_HOST" "default" "") | trim -}}
{{- end -}}
{{- if not $authHost -}}
{{- fail "br-ccs: PLUGIN_AUTH_HOST is required when PLUGIN_AUTH_ENABLED=true. Set brCcs.configmap.PLUGIN_AUTH_HOST or global.auth.host (the plugin-access-manager URL)." -}}
{{- end -}}
{{- if not (or $useExisting $mt) -}}
{{- range $k := list "REPORTER_CLIENT_ID" "REPORTER_CLIENT_SECRET" "STA_CLIENT_ID" "STA_CLIENT_SECRET" -}}
{{- if not (include "br-ccs.secretValue" (dict "context" $ctx "key" $k)) -}}
{{- fail (printf "br-ccs: brCcs.secrets.%s is required when PLUGIN_AUTH_ENABLED=true (the app requires the Reporter and STA M2M credentials even with STA_ENABLED=false)." $k) -}}
{{- end -}}
{{- end -}}
{{- end -}}
{{- end -}}

{{- /* 3. Object-storage encryption: a bound bucket needs an explicit SSE posture
       (config_storage_encryption.go:148-200). The chart always binds both
       buckets (default names), so both need it. */ -}}
{{- range $b := list (dict "prefix" "OBJECT_STORAGE_STA" "bucket" "sta-files") (dict "prefix" "OBJECT_STORAGE_CCS" "bucket" "lerian-ccs") -}}
{{- $bucket := include "br-ccs.envValue" (dict "context" $ctx "key" (printf "%s_BUCKET" $b.prefix) "default" $b.bucket) -}}
{{- if $bucket -}}
{{- $algVar := printf "%s_SSE_ALGORITHM" $b.prefix -}}
{{- $alg := lower (include "br-ccs.envValue" (dict "context" $ctx "key" $algVar)) -}}
{{- if not $alg -}}
{{- fail (printf "br-ccs: brCcs.configmap.%s is required (bucket %q is bound). Accepted values: AES256 (recommended), none (development only)." $algVar $bucket) -}}
{{- end -}}
{{- if not (has $alg (list "aes256" "none")) -}}
{{- fail (printf "br-ccs: %s=%q is not accepted. Accepted values: AES256, none (the image does not support aws:kms)." $algVar $alg) -}}
{{- end -}}
{{- if and (eq $alg "none") (not $isDev) -}}
{{- fail (printf "br-ccs: %s=none is only accepted with a development ENV_NAME; got ENV_NAME=%q. Use AES256." $algVar $envName) -}}
{{- end -}}
{{- end -}}
{{- end -}}

{{- /* 4a. Key mode: MASTER_KEY_PROVIDER blank or envvar wraps credentials under the master key;
       aws-kms uses one KMS key per tenant and declarant, needing KMS_AWS_KEY_NAMESPACE,
       KMS_AWS_KEY_ROLE_ARN, AWS_REGION, image 1.4.0-beta.20+ and no master key. */ -}}
{{- $provider := include "br-ccs.envValue" (dict "context" $ctx "key" "MASTER_KEY_PROVIDER") -}}
{{- if not (has $provider (list "" "envvar" "aws-kms")) -}}
{{- fail (printf "br-ccs: MASTER_KEY_PROVIDER must be envvar, aws-kms or blank (got %q)." $provider) -}}
{{- end -}}
{{- if eq $provider "aws-kms" -}}
{{- /* 1.4.0-beta.20 is the first image that reads aws-kms; later prereleases and 1.4.0 pass. */ -}}
{{- $kmsTag := first (splitList "@" (include "br-ccs.defaultTag" .)) -}}
{{- if not (semverCompare ">=1.4.0-beta.20" $kmsTag) -}}
{{- fail (printf "br-ccs: MASTER_KEY_PROVIDER=aws-kms needs br-ccs 1.4.0-beta.20 or later; the image tag is %s (set brCcs.image.tag). 1.4.0 cannot read data 1.3.1 wrote: follow the br-ccs runbook before the cutover." $kmsTag) -}}
{{- end -}}
{{- range $k := list "KMS_AWS_KEY_NAMESPACE" "KMS_AWS_KEY_ROLE_ARN" "AWS_REGION" -}}
{{- if not (include "br-ccs.envValue" (dict "context" $ctx "key" $k)) -}}
{{- fail (printf "br-ccs: %s is required with MASTER_KEY_PROVIDER=aws-kms (set brCcs.configmap.%s)." $k $k) -}}
{{- end -}}
{{- end -}}
{{- if not (regexMatch "^[a-z0-9]{1,32}$" (include "br-ccs.envValue" (dict "context" $ctx "key" "KMS_AWS_KEY_NAMESPACE"))) -}}
{{- fail "br-ccs: KMS_AWS_KEY_NAMESPACE must match ^[a-z0-9]{1,32}$ (lowercase letters and digits, no hyphen)." -}}
{{- end -}}
{{- if index (.Values.brCcs.secrets | default dict) "CCS_CRYPTO_MASTER_KEY" -}}
{{- fail "br-ccs: brCcs.secrets.CCS_CRYPTO_MASTER_KEY must not be set with MASTER_KEY_PROVIDER=aws-kms (the KMS keys replace it)." -}}
{{- end -}}
{{- else -}}
{{- range $k := list "KMS_AWS_KEY_NAMESPACE" "KMS_AWS_KEY_ROLE_ARN" -}}
{{- if include "br-ccs.envValue" (dict "context" $ctx "key" $k) -}}
{{- fail (printf "br-ccs: %s needs MASTER_KEY_PROVIDER=aws-kms (the image refuses it otherwise)." $k) -}}
{{- end -}}
{{- end -}}
{{- end -}}
{{- if not $useExisting -}}
{{- /* 4. License, in every environment (config_validation.go:130-139). The chart
       mounts no license file, so a LICENSE_FILE_PATH set through extraEnvVars
       points at nothing: LICENSE_KEY is the only route it can deliver. */ -}}
{{- if not (include "br-ccs.secretValue" (dict "context" $ctx "key" "LICENSE_KEY")) -}}
{{- fail "br-ccs: brCcs.secrets.LICENSE_KEY is required in every environment (the app refuses to boot without a license)." -}}
{{- end -}}
{{- /* 5. Crypto master key (only without MASTER_KEY_PROVIDER=aws-kms): hex AES-256, 64 chars (factory_crypto.go:70-77).
       The shape check skips an argocd-vault-plugin placeholder (<path:...>):
       the plugin replaces it after the render, and the app sees the key. */ -}}
{{- $masterKey := include "br-ccs.secretValue" (dict "context" $ctx "key" "CCS_CRYPTO_MASTER_KEY") -}}
{{- if and (ne $provider "aws-kms") (not $masterKey) -}}
{{- fail "br-ccs: brCcs.secrets.CCS_CRYPTO_MASTER_KEY is required: AES-256 key, 64 hex chars (openssl rand -hex 32)." -}}
{{- end -}}
{{- if and $masterKey (not (hasPrefix "<path:" $masterKey)) (not (regexMatch "^[0-9a-fA-F]{64}$" $masterKey)) -}}
{{- fail (printf "br-ccs: brCcs.secrets.CCS_CRYPTO_MASTER_KEY must be 64 hex chars (openssl rand -hex 32); got %d chars or a non-hex value." (len $masterKey)) -}}
{{- end -}}
{{- end -}}

{{- /* 6. Production gates (config_validation.go:63-193): TRUSTED_PROXIES and
       CORS_ALLOWED_ORIGINS, both non-empty and without a wildcard. */ -}}
{{- if $isProd -}}
{{- $proxies := list -}}
{{- range $p := splitList "," (include "br-ccs.envValue" (dict "context" $ctx "key" "TRUSTED_PROXIES")) -}}{{- if trim $p -}}{{- $proxies = append $proxies (trim $p) -}}{{- end -}}{{- end -}}
{{- if not $proxies -}}
{{- fail "br-ccs: brCcs.configmap.TRUSTED_PROXIES is required when ENV_NAME=production (comma-separated IPs or CIDRs of the L7 proxies, e.g. 10.0.0.0/8)." -}}
{{- end -}}
{{- if or (has "0.0.0.0/0" $proxies) (has "::/0" $proxies) -}}
{{- fail "br-ccs: TRUSTED_PROXIES must not contain 0.0.0.0/0 or ::/0 when ENV_NAME=production." -}}
{{- end -}}
{{- $origins := list -}}
{{- range $o := splitList "," (include "br-ccs.envValue" (dict "context" $ctx "key" "CORS_ALLOWED_ORIGINS")) -}}{{- if trim $o -}}{{- $origins = append $origins (trim $o) -}}{{- end -}}{{- end -}}
{{- if not $origins -}}
{{- fail "br-ccs: brCcs.configmap.CORS_ALLOWED_ORIGINS is required when ENV_NAME=production (comma-separated origins, e.g. https://console.example.com)." -}}
{{- end -}}
{{- if has "*" $origins -}}
{{- fail "br-ccs: CORS_ALLOWED_ORIGINS must not contain \"*\" when ENV_NAME=production." -}}
{{- end -}}
{{- end -}}

{{- /* 7. Reporter detail templates, an ID or a NAME each: CCS0002, CCS0004 and
       ACCS005 with message emission on (default), ACCS005 alone with it off
       (config_detail_reporter.go:93-132). */ -}}
{{- $emit := include "br-ccs.envValue" (dict "context" $ctx "key" "CCS_DETAIL_MESSAGE_EMIT_ENABLED") -}}
{{- $needed := list "CCS0002" "CCS0004" "ACCS005" -}}
{{- if eq $emit "false" -}}{{- $needed = list "ACCS005" -}}{{- end -}}
{{- range $t := $needed -}}
{{- if and (not (include "br-ccs.envValue" (dict "context" $ctx "key" (printf "REPORTER_TEMPLATE_ID_%s" $t)))) (not (include "br-ccs.envValue" (dict "context" $ctx "key" (printf "REPORTER_TEMPLATE_NAME_%s" $t)))) -}}
{{- fail (printf "br-ccs: brCcs.configmap.REPORTER_TEMPLATE_NAME_%s (or REPORTER_TEMPLATE_ID_%s) is required: the app renders the %s detail answer through the Reporter." $t $t $t) -}}
{{- end -}}
{{- end -}}

{{- /* 9. CRM: absolute URL, https outside development (extensions_crm.go:87-111). */ -}}
{{- $crmURL := include "br-ccs.envValue" (dict "context" $ctx "key" "CRM_URL") -}}
{{- if not (regexMatch "^[A-Za-z][A-Za-z0-9+.-]*://[^/?#]+" $crmURL) -}}
{{- fail "br-ccs: brCcs.configmap.CRM_URL is required: the absolute URL of the Midaz CRM (https outside development)." -}}
{{- end -}}
{{- if and (not $isDev) (not (hasPrefix "https://" (lower $crmURL))) -}}
{{- fail (printf "br-ccs: CRM_URL must use https outside a development ENV_NAME; got ENV_NAME=%q." $envName) -}}
{{- end -}}
{{- /* 9a. Multi-tenant (config_multitenant.go, extensions_multitenant.go): the
        Tenant Manager URL and its Redis are required by the ConfigMap, the API key
        by the Secret; AWS_REGION and an environment the tenant lookup accepts
        (ENVIRONMENT_NAME, else ENV_NAME: development, staging or production) are
        checked here; fixed Reporter template ids would serve one client's id to all. */ -}}
{{- if $mt -}}
{{- if not (include "br-ccs.envValue" (dict "context" $ctx "key" "AWS_REGION")) -}}
{{- fail "br-ccs: brCcs.configmap.AWS_REGION is required in multi-tenant mode: the region of the AWS Secrets Manager that holds each client's machine credentials." -}}
{{- end -}}
{{- $tenantEnv := include "br-ccs.envValue" (dict "context" $ctx "key" "ENVIRONMENT_NAME") -}}
{{- $tenantEnvKey := "ENVIRONMENT_NAME" -}}
{{- if not $tenantEnv -}}{{- $tenantEnv = $envRaw -}}{{- $tenantEnvKey = "ENV_NAME" -}}{{- end -}}
{{- if not (has $tenantEnv (list "development" "staging" "production")) -}}
{{- fail (printf "br-ccs: multi-tenant mode needs %s to be development, staging or production (got %q). Set brCcs.configmap.ENVIRONMENT_NAME when ENV_NAME is another name." $tenantEnvKey $tenantEnv) -}}
{{- end -}}
{{- range $t := list "ACCS001" "CCS0002" "CCS0004" "ACCS005" -}}
{{- if include "br-ccs.envValue" (dict "context" $ctx "key" (printf "REPORTER_TEMPLATE_ID_%s" $t)) -}}
{{- fail (printf "br-ccs: REPORTER_TEMPLATE_ID_%s is set, and multi-tenant mode accepts only the REPORTER_TEMPLATE_NAME_* variables (each client's Reporter mints its own ids)." $t) -}}
{{- end -}}
{{- end -}}
{{- end -}}

{{- /* 9a'. Outside a development-class ENV_NAME the app refuses a multi-tenant
        boot with ALLOW_INSECURE_REDIS on (tls_enforcement.go
        ValidateMultiTenantTLS); the bundled valkey serves no TLS and gets it. */ -}}
{{- if and $mt (not $isDev) (include "br-ccs.valkeyBundled" $ctx) -}}
{{- fail (printf "br-ccs: the bundled valkey serves no TLS, and the app refuses plaintext Redis in multi-tenant mode outside a development ENV_NAME (development, develop, dev, local, test); got ENV_NAME=%q. Use an external Valkey with TLS: set valkey.enabled=false and brCcs.configmap.REDIS_HOST." $envRaw) -}}
{{- end -}}

{{- /* 9a''. Outside a development-class ENV_NAME the app refuses a multi-tenant
        boot whose buckets run with DISABLE_SSL on or an http:// endpoint, whose
        IdP host is not https://, or whose tenant-event Redis has TLS off (tls_enforcement.go ValidateMultiTenantTLS). The chart defaults
        both to TLS there (configmap.yaml); an explicit plaintext value fails here. */ -}}
{{- if and $mt (not $isDev) -}}
{{- range $b := list (dict "prefix" "OBJECT_STORAGE_STA" "bucket" "sta-files") (dict "prefix" "OBJECT_STORAGE_CCS" "bucket" "lerian-ccs") -}}
{{- $p := $b.prefix -}}
{{- /* A blank value reads as the lib-commons default, false. */ -}}
{{- if ne (include "br-ccs.envValue" (dict "context" $ctx "key" (printf "%s_DISABLE_SSL" $p) "default" "false") | default "false") "false" -}}
{{- fail (printf "br-ccs: brCcs.configmap.%s_DISABLE_SSL must be \"false\" in multi-tenant mode outside a development ENV_NAME; got ENV_NAME=%q." $p $envRaw) -}}
{{- end -}}
{{- /* A bound bucket's endpoint must be https://; empty selects the AWS default. */ -}}
{{- $ep := include "br-ccs.envValue" (dict "context" $ctx "key" (printf "%s_ENDPOINT" $p)) -}}
{{- if and $ep (include "br-ccs.envValue" (dict "context" $ctx "key" (printf "%s_BUCKET" $p) "default" $b.bucket)) (not (hasPrefix "https://" (lower $ep))) -}}
{{- fail (printf "br-ccs: brCcs.configmap.%s_ENDPOINT must be an https:// URL in multi-tenant mode outside a development ENV_NAME; got %q." $p $ep) -}}
{{- end -}}
{{- end -}}
{{- /* The IdP receives every client secret: PLUGIN_AUTH_HOST must be https://. */ -}}
{{- $idp := "" -}}
{{- if hasKey $extra "PLUGIN_AUTH_HOST" -}}
{{- $idp = toString (index $extra "PLUGIN_AUTH_HOST") | trim -}}
{{- else -}}
{{- $idp = include "lerian-common.globalValue" (dict "context" $ctx "configmap" $cm "block" "auth" "field" "host" "nativeKey" "PLUGIN_AUTH_HOST" "default" "") | trim -}}
{{- end -}}
{{- if and $idp (not (hasPrefix "https://" (lower $idp))) -}}
{{- fail (printf "br-ccs: PLUGIN_AUTH_HOST must be an https:// URL in multi-tenant mode outside a development ENV_NAME (brCcs.configmap.PLUGIN_AUTH_HOST or global.auth.host); got %q." $idp) -}}
{{- end -}}
{{- $gmt := (.Values.global | default dict).multiTenant | default dict -}}
{{- $redisTls := $gmt.redisTls | default "true" | toString -}}
{{- if hasKey $extra "MULTI_TENANT_REDIS_TLS" -}}{{- $redisTls = toString (index $extra "MULTI_TENANT_REDIS_TLS") | trim -}}
{{- else if hasKey $cm "MULTI_TENANT_REDIS_TLS" -}}{{- $redisTls = toString (index $cm "MULTI_TENANT_REDIS_TLS") -}}{{- end -}}
{{- if ne $redisTls "true" -}}
{{- fail (printf "br-ccs: MULTI_TENANT_REDIS_TLS must be \"true\" in multi-tenant mode outside a development ENV_NAME (the tenant-event Redis needs TLS); got ENV_NAME=%q." $envRaw) -}}
{{- end -}}
{{- end -}}

{{- /* 9b. Streaming has no off switch: single-tenant needs STREAMING_BROKERS
        (config_streaming.go); multi-tenant takes each client's brokers from
        the Tenant Manager. Outside a development-class ENV_NAME the broker leg
        must be secured (validateBrokerLeg, lib-streaming ValidateSecuredLeg):
        TLS on, a SASL mechanism and username, no plaintext SASL (the lerian-common
        streaming blocks refuse a mechanism without its password). */ -}}
{{- if not $mt -}}
{{- $brokers := include "br-ccs.streamingValue" (dict "context" $ctx "key" "STREAMING_BROKERS" "field" "brokers") -}}
{{- if not $brokers -}}
{{- fail "br-ccs: STREAMING_BROKERS is required in single-tenant mode (brCcs.configmap.STREAMING_BROKERS or global.streaming.brokers): the app has no streaming off switch." -}}
{{- end -}}
{{- if not $isDev -}}
{{- if ne (include "br-ccs.streamingValue" (dict "context" $ctx "key" "STREAMING_TLS_ENABLED" "field" "tlsEnabled")) "true" -}}
{{- fail (printf "br-ccs: STREAMING_TLS_ENABLED must be true outside a development ENV_NAME (brCcs.configmap.STREAMING_TLS_ENABLED or global.streaming.tlsEnabled); got ENV_NAME=%q." $envRaw) -}}
{{- end -}}
{{- if eq (include "br-ccs.streamingValue" (dict "context" $ctx "key" "STREAMING_SASL_ALLOW_PLAINTEXT" "field" "saslAllowPlaintext")) "true" -}}
{{- fail "br-ccs: STREAMING_SASL_ALLOW_PLAINTEXT must be false outside a development ENV_NAME." -}}
{{- end -}}
{{- if not (include "br-ccs.streamingValue" (dict "context" $ctx "key" "STREAMING_SASL_MECHANISM" "field" "saslMechanism")) -}}
{{- fail "br-ccs: STREAMING_SASL_MECHANISM is required outside a development ENV_NAME (PLAIN, SCRAM-SHA-256 or SCRAM-SHA-512; brCcs.configmap.STREAMING_SASL_MECHANISM or global.streaming.saslMechanism)." -}}
{{- end -}}
{{- /* lib-streaming refuses a mechanism without its username and password; the password only comes from brCcs.secrets (extraEnvVars is refused by check 0). */ -}}
{{- if not (include "br-ccs.streamingValue" (dict "context" $ctx "key" "STREAMING_SASL_USERNAME" "field" "saslUsername")) -}}
{{- fail "br-ccs: STREAMING_SASL_USERNAME is required outside a development ENV_NAME (brCcs.configmap.STREAMING_SASL_USERNAME, brCcs.extraEnvVars or global.streaming.saslUsername)." -}}
{{- end -}}
{{- if and (not $useExisting) (not (include "br-ccs.secretValue" (dict "context" $ctx "key" "STREAMING_SASL_PASSWORD"))) -}}
{{- fail "br-ccs: brCcs.secrets.STREAMING_SASL_PASSWORD is required outside a development ENV_NAME (or brCcs.useExistingSecret with the key in that Secret)." -}}
{{- end -}}
{{- end -}}
{{- end -}}

{{- /* 10. Reporter: the app always dials it and no longer reads REPORTER_ENABLED
        (extensions_reporter.go:445-456); its handler rides the circuit breaker. */ -}}
{{- if not (include "br-ccs.envValue" (dict "context" $ctx "key" "REPORTER_URL")) -}}
{{- fail "br-ccs: brCcs.configmap.REPORTER_URL is required: the app always dials the Reporter (REPORTER_ENABLED is no longer read)." -}}
{{- end -}}
{{- if ne (include "br-ccs.envValue" (dict "context" $ctx "key" "CIRCUIT_BREAKER_ENABLED" "default" "true")) "true" -}}
{{- fail "br-ccs: CIRCUIT_BREAKER_ENABLED must be \"true\": the Reporter integration refuses to boot without the circuit breaker." -}}
{{- end -}}
{{- end -}}
