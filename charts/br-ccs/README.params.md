# Parameters

## Parameters

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| `global.externalPostgresDefinitions` | string | `{}` | Bootstrap job for external PostgreSQL: creates databases, roles, and grants privileges |
| `global.externalPostgresDefinitions.enabled` | bool | `false` | Enable or disable the PostgreSQL bootstrap job |
| `global.externalPostgresDefinitions.connection` | string | `{}` | PostgreSQL connection settings |
| `global.externalPostgresDefinitions.connection.host` | string | `"br-ccs-postgresql-primary"` | PostgreSQL host |
| `global.externalPostgresDefinitions.connection.port` | string | `"5432"` | PostgreSQL port |
| `global.externalPostgresDefinitions.postgresAdminLogin` | string | `{}` | Admin credentials for PostgreSQL |
| `global.externalPostgresDefinitions.postgresAdminLogin.useExistingSecret.name` | string | `""` | Name of existing secret containing DB_USER_ADMIN and DB_ADMIN_PASSWORD keys |
| `global.externalPostgresDefinitions.postgresAdminLogin.username` | string | `"postgres"` | Admin username (ignored if useExistingSecret.name is set) |
| `global.externalPostgresDefinitions.postgresAdminLogin.password` | string | `""` | Admin password (ignored if useExistingSecret.name is set) |
| `global.externalPostgresDefinitions.brCcsCredentials` | string | `{}` | Credentials for the br-ccs role created by the job |
| `global.externalPostgresDefinitions.brCcsCredentials.useExistingSecret.name` | string | `""` | Name of existing secret containing DB_PASSWORD_BR_CCS key |
| `global.externalPostgresDefinitions.brCcsCredentials.password` | string | `""` | Password for the br-ccs role (ignored if useExistingSecret.name is set) |
| `global.observability` | string | `{}` | Env-wide observability, consumed by lerian-common.otel.env. Declare once at the umbrella level; a component brCcs.configmap.<KEY> still overrides per-service. Precedence: brCcs.configmap.<KEY> > global.observability.<field> > chart default. Fields: enabled, otlpEndpoint, deploymentEnvironment, allowInsecureOtel (ALLOW_INSECURE_OTEL reason for the plaintext node-local collector hop). |
| `global.observability.enabled` | bool | `false` | Enable telemetry export (ENABLE_TELEMETRY). Unset → chart default "false". |
| `global.observability.otlpEndpoint` | string | `""` | OTLP collector endpoint (OTEL_EXPORTER_OTLP_ENDPOINT). Unset → chart default "". null → the shared library's "midaz-grafana:4317". |
| `global.observability.deploymentEnvironment` | string | `"production"` | Deployment environment tag (OTEL_RESOURCE_DEPLOYMENT_ENVIRONMENT). Unset → "production". |
| `global.datastores` | object | `{}` | Env-wide datastore mask, consumed by lerian-common.datastore.value. Declare a SHARED instance once here; a DEDICATED per-service instance goes under brCcs.datastores; a component brCcs.configmap.<KEY> still overrides everything. Precedence: brCcs.configmap.<KEY> > brCcs.datastores.<type>.<field> > global.datastores.<type>.<field> > chart default. Leave empty ({}) to keep the bundled-subchart / native-key defaults. |
| `global.multiTenant` | object | `{}` | Env-wide multi-tenant infra (tenant-manager URL + its Redis), consumed by lerian-common.multiTenant.env. Declare once; a component brCcs.configmap.<KEY> still overrides. Only consulted when multi-tenancy is enabled (see brCcs.multiTenant.enabled), where the URL and the Redis host are required. |
| `global.streaming` | object | `{}` | Env-wide streaming (lib-streaming → Kafka), consumed by lerian-common.streaming.env. Single-tenant only (each multi-tenant client brings its own brokers). SASL/broker contract; STREAMING_SASL_PASSWORD is a secret. brokers is required in single-tenant. |
| `global.auth` | object | `{}` | Env-wide inbound auth (plugin-access-manager), consumed by lerian-common.globalValue (block "auth"). A component brCcs.configmap.PLUGIN_AUTH_* still overrides. Leave empty ({}) for the chart defaults (PLUGIN_AUTH_ENABLED=true, HOST unset; the chart then requires brCcs.configmap.PLUGIN_AUTH_HOST). |
| `brCcs.multiTenant` | string | `{}` | Multi-tenancy toggle (grouped API for MULTI_TENANT_ENABLED). The tenant-manager URL + Redis infra come from global.multiTenant (or brCcs.configmap.MULTI_TENANT_*). Precedence for the toggle: brCcs.configmap.MULTI_TENANT_ENABLED > brCcs.multiTenant.enabled > "false". Multi-tenant also needs brCcs.secrets.MULTI_TENANT_SERVICE_API_KEY, brCcs.configmap.AWS_REGION and a development, staging or production environment (ENV_NAME, or ENVIRONMENT_NAME). It opens no installation database: no migration Job, no init wait, no POSTGRES_* values. |
| `brCcs.multiTenant.enabled` | bool | `false` | Enable multi-tenancy (MULTI_TENANT_ENABLED) |
| `brCcs.datastores` | object | `{}` | Dedicated datastore mask for THIS service (see global.datastores for the shared form + precedence). Same fields as global.datastores; wins over global, loses to brCcs.configmap.<KEY>. Leave empty ({}) to keep the bundled-subchart / native defaults. |
| `brCcs.valkeyCaSecret` | string | `""` | Name of a Secret holding the Valkey CA (PEM) under the key valkey-ca.pem, mounted at /etc/br-ccs/tls/valkey-ca.pem, which the app uses when it exists. Leave empty for system trust. |
| `brCcs.name` | string | `br-ccs` | Service name |
| `brCcs.enabled` | bool | `true` | Enable or disable the br-ccs service |
| `brCcs.replicaCount` | int | `2` | Number of replicas for the br-ccs service |
| `brCcs.revisionHistoryLimit` | int | `10` | Number of old ReplicaSets to retain for deployment rollback |
| `brCcs.image.repository` | string | `ghcr.io/lerianstudio/br-ccs` | Repository for the br-ccs service container image |
| `brCcs.image.pullPolicy` | string | `IfNotPresent` | Image pull policy |
| `brCcs.image.tag` | string | `"1.2.0"` | Image tag used for deployment |
| `brCcs.migrations` | string | `{}` | PostgreSQL migrations job (Helm hook; ArgoCD PreSync for external PG, PostSync for the bundled subchart). Runs the dedicated br-ccs-migrations image (golang-migrate runner; the app image never migrates). The chart-managed Secret is rendered as an earlier hook so it exists before the migration hook — migrations run against the chart-managed Secret with NO pre-existing Secret required. Set useExistingSecret only to read POSTGRES_PASSWORD from an operator-provisioned Secret instead. |
| `brCcs.migrations.enabled` | bool | `true` | Enable or disable the migrations job. |
| `brCcs.migrations.useExistingSecret` | bool | `false` | Optional. When true, migrations read POSTGRES_PASSWORD from a pre-existing Secret (existingSecretName) instead of the chart-managed Secret hook. |
| `brCcs.migrations.existingSecretName` | string | `""` | Name of the pre-existing Secret containing POSTGRES_PASSWORD (only used when useExistingSecret=true). |
| `brCcs.migrations.path` | string | `"/migrations"` | MIGRATIONS_PATH inside the migrations image (embedded at /migrations). |
| `brCcs.migrations.image.repository` | string | `ghcr.io/lerianstudio/br-ccs-migrations` | Repository for the migrations runner image |
| `brCcs.migrations.image.tag` | string | `""` | Tag for the migrations image. Defaults to the app image tag (brCcs.image.tag, or the chart appVersion) when left empty. |
| `brCcs.migrations.image.pullPolicy` | string | `IfNotPresent` | Image pull policy |
| `brCcs.migrations.backoffLimit` | int | `3` | Maximum number of retries before the Job is considered failed |
| `brCcs.imagePullSecrets` | list | `[]` | Secrets for pulling images from a private registry |
| `brCcs.nameOverride` | string | `""` | Overrides the default generated name by Helm |
| `brCcs.fullnameOverride` | string | `""` | Overrides the full name generated by Helm |
| `brCcs.podAnnotations` | object | `{}` | Pod annotations for additional metadata |
| `brCcs.securityContext.runAsGroup` | int | `1000` | Defines the group ID for the user running the process inside the container |
| `brCcs.securityContext.runAsUser` | int | `1000` | Defines the user ID for the process running inside the container |
| `brCcs.securityContext.runAsNonRoot` | bool | `true` | Ensures the process does not run as root |
| `brCcs.securityContext.readOnlyRootFilesystem` | bool | `true` | Defines the root filesystem as read-only |
| `brCcs.health` | object | `{"stack":"go"}` | Health preset (lerian-common.health). The preset owns the probes (served on the internal port 8099, never through the Ingress), HEALTH_PORT, SHUTDOWN_*, the grace period, the rollout strategy and the PodDisruptionBudget; none is a value. |
| `brCcs.service.type` | string | `ClusterIP` | Kubernetes service type |
| `brCcs.service.port` | int | `4030` | Port for the HTTP API |
| `brCcs.ingress.enabled` | bool | `false` | Enable or disable ingress |
| `brCcs.ingress.className` | string | `""` | Ingress class name |
| `brCcs.ingress.annotations` | object | `{}` | Additional ingress annotations |
| `brCcs.ingress.tls` | list | `[]` | TLS configuration for ingress |
| `brCcs.resources.limits` | string | `{}` | CPU and memory limits for pods |
| `brCcs.resources.requests` | string | `{}` | Minimum CPU and memory requests |
| `brCcs.autoscaling.enabled` | bool | `true` | Enable or disable horizontal pod autoscaling |
| `brCcs.autoscaling.minReplicas` | int | `2` | Minimum number of replicas |
| `brCcs.autoscaling.maxReplicas` | int | `5` | Maximum number of replicas |
| `brCcs.autoscaling.targetCPUUtilizationPercentage` | int | `80` | Target CPU utilization percentage for autoscaling |
| `brCcs.nodeSelector` | object | `{}` | Node selector for scheduling pods on specific nodes |
| `brCcs.tolerations` | list | `[]` | Tolerations for scheduling on tainted nodes |
| `brCcs.affinity` | object | `{}` | Affinity rules for pod scheduling |
| `brCcs.hostAliases` | list | `[]` | Host aliases for custom DNS resolution inside the pod |
| `brCcs.configmap` | object | `templates/configmap.yaml` | PRIMARY override surface (escape hatch). TIERED model: dependency connections (postgres/redis, multiTenant, otel, streaming, auth) are the typed, documented knobs: the datastore mask (brCcs.datastores + global.datastores) and the global.* dependency blocks (streaming brokers and SASL come from global.streaming or brCcs.configmap.STREAMING_*). EVERYTHING ELSE (outbox, swagger, cors, sta/reporter integration, object storage, timeouts, retention, tuning) has its default in templates/configmap.yaml and is reached ONLY here: set a raw NATIVE_KEY to override it, or to pass an optional/opt-in key (e.g. SERVER_TLS_CERT_FILE, CCS_DETAIL_*, ENVIRONMENT_NAME). Precedence: brCcs.configmap.<KEY> > chart default. A key the image does not read is refused by the schema. Optional keys rendered ONLY when set (skipped if the same key is in brCcs.extraEnvVars): CRM_URL/CRM_M2M_TARGET_SERVICE, IDP_DECLARATION_ENABLED/IDP_HOST, REPORTER_TEMPLATE_{ID,NAME}_*, CCS_REPORTER_POLL_*, BATCH_SCHEDULER_*/BATCH_SCHEDULE_HUMAN_APPROVAL_MARGIN_MIN, STA_FILE_HASH_VERIFY_ENABLED, CCS_{DETAIL_PII_RETENTION_BUSINESS_DAYS,MOVEMENT_*,NON_SUBMISSION_SCAN_INTERVAL_SEC,OUTBOX_OVERRIDES_ENABLED}, IDEMPOTENCY_KEY_TTL_HRS, OBJECT_STORAGE_{CCS,STA}_{MAX_OBJECT_BYTES,SSE_ALGORITHM}, SWAGGER_{HOST,SCHEMES}, AWS_REGION, ENVIRONMENT_NAME, MES_GATEWAY_{BASE_URL,INSTITUTION_CNPJ_BASE,CLIENT_ID} (br-mes gateway, single-client only; blank = not configured). MES_WEBHOOK_RATE_LIMIT_PER_MINUTE (default 3000) always renders. |
| `brCcs.secrets` | string | `templates/secrets.yaml` | Secrets for storing sensitive data. Provide real values via an existing Secret (useExistingSecret) or a secrets manager — NEVER commit real values. CCS_CRYPTO_MASTER_KEY is required in both tenancy modes unless MASTER_KEY_PROVIDER=aws-kms. Optional M2M client credentials include REPORTER_/STA_/CRM_CLIENT_{ID,SECRET} and IDP_M2M_CLIENT_{ID,SECRET}. Single-client br-mes gateway secrets: MES_GATEWAY_CLIENT_SECRET, MES_WEBHOOK_SECRET, MES_WEBHOOK_SECRET_PREVIOUS (multi-client reads the Tenant Manager External Connection `br-mes` instead). |
| `brCcs.useExistingSecret` | bool | `false` | Existing secrets name |
| `brCcs.extraEnvVars` | object | `{}` | Extra environment variables (map of key: value pairs) — escape hatch for optional knobs not modeled above (e.g. RELATIONSHIP_SOURCE_*, CCS_REPORTER_POLL_*). |
| `brCcs.serviceAccount.create` | bool | `true` | Specifies whether a ServiceAccount should be created |
| `brCcs.serviceAccount.annotations` | object | `{}` | Annotations for the ServiceAccount |
| `brCcs.serviceAccount.name` | string | ``br-ccs.fullname`` | Name of the service account |
| `aws.rolesAnywhere.enabled` | bool | `false` | Enable the IAM Roles Anywhere credential-helper sidecar (AWS credentials for the multi-tenant Secrets Manager reads; on EKS use IRSA through brCcs.serviceAccount.annotations instead) |
| `aws.rolesAnywhere.trustAnchorArn` | string | `""` | IAM Roles Anywhere trust anchor ARN (required when enabled) |
| `aws.rolesAnywhere.profileArn` | string | `""` | IAM Roles Anywhere profile ARN (required when enabled) |
| `aws.rolesAnywhere.roleArn` | string | `""` | IAM role ARN to assume (required when enabled) |
| `aws.rolesAnywhere.region` | string | `"us-east-2"` | AWS region for the credential exchange |
| `aws.rolesAnywhere.sessionDuration` | int | `3600` | Session duration (seconds) for issued credentials |
| `aws.rolesAnywhere.certificateSecretName` | string | `"br-ccs-iam-tls"` | Name of the Secret holding the X.509 client cert (tls.crt/tls.key) |
| `aws.rolesAnywhere.sidecar.port` | int | `9911` | Local IMDS port the sidecar listens on |
| `monitoring.prometheusRule.enabled` | bool | `false` | Render the br-ccs alert rules as a PrometheusRule (needs the Prometheus Operator, telemetry on and a collector endpoint; see README "Prometheus alerts") |
| `monitoring.prometheusRule.labels` | object | `{}` | Extra labels on the PrometheusRule (the Operator selects rules by label) |
