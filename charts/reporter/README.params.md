# Parameters

## Parameters

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| `global.datastores` | object | `{}` | Env-wide SHARED datastore masks (set once per environment; a dedicated <release>.datastores or a native common.configmap.<KEY> overrides these). Same sub-keys as the dedicated block: mongo / redis / broker / postgres. |
| `global.observability` | object | `{}` | Env-wide observability. Consumed by lerian-common.globalValue (block "observability"). Fields: enabled, otlpEndpoint, deploymentEnvironment, allowInsecureOtel. (configmap.<KEY> overrides.) |
| `global.auth` | object | `{}` | Env-wide auth (access-manager). Consumed by lerian-common.globalValue (block "auth"). Fields: enabled, host. (configmap.PLUGIN_AUTH_* overrides.) |
| `global.streaming` | object | `{}` | Env-wide streaming (lib-streaming). Consumed by lerian-common.streaming.env when STREAMING_ENABLED=true. Fields: enabled, brokers, saslUsername, tlsEnabled, compression, requiredAcks, ... (brokers gates emission). Single-tenant: brokers also renders STREAMING_KAFKA_BROKERS, the list app >= 4.10.0 dials. Per-app identity stays in common.configmap; the ce-source defaults to `reporter`. |
| `global.serviceDiscovery` | object | `{}` | Env-wide service discovery (Consul). Placeholder block: reporter keeps SD_* as configmap passthrough because its lib-service-discovery contract (SD_ADDRESS / SD_ADVERTISE_*) differs from lerian-common.serviceDiscovery.env (SD_INTERNAL_*/EXTERNAL_*). |
| `global.multiTenant` | object | `{}` | Env-wide multi-tenant infra (reserved). Reporter emits only the MULTI_TENANT_ENABLED gate today; other MULTI_TENANT_* keys are set via common.configmap.<KEY>. |
| `global.scheduling.spread.enabled` | bool | `true` | Master switch for the topologySpreadConstraints preset (lerian-common.topologySpreadConstraints) applied to every Deployment (manager; worker when `keda.enabled=false`). Each constraint counts only the component's own pods of the same ReplicaSet (`matchLabelKeys: [pod-template-hash]`). |
| `global.scheduling.spread.hostname` | string | `"ScheduleAnyway"` | Spread across nodes (`kubernetes.io/hostname`): `ScheduleAnyway` (soft) \| `DoNotSchedule` (hard) \| `""` (off). |
| `global.scheduling.spread.zone` | string | `""` | Spread across zones (`topology.kubernetes.io/zone`): `ScheduleAnyway` \| `DoNotSchedule` \| `""` (off). Off by default: nodes without the zone label are skipped when scoring a soft spread, which would cancel the hostname spread on bare-metal/k3s. |
| `global.scheduling.spread.maxSkew` | int | `1` | Max allowed pod-count difference between topology domains (integer >= 1). |
| `global.scheduling.spread.minDomains` | int | `0` | Minimum eligible domains for `DoNotSchedule` constraints (0 = off). With fewer domains the scheduler treats the global minimum as 0, so a hard hostname spread never stacks replicas on one node. |
| `global.scheduling.spread.nodeTaintsPolicy` | string | `""` | `Honor` \| `Ignore` \| `""` (omitted = Kubernetes default `Ignore`). `Honor` counts only nodes whose taints the pod tolerates. |
| `global.externalMongoDefinitions` | object | `{}` | Bootstrap job for external MongoDB: creates users and grants privileges |
| `global.externalMongoDefinitions.enabled` | bool | `false` | Enable or disable the MongoDB bootstrap job |
| `global.externalMongoDefinitions.connection` | object | `{}` | MongoDB connection settings |
| `global.externalMongoDefinitions.connection.host` | string | `"reporter-mongodb"` | MongoDB host |
| `global.externalMongoDefinitions.connection.port` | string | `"27017"` | MongoDB port |
| `global.externalMongoDefinitions.mongoAdminLogin` | object | `{}` | Admin credentials for MongoDB (rootUser from bitnami subchart) |
| `global.externalMongoDefinitions.mongoAdminLogin.useExistingSecret.name` | string | `""` | Name of existing secret containing MONGO_ROOT_USER and MONGO_ROOT_PASSWORD keys |
| `global.externalMongoDefinitions.mongoAdminLogin.username` | string | `"reporter"` | Admin username (ignored if useExistingSecret.name is set) |
| `global.externalMongoDefinitions.mongoAdminLogin.password` | string | `""` | Admin password (ignored if useExistingSecret.name is set) |
| `global.externalMongoDefinitions.reporterCredentials` | object | `{}` | Credentials for reporter user created by the job |
| `global.externalMongoDefinitions.reporterCredentials.useExistingSecret.name` | string | `""` | Name of existing secret containing MONGO_APP_USER and MONGO_APP_PASSWORD keys |
| `global.externalMongoDefinitions.reporterCredentials.username` | string | `"reporter"` | App username (ignored if useExistingSecret.name is set) |
| `global.externalMongoDefinitions.reporterCredentials.password` | string | `""` | Password for reporter user (ignored if useExistingSecret.name is set) |
| `global.externalMongoDefinitions.reporterCredentials.roles` | list | `[{"role":"readWrite","db":"reporter-db"}]` | List of roles to grant to the user. Each item is a {role, db} pair. |
| `manager.revisionHistoryLimit` | int | `10` | Number of old ReplicaSets to retain for deployment rollback |
| `manager.annotations` | object | `{}` | Annotations for the manager deployment resource |
| `manager.podAnnotations` | object | `{}` | Annotations for the manager pods |
| `manager.health.stack` | string | `go` | Health preset stack; the preset owns probes, grace, strategy and PDB |
| `manager.image.repository` | string | `ghcr.io/lerianstudio/reporter-manager` | Repository for the console service container image |
| `manager.image.pullPolicy` | string | `IfNotPresent` | Image pull policy |
| `manager.image.tag` | string | `"4.7.0-beta.1"` | Image tag used for deployment |
| `manager.imagePullSecrets` | list | `[]` | Secrets for pulling images from a private registry |
| `manager.nameOverride` | string | `""` | Overrides the default generated name by Helm |
| `manager.fullnameOverride` | string | `""` | Overrides the full name generated by Helm |
| `manager.ingress.enabled` | bool | `false` | Enable or disable ingress |
| `manager.ingress.className` | string | `"nginx"` | Ingress class name |
| `manager.ingress.annotations` | object | `{}` | Additional ingress annotations |
| `manager.ingress.tls` | list | `[]` | TLS configuration for ingress |
| `manager.service.type` | string | `ClusterIP` | Kubernetes service type |
| `manager.service.port` | int | `4005` | Service port |
| `manager.service.annotations` | object | `{}` | Annotations for the service |
| `manager.resources.limits` | object | `{"cpu":"200m","memory":"1000Mi"}` | CPU and memory limits for pods |
| `manager.resources.requests` | object | `{"cpu":"100m","memory":"256Mi"}` | Minimum CPU and memory requests |
| `manager.spread` | object | `{}` | Per-component override of `global.scheduling.spread` (fields: enabled, hostname, zone, maxSkew, minDomains, nodeTaintsPolicy); each field set here wins over the global one. |
| `manager.topologySpreadConstraints` | list | `[]` | Raw Kubernetes topologySpreadConstraints. Non-empty replaces the spread preset entirely; an entry without `labelSelector` gets the component's selector labels. |
| `manager.nodeSelector` | object | `{}` | Node selector for scheduling pods on specific nodes |
| `manager.tolerations` | object | `{}` | Tolerations for scheduling on tainted nodes |
| `manager.affinity` | object | `{}` | Affinity rules for pod scheduling |
| `manager.pdb.enabled` | bool | `true` | Enable or disable PodDisruptionBudget |
| `manager.pdb.annotations` | object | `{}` | Annotations for PodDisruptionBudget |
| `manager.clusterRole.create` | bool | `true` | Enable or disable ClusterRole and ClusterRoleBinding creation |
| `manager.serviceAccount` | object | `{}` | ServiceAccount configuration for manager |
| `manager.serviceAccount.create` | bool | `true` | Enable or disable ServiceAccount creation |
| `manager.serviceAccount.annotations` | object | `{}` | Annotations to add to the ServiceAccount (e.g., for IRSA) |
| `manager.configmap.annotations` | object | `{}` | Annotations for the configmap |
| `manager.configmap.TRUSTED_PROXIES` | string | `""` | Comma-separated proxy IPs/CIDRs that front the manager. From app 3.x (lib-auth v3.4.0) the client IP is derived EXCLUSIVELY from this list: leaving it empty means no client IP is forwarded, so any tenant configured with an IP allowlist denies every request. Set it to the ingress / load-balancer addresses actually in front of this service. |
| `manager.autoscaling` | object | `{}` | HPA configuration (used when KEDA is disabled) |
| `worker.annotations` | object | `{}` | Annotations for worker job resources |
| `worker.replicaCount` | int | `2` | Number of replicas (used when KEDA is disabled and worker runs as a Deployment) |
| `worker.image.repository` | string | `ghcr.io/lerianstudio/reporter-worker` | Repository for the console service container image |
| `worker.image.pullPolicy` | string | `IfNotPresent` | Image pull policy |
| `worker.image.tag` | string | `"4.7.0-beta.1"` | Image tag used for deployment |
| `worker.imagePullSecrets` | list | `[]` | Secrets for pulling images from a private registry |
| `worker.validator.enabled` | bool | `false` | Run the BCB SCR 3040 validator as a native sidecar of the worker (Kubernetes 1.29+), in the Deployment and in the KEDA ScaledJob alike. The worker reaches it on 127.0.0.1:8090. It downloads the BCB validator from www.bcb.gov.br on each validation, so the pod needs egress to it. The image is private on ghcr: worker.imagePullSecrets (or a node credential) must read ghcr.io/lerianstudio, or the pod stays in Init. |
| `worker.validator.image.repository` | string | `ghcr.io/lerianstudio/reporter-validator` | Repository for the validator image |
| `worker.validator.image.tag` | string | `""` | Validator image tag. Required when enabled. |
| `worker.validator.image.pullPolicy` | string | `IfNotPresent` | Image pull policy |
| `worker.validator.resources` | object | `{"limits":{"memory":"1280Mi"},"requests":{"cpu":"100m","memory":"512Mi"}}` | Validator resources. One JVM at a time, about 440 MB at the 50k-operation cap; the JVM heap ceiling is 1 GiB. |
| `worker.nameOverride` | string | `""` | Overrides the default generated name by Helm |
| `worker.fullnameOverride` | string | `""` | Overrides the full name generated by Helm |
| `worker.resources.limits` | object | `{"cpu":"1000m","memory":"4Gi"}` | CPU and memory limits for pods. The worker holds the rows of a report in memory while it renders, so the memory limit bounds the size of the report it can generate. |
| `worker.resources.requests` | object | `{"cpu":"100m","memory":"128Mi"}` | Minimum CPU and memory requests |
| `worker.spread` | object | `{}` | Per-component override of `global.scheduling.spread` (fields: enabled, hostname, zone, maxSkew, minDomains, nodeTaintsPolicy); each field set here wins over the global one. |
| `worker.topologySpreadConstraints` | list | `[]` | Raw Kubernetes topologySpreadConstraints. Non-empty replaces the spread preset entirely; an entry without `labelSelector` gets the component's selector labels. |
| `worker.nodeSelector` | object | `{}` | Node selector for scheduling pods on specific nodes |
| `worker.tolerations` | object | `{}` | Tolerations for scheduling on tainted nodes |
| `worker.affinity` | object | `{}` | Affinity rules for pod scheduling |
| `worker.serviceAccount` | object | `{}` | ServiceAccount configuration for worker |
| `worker.serviceAccount.create` | bool | `true` | Enable or disable ServiceAccount creation |
| `worker.serviceAccount.annotations` | object | `{}` | Annotations to add to the ServiceAccount (e.g., for IRSA) |
| `worker.configmap.annotations` | object | `{}` | Annotations for the configmap |
| `worker.podAnnotations` | object | `{}` | Pod annotations for the worker deployment (used when KEDA is disabled) |
| `worker.health.stack` | string | `go-worker` | Health preset stack for the worker Deployment (used when KEDA is disabled) |
| `worker.autoscaling` | object | `{}` | HPA configuration (used when KEDA is disabled) |
| `worker.keda` | object | `{}` | KEDA configuration for worker auto-scaling (default mode) |
| `worker.keda.scaledJob.activeDeadlineSeconds` | int | `300` | Maximum time in seconds for a job to run before it is terminated |
| `common.configmap` | object | `{}` | Shared (common) application config for BOTH the manager and worker surfaces. Defaults for every shared key live in the templates (reporter.commonConfigmapData): dependency CONNECTIONS resolve through lerian-common typed masks/helpers, everything else is an escape-hatch passthrough. Set common.configmap.<KEY> here to override any shared key; add any other key and it flows through as-is. |
| `datastores` | object | `{}` | Dedicated datastore masks for THIS release (override global.datastores). Both the manager and worker surfaces share these connections. Sub-keys (each host/port/user/ssl): mongo:    { host, port, user }         # MongoDB (report store + tenant cache) redis:    { host }                     # Valkey/Redis (host carries host:port) broker:   { host, port }               # RabbitMQ (the generate-report queue) postgres: { host, port, user, ssl }    # external midaz datasource (direct-query mode) The native common.configmap.<KEY> still wins over these; these win over global.datastores. |
| `secrets.MONGO_PASSWORD` | string | `""` | Credentials for the reporter workloads.  useExistingSecret path (recommended for production): set `manager.useExistingSecret: true` + `manager.existingSecretName: <name>` (and the same for `worker`) and provide a Kubernetes Secret whose KEYS match the env-var names below. The workloads mount it via `envFrom.secretRef`, so every credential is referenceable from your own secret manager without ever templating a value here. Required keys in that existing Secret: - RABBITMQ_DEFAULT_USER / RABBITMQ_DEFAULT_PASS  (broker credentials) - RABBITMQ_ERLANG_COOKIE                          (bundled broker only; stable value) - DATASOURCE_ONBOARDING_PASSWORD                  (only when a direct datasource is configured) - OBJECT_STORAGE_ACCESS_KEY_ID / OBJECT_STORAGE_SECRET_KEY (external S3 only) - MONGO_PASSWORD                                  (external MongoDB only; bundled is single-sourced) - APP_ENC_KEY                                     (fetcher integration; base64 32-byte key) - DATASOURCE_CRED_ENC_KEY                         (app >= 3.0.0 only; hex AES key) - LICENSE_KEY                                     (app >= 4.6.0: manager AND worker refuse to boot without it; not needed with licenseFile)  Chart-managed path (default): leave `useExistingSecret: false` and set the values below; the chart renders them into the `<manager.name>` Secret.  MONGO_PASSWORD is single-sourced from the chart's bundled-MongoDB Secret (<release>-mongodb, key mongodb-root-password) and read via secretKeyRef — leave empty with the bundled subchart; only set for an external MongoDB without mongodb.auth.existingSecret. See docs/helm-chart-standard.md "Single-Source Infra Secrets". |
| `secrets.SD_TOKEN` | string | `""` | Service discovery (lib-service-discovery) Consul ACL token. Operator-provided; only needed when common.configmap.SD_ENABLED=true and the Consul server enforces ACLs. Left empty (and rendered empty) otherwise. |
| `secrets.DATASOURCE_CRED_ENC_KEY` | string | `""` | At-rest encryption key for registered data-source credentials. REQUIRED by the reporter app from 3.0.0 on: BOTH the manager and the worker refuse to boot without it, and a request that needs it while unconfigured fails with RPT-0074. It is empty by default, and the render fails while it is empty because the default image tag is >= 3.0.0. Hex-encoded AES key of 16, 24 or 32 bytes (32/48/64 hex chars): openssl rand -hex 32 MUST be byte-identical for the manager and the worker — they encrypt and decrypt the same records. NO ROTATION in this release: changing the value makes every already-registered data source undecryptable (they must be re-registered). |
| `seaweedfs.global` | object | `{}` | Subchart-wide settings. createClusterRole is disabled by default: the bundled seaweedfs chart otherwise creates a FIXED-NAME cluster-scoped ClusterRole ("<serviceAccountName>-rw-cr") and ClusterRoleBinding that collide when more than one release is installed on the same cluster (different namespaces). The role only backs an optional pod-deletion hack after volume migration, so it is off by default. To re-enable, set createClusterRole=true AND a release-unique serviceAccountName. |
| `keda.triggerAuthentication.secretName` | string | `""` | Secret name containing RabbitMQ credentials (defaults to reporter-manager secret) |
| `keda.triggerAuthentication.usernameKey` | string | `"RABBITMQ_DEFAULT_USER"` | Key in secret for RabbitMQ username |
| `keda.triggerAuthentication.passwordKey` | string | `"RABBITMQ_DEFAULT_PASS"` | Key in secret for RabbitMQ password |
| `externalRabbitmqDefinitions.enabled` | bool | `false` | Enable or disable the RabbitMQ topology bootstrap job. The Job applies exchanges, queues and bindings inside the default vhost `/`; it does not create the application broker user or its permissions |
| `externalRabbitmqDefinitions.connection` | object | `{}` | RabbitMQ connection settings |
| `externalRabbitmqDefinitions.connection.protocol` | string | `"http"` | RabbitMQ protocol (http or https) |
| `externalRabbitmqDefinitions.connection.host` | string | `"reporter-rabbitmq"` | RabbitMQ host (management API endpoint) |
| `externalRabbitmqDefinitions.connection.port` | string | `"15672"` | RabbitMQ HTTP management port |
| `externalRabbitmqDefinitions.connection.portAmqp` | string | `"5672"` | RabbitMQ AMQP port (for connectivity check) |
| `externalRabbitmqDefinitions.connection.skipTlsVerify` | bool | `false` | Skip TLS certificate verification on the management API calls. Leave `false` (verify) whenever `protocol` is `https` — the Job sends the broker admin credential on those calls. Set `true` only for a broker with a self-signed certificate |
| `externalRabbitmqDefinitions.rabbitmqAdminLogin` | object | `{}` | Admin credentials for RabbitMQ management API |
| `externalRabbitmqDefinitions.rabbitmqAdminLogin.useExistingSecret.name` | string | `""` | Name of existing secret containing RABBITMQ_ADMIN_USER and RABBITMQ_ADMIN_PASS keys |
| `externalRabbitmqDefinitions.rabbitmqAdminLogin.username` | string | `""` | Admin username. Set username and password together to override; empty uses the application's broker credential |
| `externalRabbitmqDefinitions.rabbitmqAdminLogin.password` | string | `""` | Admin password. Set it with username; mutually exclusive with useExistingSecret.name |
| `aws` | object | `{}` | AWS Authentication - IAM Roles Anywhere for non-AWS clusters |
