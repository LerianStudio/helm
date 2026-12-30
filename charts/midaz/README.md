# Midaz Helm Chart

## Chart Contract

- Chart type: `multi-component`
- Required secrets: `ledger.secrets.RABBITMQ_DEFAULT_PASS` and `ledger.secrets.RABBITMQ_CONSUMER_PASS` (operator-provided), `ledger.secrets.LICENSE_KEY` (the ledger refuses to boot without it; `tracer.secrets.LICENSE_KEY` too when the tracer is enabled), or `ledger.licenseFile.existingSecret` / `tracer.licenseFile.existingSecret` (a Secret holding a signed licence file under the key `license`, mounted as a read-only directory at `/etc/lerian/license`; file mode needs an image on lib-license-go v5). For a `ledger.image.tag` from `4.5.0-beta.59` on, the chart refuses to render when it finds no ledger license: set `ledger.secrets.LICENSE_KEY`, `ledger.licenseFile.existingSecret`, or `ledger.useExistingSecret=true` with `LICENSE_KEY` already in that Secret. Also required: `rabbitmq.authentication.erlangCookie.value` while the bundled RabbitMQ is enabled (a stable value, e.g. `openssl rand -hex 32`; the chart refuses to render without it, since the broker cannot boot on an empty cookie), plus `crm.secrets.LCRYPTO_HASH_SECRET_KEY` and `crm.secrets.LCRYPTO_ENCRYPT_SECRET_KEY` (app crypto material). The standalone CRM defaults to `crm.configmap.KMS_VENDOR: "none"` (legacy mode on those keys, like the ledger); for envelope encryption set `KMS_VENDOR: "hashicorp-vault"` and your own `KMS_VAULT_ADDR` (the chart bundles no Vault and no longer defaults it to `http://midaz-hc-vault:8200`). With a 4.x `ledger.image.tag` and `KMS_VENDOR=none`, `ledger.secrets.LCRYPTO_HASH_SECRET_KEY` and `ledger.secrets.LCRYPTO_ENCRYPT_SECRET_KEY` are required too: the unified binary serves CRM in-process and initializes its cipher from them at boot. `LCRYPTO_ENCRYPT_SECRET_KEY` must be hex encoding an AES key of 16, 24, or 32 bytes (32, 48, or 64 hex characters); the chart rejects anything else at render time. With a 4.x ledger the chart refuses to render `ENV_NAME=production` (the default) unless `PLUGIN_AUTH_ENABLED=true`: enable auth (`global.auth.enabled` or `ledger.configmap.PLUGIN_AUTH_ENABLED`) or set a non-production `global.env.name`. The database, replica, and cache passwords (`DB_ONBOARDING_PASSWORD`, `DB_ONBOARDING_REPLICA_PASSWORD`, `MONGO_ONBOARDING_PASSWORD`, `DB_TRANSACTION_PASSWORD`, `DB_TRANSACTION_REPLICA_PASSWORD`, `MONGO_TRANSACTION_PASSWORD`, `REDIS_PASSWORD`, `crm.secrets.MONGO_PASSWORD`) are single-sourced from the bundled datastores' Secrets (see Dependency notes) and are only required when the matching backend is external. With authentication on, the chart also refuses to render an empty or blank Access Manager address, even with service discovery enabled. Before upgrading, remove an empty `<component>.extraEnvVars.<KEY>` override first, or `<component>.configmap.<KEY>` if no extra override exists; `<KEY>` is `PLUGIN_AUTH_HOST` for `ledger` and `PLUGIN_AUTH_ADDRESS` for `crm` / `tracer`. Without a native override, set `global.auth.host` to the Access Manager address. Discovery can supply the address when resolution succeeds, but if it is disabled or fails at startup, older images may leave requests without token checks; newer images may refuse to start.
- Dependency notes: PostgreSQL and MongoDB passwords are single-sourced from Secrets this chart keeps across uninstall (`<release>-postgresql` key `password`/`replication-password`, `<release>-mongodb` key `mongodb-root-password`), Valkey's from the bundled Bitnami subchart Secret (`<release>-valkey` key `valkey-password`); all are injected into the ledger/crm workloads via `secretKeyRef`. RabbitMQ is also bundled. The bundled RabbitMQ gives its only users, `transaction` and `consumer`, the ledger's `RABBITMQ_DEFAULT_PASS` and `RABBITMQ_CONSUMER_PASS` (from `ledger.secrets`, or from `ledger.existingSecretName`, which the chart reads at render: that path needs `helm install`/`helm upgrade` against the cluster, and `helm template` or Argo CD refuse it). When a backend is external (`<subchart>.enabled=false`/`.external=true`), supply its password through the component `secrets` block or point the subchart at an `auth.existingSecret`.
- Production overrides: Provide RabbitMQ and CRM crypto credentials through the component `secrets` (or `useExistingSecret`); let the chart own the database/cache passwords (or set `<subchart>.auth.existingSecret`/`<subchart>.auth.password`). Override image tags, ingress, resources, namespace, and persistence as needed.
- Source/license: Source is in `github.com/LerianStudio/helm`; license is Elastic License 2.0.

> **Release name:** The single-source Secret names are resolved collapse-aware from the bundled subcharts (`common.names.dependency.fullname`), so they follow any release name automatically — no `midaz` assumption. The bundled service **hosts** in `configmap` (e.g. `midaz-postgresql-primary`, `midaz-mongodb-headless`, `midaz-valkey-primary`, `midaz-rabbitmq`), however, are static literals that assume the release is named **`midaz`** (`helm install midaz ...`). If you install under a different release name, override the `*_HOST` entries under `ledger.configmap`/`crm.configmap` (or the equivalent `global.datastores.*` host masks) accordingly. Two more names do not follow the release name: the component Services are always `midaz-ledger`, `midaz-crm` and `midaz-tracer` (the `midaz` prefix comes from `nameOverride`, default `midaz`), so a `TRACER_BASE_URL` points at `midaz-tracer:<port>` whatever the release is called; and the tracer's own `DB_HOST` does follow the release name (see the Tracer section). Mixed naming is therefore expected under a custom release name.

> **Uninstall keeps the data.** `helm uninstall` leaves the bundled MongoDB volume (`datadir-<release>-mongodb-0`), the PostgreSQL volumes (`data-<release>-postgresql-*`) and both password Secrets (`<release>-postgresql`, `<release>-mongodb`), so a reinstall under the same release name opens the same data with the same passwords. Deleting the data is a separate, manual step: delete those PVCs and Secrets. Deleting only the Secrets resets nothing: a reinstall generates new passwords that the kept data never learned.

Source code can be found here:
* https://github.com/LerianStudio/helm/tree/main/charts/midaz

This helm chart installs [Midaz](https://docs.lerian.studio/en/products/midaz/about-midaz), a high-performance ledger.

---

## Managed Cloud (`global.cloud`)

Point ledger/crm/tracer at a managed-cloud environment (AWS/GCP/Azure) instead
of the bundled in-cluster PostgreSQL/MongoDB/Valkey/RabbitMQ, with one knob:

```yaml
global:
  cloud: "aws"   # aws | gcp | azure — leave unset for the bundled dev topology
  datastores:
    postgresOnboarding:  { host: "my-rds.example.com", user: "midaz" }
    postgresTransaction: { host: "my-rds.example.com", user: "midaz" }
    mongoOnboarding:     { host: "my-docdb.example.com", user: "midaz" }
    mongoTransaction:    { host: "my-docdb.example.com", user: "midaz" }
    mongoCrm:            { host: "my-docdb.example.com", user: "midaz" }
    redis:               { host: "my-elasticache.example.com", port: "6379" }
    broker:              { host: "my-amazonmq.example.com" }
  env:
    name: "production"
  observability:
    enabled: true
  auth:
    host: "http://plugin-access-manager-auth:4000"
```

`global.cloud` sets the connection TOPOLOGY (TLS, AMQP scheme/ports, sslmode,
DocumentDB connection params) for the masks above. Per-module identity
(host/port/user — `postgresOnboarding`/`postgresTransaction`/`mongoOnboarding`/
`mongoTransaction`/`mongoCrm`/`mongoFees`) always comes from `global.datastores`
or a dedicated `ledger.datastores`/`crm.datastores`/`tracer.datastores` override
— a cloud preset can't know your RDS host. TOPOLOGY-only fields that a cloud
preset actually sets (`postgres.ssl`, `mongo.params`, `redis.tls`,
`broker.scheme`/`amqpPort`/`port`) are shared across every module through the
generic `postgres`/`mongo`/`redis`/`broker` keys, since onboarding/transaction/
crm/fees share one physical Postgres/Mongo engine in the overwhelming majority
of real deployments even though their host/port/user can differ per module.

Precedence (highest to lowest): native `<component>.configmap.<KEY>` >
dedicated `<component>.datastores` (this component's own instance) > shared
`global.datastores` (env-wide) > `global.cloud` topology preset (for the
TOPOLOGY-only fields above) > chart default.

`REDIS_HOST` combines `global.datastores.redis.host` and `.port` (or the
matching dedicated-tier fields) into the single `host:port` string the ledger
service expects (e.g. `host: "my-elasticache.example.com"` + `port: "6380"` →
`REDIS_HOST=my-elasticache.example.com:6380`); a native
`ledger.configmap.REDIS_HOST` override is expected to already carry its own
`host:port` and is used verbatim.

`ENV_NAME` is resolved once per component via `global.env.name` and reused as
the default for that component's `OTEL_RESOURCE_DEPLOYMENT_ENVIRONMENT`, so
the two can't drift out of sync; a native `<component>.configmap.ENV_NAME` (or
`.OTEL_RESOURCE_DEPLOYMENT_ENVIRONMENT`) still overrides independently.

The ledger's dedicated migration Job (`templates/ledger/migrations-job.yaml`)
resolves its own `DB_ONBOARDING_*`/`DB_TRANSACTION_*` connection through the
SAME masks as the ledger ConfigMap, so an operator who repoints the database
via `global.datastores`/`ledger.datastores` migrates the exact host/db the app
then connects to.

`ledger.migrations.activeDeadlineSeconds` and `tracer.migrations.activeDeadlineSeconds` (default `600`) are the hard timeout for each migration Job: every pending migration of its databases together, and the wait for PostgreSQL. An index build on a large table (`operation` in the ledger, `transaction_validations` in the tracer) can outlast it, and plain Helm stops waiting at `--timeout` (5 minutes by default). A build cut short leaves an invalid index and a dirty version. On a large database, pre-build the pending concurrent indexes before the upgrade (Midaz migrations guide, "Upgrading a large database"), or raise the value together with `--timeout`.

Copy `values-template.yaml` as your starting point — it documents every
`global.*` mask with a working example. `values.yaml` is the full power-user
reference; `values.schema.json` validates it.

## Install Midaz Helm Chart:

**Prerequisites:**

- Kubernetes 1.27 or later. The default pod-spreading preset uses `matchLabelKeys` (see Pod Spreading).
- Helm 3.8 or later. The chart is published as an OCI artifact, which Helm supports from 3.8.

To install Midaz using Helm, run:

```console
$ helm install midaz oci://registry-1.docker.io/lerianstudio/midaz-helm --version <version> -n midaz --create-namespace
```

Replace `<version>` with the desired chart version. This creates a namespace called `midaz` if it doesn't already exist and deploys the Midaz Helm chart.

The default ledger and tracer image is the stable `4.4.0`. A `ledger.image.tag` or `tracer.image.tag` of `4.5.0-beta.94` or later, the first image that serves the health port, turns on the health preset (`HEALTH_PORT` 8099, preset probes, PDB and rollout strategy). The ledger partition runner is on for any `ledger.image.tag` from `4.5.0-beta.1`, and the tracer's for any `tracer.image.tag` from `4.6.0-beta.30`. Below `4.5.0-beta.94` the chart renders the 4.4 layout: probes on the main port, `RABBITMQ_HEALTH_CHECK_URL` on the ledger, `READYZ_DRAIN_GRACE_SECONDS` on the tracer, and it honors `readinessProbe`, `livenessProbe`, `terminationGracePeriodSeconds`, `deploymentUpdate` and `pdb.maxUnavailable`/`minAvailable` values.

Upgrading a release that runs a `4.5.0` pre-release (chart `10.3.0` to `10.3.2` on default values): set `ledger.image.tag` and `tracer.image.tag` to the running tag before `helm upgrade`. Without the pin the default `4.4.0` migration Job finds a schema newer than its migrations and fails (`no migration found for version N`), so the upgrade stops before any pod changes. `ledger.migrations.enabled: false` or `tracer.migrations.enabled: false` removes the stop of that component only, and with Argo CD an empty `deploymentSyncWave` lets a Deployment apply even when its migrations Job fails; keep the pin in those installs.

After installation, you can verify that the release was successful by listing the Helm releases in the midaz namespace:

```console
$ helm list -n midaz
```

---
## Configuring Ingress for Different Controllers

The Midaz Helm Chart supports different Ingress Controllers for exposing services. Ingress is configured per component, under `ledger.ingress`, `crm.ingress` and `tracer.ingress`; the chart has no top-level `ingress:` key, and one placed there is silently ignored (no Ingress is rendered). The examples below use `ledger.ingress`; the same fields apply to the other two components. Below are configurations for commonly used controllers.

**Note:** Before configuring Ingress, ensure that you have an Ingress Controller installed in your cluster. The Ingress Controller manages external access to services. Examples include NGINX, AWS ALB, and Traefik.

### NGINX Ingress Controller
To use the **NGINX Ingress Controller**, configure the `values.yaml` as follows:

```yaml
ledger:
  ingress:
    enabled: true
    className: "nginx"
    # The `annotations` field adds custom metadata to the Nginx resource.
    # Annotations are key-value pairs that augment the behavior of the Nginx resource.
    # See https://github.com/kubernetes/ingress-nginx/blob/main/docs/user-guide/nginx-configuration/annotations.md
    annotations: {}
    hosts:
      - host: midaz.example.com
        paths:
          - path: /
            pathType: Prefix
    tls:
      - secretName: midaz-tls  # Ensure this secret exists or is managed by cert-manager
        hosts:
          - midaz.example.com
```

---

### AWS ALB (Application Load Balancer)
For **AWS ALB Ingress Controller**, use the following configuration:

```yaml
ledger:
  ingress:
    enabled: true
    className: "alb"
    annotations:
      alb.ingress.kubernetes.io/scheme: internal  # Use "internet-facing" for public ALB
      alb.ingress.kubernetes.io/target-type: ip   # Use "instance" if targeting EC2 instances
      alb.ingress.kubernetes.io/group.name: "midaz"  # Group ALB resources under this name
      alb.ingress.kubernetes.io/healthcheck-path: "/health"  # Health check path (constant /health on the main port; /readyz is served on the internal health port 8099)
      alb.ingress.kubernetes.io/listen-ports: '[{"HTTP": 80}, {"HTTPS": 443}]'  # Listen on HTTP and HTTPS
    hosts:
      - host: midaz.example.com
        paths:
          - path: /
            pathType: Prefix
    tls: []  # TLS is managed by the ALB using ACM certificates
```

---

### Traefik Ingress Controller
For **Traefik**, configure the `values.yaml` as follows:

```yaml
ledger:
  ingress:
    enabled: true
    className: "traefik"
    annotations:
      traefik.ingress.kubernetes.io/router.entrypoints: "web, websecure"  # Entrypoints defined in Traefik
      traefik.ingress.kubernetes.io/router.tls: "true"  # Enable TLS for this route
    hosts:
      - host: midaz.example.com
        paths:
          - path: /
            pathType: Prefix
    tls:
      - secretName: midaz-tls  # Ensure this secret exists and contains the TLS certificate
        hosts:
          - midaz.example.com
```


## Pod Spreading (`global.scheduling.spread`)

Every Deployment of this chart (ledger, crm and tracer) renders
`topologySpreadConstraints` from the `lerian-common` spread preset. The default is
**soft** (`ScheduleAnyway`) across nodes, so replicas of the same
component are spread across nodes (e.g. spot nodes)
whenever possible, but a pod is never left `Pending` because of it.

Zone spreading is **off** by default (`zone: ""`). When scoring a soft spread, the
scheduler skips every node that lacks the `topology.kubernetes.io/zone` label, so on
clusters without zone labels (bare-metal, k3s) a zone constraint silently cancels the
node spread. Turn it on (`zone: ScheduleAnyway`) where every node carries zone labels
(EKS, GKE, AKS).

```yaml
global:
  scheduling:
    spread:
      enabled: true            # master switch
      hostname: ScheduleAnyway # kubernetes.io/hostname: ScheduleAnyway | DoNotSchedule | "" (off)
      zone: ""                 # topology.kubernetes.io/zone: same values (off by default)
      maxSkew: 1               # integer >= 1
      minDomains: 0            # DoNotSchedule constraints only; 0 = off
      nodeTaintsPolicy: ""     # Honor | Ignore | "" (Kubernetes default Ignore)
ledger:
  spread: { hostname: DoNotSchedule }  # field-level override of the global preset
  topologySpreadConstraints: []        # raw list; non-empty replaces the preset entirely
```

On EKS + Karpenter use a hard node spread:

```yaml
global:
  scheduling:
    spread:
      hostname: DoNotSchedule
      zone: ScheduleAnyway
      maxSkew: 1
      minDomains: 2
      nodeTaintsPolicy: Honor
```

`minDomains: 2` is required with `DoNotSchedule`. Skew is measured only against nodes
that already exist, so on a single eligible node all replicas would otherwise share
it. With fewer than 2 nodes the extra replica stays `Pending` until Karpenter launches
another node. `nodeTaintsPolicy: Honor` stops tainted nodes (for example a node being
drained) from counting as domains.

Precedence: `<component>.topologySpreadConstraints` (non-empty, wins entirely) >
`<component>.spread.<field>` > `global.scheduling.spread.<field>` > off. Each
preset constraint selects only the component's own pods
(`labelSelector` = the Deployment's `spec.selector.matchLabels`) of the same
ReplicaSet (`matchLabelKeys: [pod-template-hash]`), so a rolling update is never
blocked by the old ReplicaSet's pods, even with `DoNotSchedule`. Requires
Kubernetes >= 1.27 (`matchLabelKeys`). Use `DoNotSchedule` only when the cluster
can always provide enough distinct nodes/zones for the replica count (a hard
constraint leaves extra pods `Pending` otherwise). Jobs (migrations, bootstrap) keep their `nodeSelector` / `affinity` / `tolerations` and are not spread.

**Upgrade note:** the preset is on by default, so upgrading to the chart version
that introduces it adds `topologySpreadConstraints` to the pod template of every
Deployment and triggers **one rolling restart** of each. No values change is
required. To keep the previous pod template exactly, set
`global.scheduling.spread.enabled: false`.

## Midaz Components

Midaz deploys the following core services:

### Ledger

| Parameter | Description | Default Value |
|---|---|---|
| `ledger.enabled` | Enable or disable the ledger service. | `true` |
| `ledger.name` | Service name. | `"ledger"` |
| `ledger.health.stack`, `tracer.health.stack` | Runtime stack for the health preset. Probes, `HEALTH_PORT` 8099 (`/health`, `/readyz`, internal `health` Service port only), drain, grace, rollout strategy and PDB are owned by the chart from image tag `4.5.0-beta.94`; at those tags the render refuses probe, grace, `SHUTDOWN_*` and `HEALTH_PORT` overrides. | `go` |
| `ledger.health.shutdownSeconds` | `SHUTDOWN_TIMEOUT` in seconds, the one shutdown budget after the 15s drain; pod grace is drain + this + 10s. | unset (preset: `30`) |
| `ledger.replicaCount` | Number of replicas for the ledger service. | `2` |
| `ledger.image.repository` | Repository for the ledger service container image. | `"lerianstudio/midaz-ledger"` |
| `ledger.image.pullPolicy` | Image pull policy. | `"IfNotPresent"` |
| `ledger.image.tag` | Image tag used for deployment. From `4.5.0-beta.94` the health preset applies. | `"4.4.0"` |
| `ledger.imagePullSecrets` | Secrets for pulling images from a private registry. | `[]` |
| `ledger.nameOverride` | Overrides the default generated name by Helm. | `""` |
| `ledger.fullnameOverride` | Overrides the full name generated by Helm. | `""` |
| `ledger.podAnnotations` | Pod annotations for additional metadata. | `{}` |
| `ledger.podSecurityContext` | Security context applied at the pod level. | `{}` |
| `ledger.securityContext.*` | Security context for every ledger container: the application, its `wait-for-dependencies` init container and the migration Job. | See `values.yaml` |
| `ledger.pdb.enabled` | Specifies whether PodDisruptionBudget is enabled. | `true` |
| `ledger.pdb.annotations` | Annotations for the PodDisruptionBudget. | `{}` |
| `ledger.service.type` | Kubernetes service type. | `"ClusterIP"` |
| `ledger.service.port` | Port for the HTTP API. | `3002` |
| `ledger.service.annotations` | Annotations for the service. | `{}` |
| `ledger.ingress.enabled` | Specifies whether Ingress is enabled. | `false` |
| `ledger.ingress.className` | Ingress class name. | `""` |
| `ledger.ingress.annotations` | Additional ingress annotations. | `{}` |
| `ledger.ingress.hosts` | Configured hosts for Ingress and associated paths. | `[]` |
| `ledger.ingress.tls` | TLS configurations for Ingress. | `[]` |
| `ledger.resources.*` | CPU/Memory resource requests/limits. | See `values.yaml` |
| `ledger.autoscaling.enabled` | Specifies whether autoscaling is enabled. | `true` |
| `ledger.autoscaling.minReplicas` | Minimum number of replicas for autoscaling. | `2` |
| `ledger.autoscaling.maxReplicas` | Maximum number of replicas for autoscaling. | `9` |
| `ledger.autoscaling.targetCPUUtilizationPercentage` | Target CPU utilization percentage for autoscaling. | `80` |
| `ledger.autoscaling.targetMemoryUtilizationPercentage` | Target memory utilization percentage for autoscaling. | `80` |
| `ledger.spread` | Per-component override of `global.scheduling.spread` (fields: enabled, hostname, zone, maxSkew). | `{}` |
| `ledger.topologySpreadConstraints` | Raw topologySpreadConstraints; non-empty replaces the spread preset. | `[]` |
| `ledger.nodeSelector` | Node selectors for pod scheduling. | `{}` |
| `ledger.tolerations` | Tolerations for pod scheduling. | `[]` |
| `ledger.affinity` | Affinity rules for pod scheduling. | `{}` |
| `ledger.configmap.*` | Environment variables for the service. | See `values.yaml` |
| `ledger.secrets.*` | Secrets for the service. | See `values.yaml` |
| `ledger.useExistingSecret` | Use an existing secret instead of creating a new one. | `false` |
| `ledger.existingSecretName` | The name of the existing secret to use. | `""` |
| `ledger.extraEnvVars` | Extra environment variables, as a map of `NAME: value`. | `{}` |
| `ledger.serviceAccount.create` | Specifies whether the service account should be created. | `true` |
| `ledger.serviceAccount.annotations` | Annotations for the service account. | `{}` |
| `ledger.serviceAccount.name` | Service account name. If not defined, it will be generated automatically. | `""` |
| `ledger.aws.rolesAnywhere.enabled` | Enable the AWS IAM Roles Anywhere sidecar on the ledger, for clusters without IRSA. The multi-tenant ledger reads its per-tenant Tracer M2M credential from Secrets Manager. On EKS keep it `false` and set `ledger.serviceAccount.annotations["eks.amazonaws.com/role-arn"]`; never enable both. When enabled, `trustAnchorArn`, `profileArn` and `roleArn` are required, the client certificate Secret (`certificateSecretName`, default `<midaz-ledger.fullname>-iam-tls`) must be provisioned outside the chart, and `ledger.podSecurityContext` is replaced with `fsGroup: 65532`. Set `AWS_REGION` in `ledger.extraEnvVars`. | `false` |
| `ledger.partition.enabled` | Run the partition runner (CronJob and reconcile hook Job). Unset means auto: on for ledger tags `>= 4.5.0-beta.1` (every ledger image from that tag on ships the runner), off below that and for non-SemVer tags; `true`/`false` pins it. | unset |
| `ledger.partition.schedule` | Cron schedule of the `partition ensure --reconcile-indexes` CronJob. Keep it outside the database's backup and maintenance windows. | `"0 6 * * *"` |
| `ledger.partition.timeZone` | IANA time zone for `schedule`; empty uses the kube-controller-manager's zone, UTC on most managed clusters. | `""` |
| `ledger.partition.activeDeadlineSeconds` | Hard timeout for one `ensure` run, in seconds. | `1800` |
| `ledger.partition.reconcile.enabled` | Run `partition reconcile-indexes --tolerate-unavailable` as a hook Job after the migration Job, alongside the app rollout. | `true` |
| `ledger.partition.reconcile.syncWave` | Argo CD sync wave of the reconcile Job (plain Helm orders it with hook weight `10`). | `"1"` |
| `ledger.partition.reconcile.activeDeadlineSeconds` | Hard timeout for the reconcile Job, in seconds. | `1800` |
| `ledger.partition.reconcile.ttlSecondsAfterFinished` | How long a failed reconcile Job is kept for inspection; a successful hook Job is deleted at once. | `259200` |
| `ledger.partition.maxBuildBytes` | Largest relation, in bytes (the table, or one partition), whose index build the `ensure` CronJob starts (`PARTITION_INDEX_BUILD_MAX_BYTES`, images 4.7.0 and later); a larger one is deferred and the run exits 1 until the index exists. `0` sets no limit. | `12884901888` |
| `ledger.partition.buildWindowSeconds` | Seconds from the start of the `ensure` run during which it starts index builds (`PARTITION_INDEX_BUILD_WINDOW_SECONDS`). `0` sets no window. | `600` |
| `ledger.partition.reconcile.maxBuildBytes` | Same bound for the reconcile hook, which still exits 0 on a deferred build. Raise it with `reconcile.activeDeadlineSeconds` to keep building a larger table in the hook. | `2147483648` |
| `ledger.partition.reconcile.buildWindowSeconds` | Same window for the reconcile hook. | `60` |
| `ledger.partition.build.enabled` | Render the suspended `<fullname>-partition-build` CronJob, which runs `reconcile-indexes` with no bounds; start it with `kubectl create job --from=cronjob/<name>` (see [docs/UPGRADE-11.5.md](docs/UPGRADE-11.5.md)). | `false` |
| `ledger.partition.build.activeDeadlineSeconds` | Hard timeout for the on-demand build, in seconds; empty sets none. | empty |
| `ledger.partition.build.ttlSecondsAfterFinished` | How long a finished on-demand build Job is kept. | `259200` |
| `ledger.partition.convert.enabled` | Ledger only. Render five suspended CronJobs, `<fullname>-partition-convert-<step>` for `check`, `prepare`, `swap`, `status` and `abort`, that convert a populated unpartitioned database; ledger tags from `4.7.0-beta.77` except `4.7.0-rc.1`. Turn it on only while a conversion is open (see [Converting a Populated Database](#converting-a-populated-database)). | `false` |
| `ledger.partition.convert.tenant` | Tenant whose database every step runs on (`--tenant`); required in multi-tenant mode, refused in single-tenant mode. | `""` |
| `ledger.partition.convert.cut` | Cut of the range, a quoted UTC midnight in RFC 3339 (`--cut`), passed to `prepare` only; empty takes the runner's default. | `""` |
| `ledger.partition.convert.freeBytes` | Free disk of the database volume, in bytes (`--free-bytes`), passed to `prepare` only; empty leaves the flag out. | empty |
| `ledger.partition.convert.allowUnidentifiedSessions` | Pass `--allow-unidentified-sessions` to `prepare` and `swap`. | `false` |
| `ledger.partition.convert.allowEnsureNotSeen` | Pass `--allow-ensure-not-seen` to `prepare`. | `false` |
| `ledger.partition.convert.allowOldPending` | Pass `--allow-old-pending` to `swap`. | `false` |
| `ledger.partition.convert.swapLockWait` | Lock wait of one swap attempt, a Go duration (`--swap-lock-wait`), passed to `swap` only; empty takes the runner's default. | `""` |
| `ledger.partition.convert.swapExecution` | Execution limit of one swap attempt, a Go duration (`--swap-execution`), passed to `swap` only; empty takes the runner's default. | `""` |
| `ledger.partition.convert.activeDeadlineSeconds` | Hard timeout for one step, in seconds; empty sets none (a deadline that cuts a key build loses it). | empty |
| `ledger.partition.convert.ttlSecondsAfterFinished` | How long a finished convert Job and its log are kept. | `2592000` |
| `ledger.partition.convertIntention.enabled` | Ledger only. Render four suspended CronJobs, `<fullname>-partition-convert-intention-<step>` for `check`, `run`, `status` and `abort`, that move a populated `transaction_intention` to the partitioned layout; ledger tags from the 4.8.0 line (`4.8.0-beta.1` on); `4.7.0` and its release candidates have no convert-intention command. Turn it on only while a conversion is open (see [Converting a Populated transaction_intention](#converting-a-populated-transaction_intention)). | `false` |
| `ledger.partition.convertIntention.tenant` | Tenant whose database every step runs on (`--tenant`); required in multi-tenant mode, refused in single-tenant mode. | `""` |
| `ledger.partition.convertIntention.freeBytes` | Free disk of the database volume, in bytes (`--free-bytes`), passed to `check` and `run` only; empty leaves the flag out. | empty |
| `ledger.partition.convertIntention.activeDeadlineSeconds` | Hard timeout for one step, in seconds; empty sets none (a deadline that cuts the key build loses it). | empty |
| `ledger.partition.convertIntention.ttlSecondsAfterFinished` | How long a finished convert-intention Job and its log are kept. | `2592000` |
| `ledger.partition.resources.*` | CPU/Memory requests/limits of the partition runner pods. | See `values.yaml` |

#### Partition Runner

Both products run the same two workloads from their own image, ConfigMap, Secret and scheduling settings, and `tracer.partition.*` takes exactly the keys and defaults of `ledger.partition.*` except `convert`, `convertIntention`, `archive` and `archiveFloor`, which only the ledger has, so the key table above applies to both:

| | Ledger | Tracer |
|---|---|---|
| Image with `/partition` (the runner is on from; for the Tracer, the first tag with the command) | `ledger.image` from `4.5.0-beta.1` | `tracer.image` from `4.6.0-beta.30` |
| Database variables | `DB_TRANSACTION_*`, set inline from the release values | `DB_*` from the Tracer ConfigMap, `DB_PASSWORD` from the PostgreSQL Secret (the Tracer Secret with an external PostgreSQL) |
| Multi-tenant Valkey password | `REDIS_PASSWORD` | none: the tenant settings come from the Tracer Secret |
| Workloads | `midaz-ledger-partition`, `midaz-ledger-partition-reconcile-<tag>` | `midaz-tracer-partition`, `midaz-tracer-partition-reconcile-<tag>` |
| Reconcile hook on plain Helm | `post-install,pre-upgrade` | `post-install,post-upgrade` |
| Gauge prefix | `ledger_partition_` | `tracer_partition_` |

A name label past 63 characters (`<nameOverride>-<product>-partition[-reconcile]`) is shortened to a prefix, a hash of the whole value and a tail, so the partition workloads add no `nameOverride` limit of their own.

The hook timing differs because the Tracer is optional: the upgrade that turns it on creates its Secret and ConfigMap in the same release, so a `pre-upgrade` hook would start before they exist. The Tracer hook therefore runs after the release's resources are applied and carries no licence hook Secret and no inline environment. Both CronJobs sit in the same last Argo CD wave, one above the highest hook or Deployment wave of either product.

Ledger images from `4.5.0-beta.1` on ship a `/partition` binary next to `/app`, and the chart runs it in two workloads that reuse the ledger image, ConfigMap, Secret and scheduling settings: the `midaz-ledger-partition` CronJob runs `/partition ensure --reconcile-indexes` daily (creates future partitions on a partitioned database, reports their health and retries pending registered indexes), and the `midaz-ledger-partition-reconcile-<tag>` hook Job runs `/partition reconcile-indexes --tolerate-unavailable` on every install, upgrade and Argo CD sync, after the ledger migration Job and alongside the app rollout (Helm hook weight `10`, Argo CD wave `ledger.partition.reconcile.syncWave`, the Deployment's wave). Both set `DB_TRANSACTION_*` and `MULTI_TENANT_*` inline from the release values, so the `pre-upgrade` hook never reads the previous ConfigMap. On a database that keeps the unpartitioned layout both exit `0` without changes (`ensure` logs `skipped_reason=unpartitioned` per table). The hook never fails a deploy because of an unreachable tenant or a pending index; those still fail the daily CronJob (`kube_job_status_failed`). A non-zero exit of the CronJob is the alert signal: `1` a database or table needs attention, `2` a usage or startup error. The hook still fails on an invalid registry entry, a failed index build, a name conflict or a startup error. Set `ledger.partition.enabled=false` (`tracer.partition.enabled=false` for the Tracer) to turn both off, or `ledger.partition.reconcile.enabled=false` to keep only the CronJob; on a partitioned database `ensure` is what keeps future partitions ahead of the clock, and without it new rows eventually land in the DEFAULT partition. Argo CD applies the CronJob in the last sync wave, after this chart's own hooks and Deployments, so a failed scheduled run does not stop a sync of them, and the application still reads Degraded until a run succeeds.

From `4.5.0-beta.220` on, both ledger workloads check the license before they open a database, one attempt per run; with `LICENSE_KEY` that check needs outbound HTTPS to `https://license.lerian.io`. On plain Helm the ledger hook is `pre-upgrade`, so it runs before this release's Secret is written: the chart carries `ledger.secrets.LICENSE_KEY` to it in the `<ledger fullname>-license-hook` Secret (a `pre-install,pre-upgrade` hook of its own, weight `5`), and with `ledger.useExistingSecret=true` the key must already be in the existing Secret before the upgrade starts. A hook that cannot validate the license exits `2` and stops the upgrade after the migration Job ran, with the previous ledger still running on the migrated schema. For that reason the chart fails the render of a ledger image from `4.5.0-beta.59` on, the first that refuses to boot without a license, when it finds none. The check is skipped for a tag that is not SemVer. A `LICENSE_KEY` or `LICENSE_FILE_PATH` in `ledger.extraEnvVars` does not satisfy it: the `pre-upgrade` hook reads the ConfigMap of the previous release, so such a key misses the upgrade that adds it.

Each ledger partition Job (the reconcile hook and the daily, build, convert, convert-intention, archive and archive-floor Jobs) connects with one login: the maintenance login when `ledger.partition.maintenance.existingSecret` is set, else the application login. In the default install the application login owns the tables, so nothing more is needed. In single-tenant mode, once table ownership has moved off the application login, as the archive guard requires, make the maintenance login a member of both `midaz_maintenance` and the role that owns the tables: the owner paths of `reconcile-indexes` and `convert`, and `convert-intention`, which needs the owner, run as that login. In multi-tenant mode never make a tenant's login a member of the owner role: in Tenant Manager schema mode it is the shared administrative role that owns every tenant's tables. There the tenants use the owner functions, and the maintenance login comes from the Tenant Manager. The Tracer Jobs get their maintenance credential whenever `tracer.partition.maintenance.existingSecret` is set.

Signals to watch: the exit code of the CronJob (`kube_job_status_failed{job_name=~".*-partition-.*"} > 0` with kube-state-metrics); on a partitioned single-tenant database the ledger gauges `ledger_partition_future_buffer_depth` (warn when below the table's horizon for more than a day), `ledger_partition_default_rows` and `ledger_partition_default_inserts_total` (any value above zero is act-now); the Tracer exports the same gauges as `tracer_partition_*`; in multi-tenant mode the ledger's `tenant_dependency_up_ratio{dependency="partition"} == 0` for a tenant whose partitions are unhealthy. To check a database without waiting for the schedule, run `kubectl -n <namespace> create job partition-manual --from=cronjob/midaz-ledger-partition` (the Tracer's is `midaz-tracer-partition`).

Without this chart, run the same two steps from the ledger image with the ledger's own `DB_TRANSACTION_*` variables (or `MULTI_TENANT_*` and `APPLICATION_NAME` in multi-tenant mode): `/partition reconcile-indexes --tolerate-unavailable` after every migration run, alongside the rollout, and `/partition ensure --reconcile-indexes` once a day, off-peak.

##### Converting a Populated Database

With `ledger.partition.convert.enabled=true` the chart renders five suspended CronJobs that never run on their own, one per `/partition convert` step: `midaz-ledger-partition-convert-check`, `-prepare`, `-swap`, `-status` and `-abort`. Start a step with `kubectl -n <namespace> create job <job-name> --from=cronjob/midaz-ledger-partition-convert-<step>`; changing step needs no values change. Each Job reads the ledger ConfigMap and Secret, connects with the login described above, and sets `PARTITION_CONVERT_ENABLED=true`. A finished Job and its log stay for `ttlSecondsAfterFinished` (30 days).

Each step gets only its own flags, because the runner validates every flag it receives on every step (`--cut` against the clock, so a cut already past would break `check`, `status` and `swap`): `check`, `status` and `abort` get `--tenant` only; `prepare` adds `--cut`, `--free-bytes`, `--allow-unidentified-sessions` and `--allow-ensure-not-seen`; `swap` adds `--allow-unidentified-sessions`, `--allow-old-pending`, `--swap-lock-wait` and `--swap-execution`. The table above says which value feeds which flag.

The size limit of the plain index build (`PARTITION_CONVERT_PLAIN_BUILD_MAX_BYTES`, default 512 MiB, read from ledger images `4.7.0-beta.82` on) is deliberately not a `convert` value. To change it, set it in `ledger.extraEnvVars`: it lands in the ledger ConfigMap that every partition Job reads, so `check`, `status` and `prepare` read one limit.

##### Converting a Populated transaction_intention

Migration `000090` partitions an empty `transaction_intention` at migrate time and leaves a populated one as it is; the daily `ensure` pass then reports it as `unpartitioned`. With `ledger.partition.convertIntention.enabled=true` the chart renders four suspended CronJobs, one per `/partition convert-intention` step: `midaz-ledger-partition-convert-intention-check`, `-run`, `-status` and `-abort`. Start a step with `kubectl -n <namespace> create job <job-name> --from=cronjob/midaz-ledger-partition-convert-intention-<step>`. Each Job reads the ledger ConfigMap and Secret, connects with the login described above, and sets `PARTITION_CONVERT_ENABLED=true`. A finished Job and its log stay for `ttlSecondsAfterFinished` (30 days).

`check` and `status` change nothing. `run` builds the `(id, received_at)` key online, adds and validates a range below the next UTC month turn and attaches the table as the floor partition in one short transaction; it refuses within 120 hours of that turn. `abort` removes the range and the key before the swap. Every step gets `--tenant`; `check` and `run` also get `--free-bytes`, which they need while the key is left to build. The verb leaves `transaction` and `operation` as they are and shares their conversion lock, so it does not run while a `convert` of the pair is in progress.

##### History Archive

With `ledger.partition.archive.enabled=true` the chart renders `midaz-ledger-partition-archive`, an hourly CronJob (`concurrencyPolicy: Forbid`) that runs `/partition archive` from ledger images `4.5.0-beta.51` on. It moves the units that left the retain window to the bucket; what it archives and when is in the Midaz history archive guide (sections "Runner" and "Store"). It archives nothing until a table has a retain count, so turning the CronJob on changes no database by itself.

What the Job reads:

- **Bucket.** `ARCHIVE_STORE_BUCKET`, `ARCHIVE_STORE_REGION`, and `ARCHIVE_STORE_ENDPOINT` and `ARCHIVE_STORE_PATH_STYLE` for a store other than AWS S3, go in `ledger.extraEnvVars`. They land in the ledger ConfigMap, so the API and the Job read the same values, which the guide's "Store" section requires. An `http://` endpoint also needs `ALLOW_INSECURE_TLS=true`, which `ledger.configmap.ALLOW_INSECURE_TLS` already gives unless you set it to `false`; do not repeat it in `extraEnvVars`.
- **MongoDB.** The transaction and Fees MongoDB settings come from the ledger ConfigMap and their passwords from the same Secret as the API's, so the pass archives the fee lists with their transactions ("Fee lists" in the guide).
- **Bucket credentials.** From the ledger service account, whose token this Job mounts (IRSA), or from static keys in `archive.storeCredentials.existingSecret`. The `ledger.aws.rolesAnywhere` sidecar runs in the ledger Deployment only and is not available to the Job: on a cluster without IRSA, use `storeCredentials`.
- **Login.** The maintenance login when `ledger.partition.maintenance.existingSecret` is set, else the application login. In a schema that grants `USAGE` to `midaz_maintenance`, only a member of that role may freeze, seal and drop ("Who may archive" in the guide), so set `maintenance` there.

Sizing:

- **`archive.tmp.size`** is required: the export spills to a `TMPDIR` volume of its own (a generic ephemeral volume at `/scratch`), sized from "Runner sizing for operators" in the Midaz archive report for the largest unit, or the largest floor slice below.
- **Memory.** `archive.goMemLimit` sets `GOMEMLIMIT`; `archive.resources` replaces `ledger.partition.resources` for this Job and by default requests the same amount with no limit. Raise both together.
- **Deadline.** `archive.activeDeadlineSeconds` (6 h by default) must stay above the export of the largest unit, or of the copy, export and verification of the largest floor slice: a run killed in the middle starts that work again on the next pass.

##### Archiving a Converted Database

On a database whose `transaction` and `operation` were converted with `convert`, the history before the cut sits in one floor partition per table, and the archive takes it only through a floor plan, in slices of whole UTC days ("Converted databases", "Floor plan" and "Floor drain" in the guide). Without a plan, or with a plan and without `ARCHIVE_FLOOR_SLICES_ENABLED=true` in the archive Job, the hourly pass fails every hour on that database (`Partition archive floor held`, `reason=floor_plan_missing` or `floor_slices_disabled`) from 3 h after the retain is set and the cut has left the window. A database born partitioned needs none of this.

`ledger.partition.archiveFloor.enabled=true` renders two suspended CronJobs that never run on their own, `<fullname>-partition-archive-floor-plan` and `-status` (`midaz-ledger-partition-archive-floor-plan` with the default names; ledger images from the 4.8.0 line, `4.8.0-beta.1` on; `4.7.0` and its release candidates have no archive-floor command), and adds `ARCHIVE_FLOOR_SLICES_ENABLED=true` to the chart's archive CronJob, with `ARCHIVE_FLOOR_SLICES_PER_PASS` from `archiveFloor.slicesPerPass` and `ARCHIVE_FLOOR_REVERIFY_DOWNLOAD=true` from `archiveFloor.reverifyDownload` when set. `plan` gets the key too; `status` only reads and gets neither the key nor the plan flags. Both run as the maintenance login when set, else the application login, and touch PostgreSQL only: no bucket, MongoDB, service account or `TMPDIR` volume. They are independent of `archive.enabled`, so the plan Jobs also serve an archive CronJob you run yourself; that CronJob must carry `ARCHIVE_FLOOR_SLICES_ENABLED=true` (and the pace and download keys you choose) in its own environment.

Before you start, read the guide's runbook under "Floor drain": the ledger and the runner run a release with migration `000092`, and once the floor is frozen there is no way back to an earlier release ("Rollback"). Then, per database (per tenant in multi-tenant mode):

1. Set `archiveFloor.enabled=true` with `archive.enabled=true`, `archiveFloor.freeBytes` to the free disk of the database volume, in bytes, and, in multi-tenant mode, `archiveFloor.tenant`; choose `slicesPerPass` from "Pace" and set `reverifyDownload` only as "When to set `ARCHIVE_FLOOR_REVERIFY_DOWNLOAD`" says. Sync. The tenant and the plan flags are fixed in the CronJob, so change them with a values change and a sync before the next Job.
2. Set the retain with `partition configure --table transaction --interval <day|week|month> --retain <n>`, as the guide says. The chart renders no Job for `configure`.
3. Within 3 h of that call, run `ANALYZE` on a floor without statistics and record the plan: `kubectl -n <namespace> create job <job-name> --from=cronjob/<fullname>-partition-archive-floor-plan`. Its log line `Partition floor plan recorded` carries the cut, the slices, the largest slice and `copy_estimate_bytes`; a refusal logs `Partition floor plan refused` with its `reason` and changes nothing.
4. Check it with `kubectl -n <namespace> create job <job-name> --from=cronjob/<fullname>-partition-archive-floor-status`. The Job prints one JSON line per database: `plan`, `cut`, `slices`, `states`, `largest_slice_rows`, and as the drain advances `frozen_at`, `labels_seen`, `in_progress`, `published_at` and `sealed_at`.
5. Leave the hourly archive Job to it. Follow its `Partition archive floor ...` log lines (frozen, slice verified, rechecked, published, sealed, dropped, concluded) and the `status` Job, and clear each stop as "What the log shows" in the guide says. `status` shows the progress up to the seal; follow the drop and the conclusion in the archive Job's log.
6. After `Partition archive floor concluded` on every converted database, set `archiveFloor.enabled=false` and keep `archive.enabled=true`: from then on the database archives as one born partitioned.

#### Creating Ledger Secret Manually

If you want to use an existing Kubernetes Secret for the ledger service, you can create it manually with the following command:

```console
kubectl create secret generic midaz-ledger \
  --from-literal=DB_ONBOARDING_PASSWORD='<your-db-onboarding-password>' \
  --from-literal=DB_ONBOARDING_REPLICA_PASSWORD='<your-db-onboarding-replica-password>' \
  --from-literal=MONGO_ONBOARDING_PASSWORD='<your-mongo-onboarding-password>' \
  --from-literal=DB_TRANSACTION_PASSWORD='<your-db-transaction-password>' \
  --from-literal=DB_TRANSACTION_REPLICA_PASSWORD='<your-db-transaction-replica-password>' \
  --from-literal=MONGO_TRANSACTION_PASSWORD='<your-mongo-transaction-password>' \
  --from-literal=REDIS_PASSWORD='<your-redis-password>' \
  --from-literal=RABBITMQ_DEFAULT_PASS='<your-rabbitmq-password>' \
  --from-literal=RABBITMQ_CONSUMER_PASS='<your-rabbitmq-consumer-password>' \
  --from-literal=LICENSE_KEY='<your-license-key>' \
  --from-literal=LCRYPTO_HASH_SECRET_KEY='<your-hash-secret-key>' \
  --from-literal=LCRYPTO_ENCRYPT_SECRET_KEY='<your-encrypt-secret-key>' \
  --from-literal=MONGO_CRM_PASSWORD='<your-mongo-crm-password>' \
  --from-literal=MONGO_FEES_PASSWORD='<your-mongo-fees-password>' \
  -n midaz
```

**Note:** The ledger service uses module-specific database credentials (onboarding and transaction) since it combines both modules. The `DB_*`, `MONGO_*`, and `REDIS_PASSWORD` keys above are only read when the matching backend is **external**; for the bundled Bitnami subcharts those passwords are single-sourced from the subchart Secret via `secretKeyRef`, so the keys in this secret are ignored. Only `RABBITMQ_DEFAULT_PASS`, `RABBITMQ_CONSUMER_PASS`, `LICENSE_KEY`, the two `LCRYPTO_*` keys (4.x ledger with `KMS_VENDOR=none`) and (for external backends) the infra passwords are required.

Then configure the ledger service to use this existing secret:

```yaml
ledger:
  enabled: true
  useExistingSecret: true
  existingSecretName: "midaz-ledger"
```

On a release that already runs with the Secret this chart generated, `midaz-ledger` exists and Helm deletes it when `useExistingSecret` is turned on: create yours under another name, with the current values, and set that name in `existingSecretName`.

#### Enabling Ledger Service

To enable the ledger service:

```yaml
ledger:
  enabled: true
```

#### PostgreSQL Engine

By default the ledger runs every role in one process on the Lua engine. The keys below select the ledger's role and its PostgreSQL engine. Each key renders only when set, and a key in `ledger.extraEnvVars` takes precedence.

The chart renders one role per release, so the `engine` role is a second release of this chart beside the one that serves HTTP. Setting the keys does not move any tenant to the PostgreSQL engine, not even on a new database (see "Moving a tenant" below).

**The engine release.** Install it with the values file of the first release and, after it, a second file with only the differences, so every setting the two must share stays equal: `helm install midaz-engine <chart> -n midaz-engine -f values.yaml -f engine-values.yaml`. Give it its own namespace, because both releases create objects with the same names. It uses the stores, lane brokers and Tracer of the first release, so it runs none of the bundled dependencies and none of the maintenance jobs:

```yaml
# engine-values.yaml
namespaceOverride: midaz-engine
postgresql: {enabled: false}
mongodb: {enabled: false}
valkey: {enabled: false}
rabbitmq: {enabled: false}
tracer: {enabled: false}
crm: {enabled: false}
ledger:
  ingress: {enabled: false}      # the engine role serves no business route
  migrations: {enabled: false}   # the first release owns migrations and partitions
  partition: {enabled: false}
  autoscaling: {enabled: false}
  replicaCount: 2                # one process owns a lane, the other stands by
  resources:
    requests: {cpu: 250m, memory: 256Mi}
    limits: {memory: 1Gi}
  useExistingSecret: true
  existingSecretName: midaz-ledger-engine
  configmap:
    LEDGER_ROLE: engine
    LEDGER_ENGINE: postgres
    LEDGER_ENGINE_PER_TENANT: "false"   # the engine role refuses to boot with it on
    LEDGER_ENGINE_LANES: "<tenant-id>"  # empty with MULTI_TENANT_ENABLED=true
    LEDGER_ENGINE_BROKERS: "<broker>:9093"
    LEDGER_ENGINE_TLS_ENABLED: "true"
    LEDGER_ENGINE_SASL_MECHANISM: SCRAM-SHA-256
    LEDGER_ENGINE_SASL_USERNAME: "<user>"
    SD_ENABLED: "false"                 # not discoverable as the ledger
    IDP_DECLARATION_ENABLED: "false"    # the first release declares the permissions
  extraEnvVars:
    GOMEMLIMIT: "966367641"      # 90% of the 1Gi limit
```

Three things need a look in the values file of the first release:

- A key in `ledger.extraEnvVars` takes precedence over `ledger.configmap`. Move the role and engine keys of the table below out of `extraEnvVars`, or they override this file.
- A host that names a Service of the first namespace, such as a bundled `midaz-valkey-primary` or `midaz-tracer`, needs its full name here (`midaz-valkey-primary.midaz.svc.cluster.local`). That includes the replica and RabbitMQ hosts, which the init container waits for.
- The other `LEDGER_ENGINE_*` settings that both roles read, such as `LEDGER_ENGINE_TOPIC_PREFIX` and `LEDGER_ENGINE_MAX_REQUEST_WAIT_MS`, must be the same on both releases. Set them in the shared file.

Both roles need:

- **A synchronous standby.** An answered transaction survives a PostgreSQL failover only when the primary replicates synchronously, or with a managed equivalent such as RDS Multi-AZ or Aurora. With an asynchronous replica, a failover can lose transactions already answered with 201. The bundled PostgreSQL does not meet this by default, because its `synchronousCommit` is off.
- **TLS and SASL to the lane brokers.** The lane topics carry the requests that move money. With `DEPLOYMENT_MODE` `byoc` or `saas` the ledger refuses to boot without them. The chart renders `local` when the key is unset, and `local` skips that check, so set `DEPLOYMENT_MODE` in every environment that is not a local one. A process with `LEDGER_ENGINE_PER_TENANT` has the same requirement and also refuses to boot without brokers.
- **The Tracer.** Set `TRACER_BASE_URL` and the same `TRACER_*` and `M2M_*` settings on both releases (see [Tracer](#tracer)); without the URL the `engine` role refuses to boot. In multi-tenant mode the identity is read per tenant from `M2M_SECRETS_BACKEND`, under a path built from `ENV_NAME` and `APPLICATION_NAME` and, with Vault, in `M2M_VAULT_MOUNT`: all of them must be equal on both releases, and the engine namespace needs its own access to that backend (workload identity and region, or Vault access). Check that the engine settles a reservation before you move a tenant. An engine that cannot read it does not settle reservations: the one of a direct transaction expires after 5 minutes and its spend stops counting against the limits until a confirmation arrives, and the one of a hold can keep its capacity much longer. Only a stack with `DEPLOYMENT_MODE=local` can run without a Tracer, with `LEDGER_ENGINE_TRACER_DISABLED: "true"` in `ledger.extraEnvVars` and no URL.
- **Their own Secret.** The chart's ledger Secret has no slot for `LEDGER_ENGINE_SASL_PASSWORD` and `LEDGER_ENGINE_TLS_CA_CERT` (the CA only for a private one). Provide them through `ledger.useExistingSecret: true` and `ledger.existingSecretName`. That replaces the whole generated Secret, so the recipe in [Creating Ledger Secret Manually](#creating-ledger-secret-manually) is only the baseline. Add the credential of every integration that is on, such as `MULTI_TENANT_SERVICE_API_KEY`, `TRACER_M2M_CLIENT_SECRET` and the `STREAMING_*` ones. For a store bundled in the first release, take the password from that store's own Secret. A Secret does not cross namespaces, so create in the engine namespace every Secret the shared values file names, such as the license file and the image pull secret. On the first release, create it under a name other than `midaz-ledger`, for example `midaz-ledger-api`, because Helm deletes the Secret it generated under that name once `useExistingSecret` is on. Copy the current `LCRYPTO_*` values, or the stored CRM fields become unreadable. Make this change and wait for its rollout while every tenant is still on the Lua engine.
- **Memory.** Start from a 1Gi limit with `GOMEMLIMIT` at 90% of it on `api` pods, on `all` pods with `LEDGER_ENGINE_PER_TENANT`, and on an engine pod that serves one lane. An engine pod that serves more lanes needs more, and more engine replicas do not make a lane faster. On the pods that serve HTTP, also limit how many large creates run at once: the ledger admits requests by the size of their bodies, not by the memory they need, and that budget grows with `GOMEMLIMIT`, so more memory alone does not prevent an OOM restart. Set it with `LEDGER_ENGINE_API_INFLIGHT_BYTES` in `ledger.extraEnvVars`, from a measurement of your load (a quoted number of bytes, at least `"8388608"`).

**Moving a tenant.** Every tenant starts on the Lua engine and moves only through the `engine-switch` command of the ledger image. Until then an `api` release answers its transactions and balance reads with 503 (`0570`, `0542`), so do not set `LEDGER_ROLE: api` on the release that serves traffic before the switch.

This README is not the procedure. Before you move a tenant, follow "Switch between engines" in `docs/architecture/engine.md` of the Midaz release you run. It has the order, the rollback and the preconditions that the command cannot check, such as open partition conversions, resolved quarantine rows and the ledger version of every pod.

Check the first release before the switch too, because a moved tenant has no other pod to take its writes. The `api` role, and an `all` process as soon as `LEDGER_ENGINE_PER_TENANT` is on, refuse to boot unless `DB_TRANSACTION_ROUTE_TX_READS_TO_PRIMARY` is `"true"` (the default) and `LEDGER_ENGINE_API_WAIT_MS` (10 s by default) plus 5 s is below both `REQUEST_TIMEOUT_SEC` and `REQUEST_TIMEOUT_BATCH_SEC`.

| Key | Role | Description |
|---|---|---|
| `LEDGER_ROLE` | all | `api` for the release that serves HTTP, `engine` for the one that runs the lanes. Empty is `all`. |
| `LEDGER_ENGINE` | all | `postgres` with `api` and `engine`; empty or `lua` with `all`. The ledger refuses to boot with any other pair. |
| `LEDGER_ENGINE_PER_TENANT` | `all` | `"true"` lets one multi-tenant process serve each tenant on its own engine. Needs `LEDGER_ENGINE` empty or `lua`. From ledger `4.8.0`; older ones ignore it. |
| `LEDGER_ENGINE_LANES` | `api`, `engine` | The tenant id of the single lane, the same on both releases. Leave it empty with `MULTI_TENANT_ENABLED=true`. |
| `LEDGER_ENGINE_BROKERS`, `LEDGER_ENGINE_TLS_ENABLED`, `LEDGER_ENGINE_SASL_MECHANISM`, `LEDGER_ENGINE_SASL_USERNAME` | `api`, `engine`, and `all` with `LEDGER_ENGINE_PER_TENANT` | Connection to the lane topics, the same brokers on both releases. |
| `LEDGER_ENGINE_ASYNC_NOTICES_ENABLED` | `engine` | `"true"` publishes a batch's notices outside the lane. From ledger `4.9.0-beta.47`, but not in `4.9.0-rc.1`; ledger default `false`. |
| `LEDGER_ENGINE_EARLY_RESPONSE_ENABLED` | `api`, or `all` with `LEDGER_ENGINE_PER_TENANT` | `"true"` lets an eligible create answer from the database when its notice is late. From ledger `4.9.0-beta.47`, but not in `4.9.0-rc.1`; ledger default `false`. |
| `LEDGER_ENGINE_METADATA_BULK_ENABLED` | `engine` | Experimental. `"true"` writes a batch's metadata with one bulk write per collection. Keep it off on Amazon DocumentDB, where it cut approved transfers by about 65%. From ledger `4.8.0`; ledger default `false`. |
| `LEDGER_ENGINE_LANE_PREPARATION` | `engine` | Experimental. `p2` prepares the next batch's reads during the commit, `p2m` during the metadata write. To change the mode, `off` included, drain the lane and restart every engine process with the same value; the rollout of a changed key does not drain it. From ledger `4.8.0`; ledger default `off`. |
| `LEDGER_ENGINE_METADATA_AFTER_RESPONSE_RELEASE_LOCAL_COMMIT` | `api`, or `all` with `LEDGER_ENGINE_PER_TENANT` | Experimental. `"true"` releases the metadata of an answered create without waiting for the synchronous replica, so a failover can delay that metadata. It does not change how the transaction itself is committed. Ledger `4.8.0` ignores it, with a warning, unless `LEDGER_ENGINE_METADATA_AFTER_RESPONSE_ENABLED: "true"` is in `ledger.extraEnvVars` of both releases; from `4.9.0-beta.24` this key is enough. Ledger default `false`. |
| `LEDGER_ENGINE_TRACER_CONFIRM_EXPECTED_ENABLED` | `engine` | `"true"` confirms the Tracer reservations of an approved transaction with one call instead of one per reservation. Set it only after every Tracer pod, and then every engine pod, runs a release that has it, with the same value on every engine pod. Not in ledger `4.9.0-beta.49` or earlier; ledger default `false`. |

Other engine settings go in `ledger.extraEnvVars`.

### CRM (Customer Relationship Management)

The `crm` service provides APIs for managing holder data and their relationships with ledger accounts. Previously available as a separate chart (`plugin-crm`) deployed in the `midaz-plugins` namespace, the CRM is now served in-process by the 4.x ledger (the chart default); this `crm` workload runs the standalone 3.x image (`lerianstudio/midaz-crm:3.8.4`).

For more details, refer to the official documentation: [CRM Documentation](https://docs.lerian.studio/en/products/midaz/crm/crm-overview)


| Parameter | Description | Default Value |
|---|---|---|
| `crm.enabled` | Enable or disable the CRM service. | `false` |
| `crm.name` | Service name. | `"crm"` |
| `crm.replicaCount` | Number of replicas for the CRM service. | `1` |
| `crm.image.repository` | Repository for the CRM service container image. | `"lerianstudio/midaz-crm"` |
| `crm.image.pullPolicy` | Image pull policy. | `"Always"` |
| `crm.image.tag` | Image tag used for deployment. | See `values.yaml` |
| `crm.imagePullSecrets` | Secrets for pulling images from a private registry. | `[]` |
| `crm.nameOverride` | Overrides the default generated name by Helm. | `""` |
| `crm.fullnameOverride` | Overrides the full name generated by Helm. | `""` |
| `crm.podAnnotations` | Pod annotations for additional metadata. | `{}` |
| `crm.podSecurityContext` | Security context applied at the pod level. | `{}` |
| `crm.securityContext.*` | Defines security context settings for the container. | See `values.yaml` |
| `crm.pdb.enabled` | Specifies whether PodDisruptionBudget is enabled. | `true` |
| `crm.pdb.maxUnavailable` | Maximum number of unavailable pods; ignored when `minAvailable` is set. | `1` |
| `crm.pdb.annotations` | Annotations for the PodDisruptionBudget. | `{}` |
| `crm.deploymentUpdate.type` | Type of deployment strategy. | `"RollingUpdate"` |
| `crm.deploymentUpdate.maxSurge` | Maximum number of pods that can be created over the desired number of pods. | `1` |
| `crm.deploymentUpdate.maxUnavailable` | Maximum number of pods that can be unavailable during the update. | `0` |
| `crm.service.type` | Kubernetes service type. | `"ClusterIP"` |
| `crm.service.port` | Service port. | `4003` |
| `crm.ingress.enabled` | Specifies whether Ingress is enabled. | `false` |
| `crm.ingress.className` | Ingress class name. | `""` |
| `crm.ingress.annotations` | Additional ingress annotations. | `{}` |
| `crm.ingress.hosts` | Configured hosts for Ingress and associated paths. | `[]` |
| `crm.ingress.tls` | TLS configurations for Ingress. | `[]` |
| `crm.resources.*` | CPU/Memory resource requests/limits. | See `values.yaml` |
| `crm.autoscaling.enabled` | Specifies whether autoscaling is enabled. | `true` |
| `crm.autoscaling.minReplicas` | Minimum number of replicas for autoscaling. | `1` |
| `crm.autoscaling.maxReplicas` | Maximum number of replicas for autoscaling. | `3` |
| `crm.autoscaling.targetCPUUtilizationPercentage` | Target CPU utilization percentage for autoscaling. | `80` |
| `crm.autoscaling.targetMemoryUtilizationPercentage` | Target memory utilization percentage for autoscaling. | `80` |
| `crm.spread` | Per-component override of `global.scheduling.spread` (fields: enabled, hostname, zone, maxSkew). | `{}` |
| `crm.topologySpreadConstraints` | Raw topologySpreadConstraints; non-empty replaces the spread preset. | `[]` |
| `crm.nodeSelector` | Node selectors for pod scheduling. | `{}` |
| `crm.tolerations` | Tolerations for pod scheduling. | `[]` |
| `crm.affinity` | Affinity rules for pod scheduling. | `{}` |
| `crm.configmap.*` | Environment variables for the service. | See `values.yaml` |
| `crm.secrets.*` | Secrets for the service. | See `values.yaml` |
| `crm.useExistingSecret` | Use an existing secret instead of creating a new one. | `false` |
| `crm.existingSecretName` | The name of the existing secret to use. | `""` |
| `crm.extraEnvVars` | Extra environment variables, as a map of `NAME: value`. | `{}` |

#### Creating CRM Secret Manually

If you want to use an existing Kubernetes Secret for the CRM service, you can create it manually with the following command:

```console
kubectl create secret generic midaz-crm \
  --from-literal=LCRYPTO_HASH_SECRET_KEY='<your-hash-secret-key>' \
  --from-literal=LCRYPTO_ENCRYPT_SECRET_KEY='<your-encrypt-secret-key>' \
  --from-literal=MONGO_PASSWORD='<your-mongo-password>' \
  -n midaz
```

**Note:** `MONGO_PASSWORD` is only read when MongoDB is **external**; for the bundled MongoDB it is single-sourced from the chart's `<release>-mongodb` Secret via `secretKeyRef`, so the key in this secret is ignored.

Then configure the CRM service to use this existing secret:

```yaml
crm:
  enabled: true
  useExistingSecret: true
  existingSecretName: "midaz-crm"
```

#### Enabling CRM Service

To enable the CRM service:

```yaml
crm:
  enabled: true
  configmap:
    MONGO_NAME: "crm"
    MONGO_USER: "midaz"
  # MONGO_PASSWORD is single-sourced from the chart's bundled-MongoDB Secret
  # (Secret `midaz-mongodb`, key `mongodb-root-password`) — only set it here when
  # using an EXTERNAL MongoDB (mongodb.enabled=false / mongodb.external=true).
  # secrets:
  #   MONGO_PASSWORD: "<your-mongo-password>"
```

### Tracer

The `tracer` service provides real-time transaction validation and fraud prevention. From midaz v4 it ships from the monorepo (`components/tracer`) and is published as `lerianstudio/midaz-tracer`; the standalone `lerianstudio/tracer` 1.x image predates this configuration contract. It is disabled by default (`tracer.enabled=false`) and existing releases render unchanged.

- **Database.** Tracer uses the bundled PostgreSQL with the same `midaz` role that owns `onboarding` and `transaction`. `tracer.configmap.DB_HOST` is empty by default and resolves to this release's PostgreSQL primary Service (`<release>-postgresql-primary`, or `<release>-postgresql` in the standalone topology), so a release name other than `midaz` still connects; set it explicitly for an external PostgreSQL, where the render fails rather than guessing. Its database (`tracer.configmap.DB_NAME`, default `tracer`) is created by `files/midaz/init.sql` on a fresh internal cluster, and by the external bootstrap Job (`global.externalPostgresDefinitions.enabled=true`) otherwise; both paths use the configured name. On a pre-existing internal cluster, initdb scripts no longer run: create the configured database once by hand before enabling tracer (`CREATE DATABASE tracer;` with the default `tracer.configmap.DB_NAME`).
- **Migrations.** Neither tracer nor the v4 ledger migrates at startup anymore. `tracer.migrations` and `ledger.migrations` render the dedicated `midaz-tracer-migrations` / `midaz-ledger-migrations` runner Jobs, whose tag defaults to the matching application tag. The tracer Job renders when both `tracer.enabled` and `tracer.migrations.enabled` (default `true`) are true; the ledger Job is on for 4.x ledger tags only (`ledger.migrations.enabled` pins it either way). Setting either `migrations.enabled` to `false` means the schema must be applied out of band, because the v4 services no longer migrate themselves. Both Jobs are Argo CD `Sync` hooks because the bundled PostgreSQL Secret they read is only created during Sync; while a Job renders, its Deployment carries `argocd.argoproj.io/sync-wave: "1"` (`<component>.migrations.deploymentSyncWave`) so Argo CD applies the service only after the Job reports Complete. Against a pre-provisioned database, set `argocd.argoproj.io/hook: PreSync` under `<component>.migrations.annotations` instead.
- **Partition runner.** The chart schedules `/partition` from the tracer image once its tag ships it, like the ledger's; see [Partition Runner](#partition-runner).
- **Ledger to tracer transport.** The chart renders `ledger.configmap.TRACER_TRANSPORT` as empty by default, which the ledger resolves to gRPC. It only matters when the integration is on: with `TRACER_BASE_URL` empty (the default) the ledger never reads it. What the ledger accepts depends on its application version (checked against `components/ledger/internal/bootstrap/config.go` at each tag):

  | Ledger app version | `TRACER_TRANSPORT` unset or empty | `grpc` | `rest` |
  |---|---|---|---|
  | up to 4.1.x | gRPC | accepted | accepted (fallback) |
  | 4.2.0 and later (this chart's default image tag) | gRPC | accepted | refused at boot: `TRACER_TRANSPORT=rest is no longer supported` |

  The 4.2+ ledger is gRPC-only, so the render fails when `TRACER_BASE_URL` is set and `TRACER_TRANSPORT` is `rest` (matched case-insensitively and trimmed, as the ledger does). Leave it empty or set `grpc`. The tracer at 4.2.0 or later always listens on gRPC (`:4021` when `TRACER_GRPC_PORT` is unset), and the chart always publishes that port as `grpc` on the tracer container and Service: the numeric tail of `tracer.configmap.TRACER_GRPC_PORT` when set, else `tracer.service.grpcPort` (4021). The minimal combination for a bundled tracer at app tag 4.2.x:

  ```yaml
  tracer:
    enabled: true
  ledger:
    configmap:
      TRACER_BASE_URL: "midaz-tracer:4021"   # gRPC Service port; the Service name is fixed, see the release-name note
      TRACER_TRANSPORT: ""                    # empty resolves to gRPC; "grpc" is equivalent
  ```

  With the integration on, `PLUGIN_AUTH_ENABLED=true` and `MULTI_TENANT_ENABLED=false`, the render also fails unless `ledger.configmap.TRACER_M2M_CLIENT_ID` and `ledger.secrets.TRACER_M2M_CLIENT_SECRET` are set, mirroring the ledger's boot check. With `ledger.useExistingSecret=true` the chart cannot see the secret, so only the client id is checked and the ledger enforces the secret at boot. Multi-tenant reads the identity per tenant (`M2M_SECRETS_BACKEND`) and is not checked. Which seam identity and TLS mode to use (`TRACER_API_KEY`, the `TRACER_M2M_*` pair, `TRACER_TLS_MODE`) follows the tracer's `API_KEY_ENABLED` / `PLUGIN_AUTH_ENABLED` settings. A live ledger-to-tracer connection has not been verified with this chart.
- **CPU.** The tracer defaults to a 2 CPU limit and a 1 CPU request, with `GOGC=400`. The ledger waits up to 250 ms (its default `TRACER_TIMEOUT_MS`) for each reservation; with `failPosture=open` a late answer lets the transaction through without the tracer's limits and rules. On a load test at ~100 transfers/s, a tracer limited to 500m (the previous default) missed that budget for ~54% of reservations, and 2 CPUs with `GOGC=400` brought it to ~3%. `GOGC=400` cuts garbage collection from ~19 to ~4 cycles a second under load (the live heap stays in the tens of MB; `GOMEMLIMIT` still caps it). Override it with `tracer.configmap.GOGC`; a `GOGC` in `tracer.extraEnvVars` takes precedence. The higher request also moves the HPA trigger (`targetCPUUtilizationPercentage` is a share of the request), so pods scale out at ~800m of use instead of ~80m. A node needs 1 CPU free to schedule each tracer pod.
- **Memory.** `tracer.configmap.GOMEMLIMIT` must track `tracer.resources.limits.memory` (~90%). The image ships `GOMEMLIMIT=1800MiB`, sized for a 2Gi container, so without the override the Go heap outgrows a 512Mi cgroup and the pod is OOM-killed.
- **Fail-fast configuration.** The chart mirrors the tracer boot validators, so misconfiguration fails `helm template` instead of crash-looping: `API_KEY_ENABLED=true` requires an API key and rejects wildcard CORS; `MULTI_TENANT_ENABLED=true` requires `PLUGIN_AUTH_ENABLED=true`, a service API key, and rejects `API_KEY_ENABLED_ONLY_VALIDATION=true`; `tracer.useExistingSecret=true` requires `tracer.existingSecretName`. Booleans are matched the way the runtime parses them (`strconv.ParseBool`), so `TRUE`, `True`, `1`, `t` and `T` are treated as enabled here too.

```yaml
tracer:
  enabled: true
  configmap:
    API_KEY_ENABLED: "true"
    CORS_ALLOWED_ORIGINS: "https://app.example.com"
  secrets:
    API_KEY: "<your-api-key>"
  # DB_PASSWORD is single-sourced from the chart's bundled-PostgreSQL Secret
  # (Secret `midaz-postgresql`, key `password`) — only set it here when using an
  # EXTERNAL PostgreSQL (postgresql.enabled=false / postgresql.external=true).
```

#### Tracer without the ledger (`values-tracer-only.yaml`)

`values-tracer-only.yaml` runs one single-tenant Tracer with its migration Job and nothing else: no ledger, CRM, Tenant Manager, or bundled PostgreSQL, Valkey, MongoDB and RabbitMQ. It uses the installation's PostgreSQL and Access Manager, sets `DEPLOYMENT_MODE=byoc`, enables M2M inversion and product forward, and self-declares the permission manifest at boot. It holds no installation value; layer yours on top:

```bash
helm install midaz charts/midaz -f charts/midaz/values-tracer-only.yaml -f <installation values>
```

The installation fills, under keys the profile does not define (an empty key in `tracer.configmap` hides the matching `global.*` value):

| Value | Meaning |
|---|---|
| `tracer.image.tag` | Tracer image tag |
| `tracer.datastores.postgres.host`, `port`, `name`, `user`, `ssl` (or `global.datastores.postgres.*`) | The installation's PostgreSQL. The database and role exist before the release; the external bootstrap Job stays off because it also creates the ledger databases. A missing host fails the render. |
| Secrets, one path only: `tracer.secrets.DB_PASSWORD`, `LICENSE_KEY`, `IDP_M2M_CLIENT_SECRET`; or `tracer.useExistingSecret: true` with `tracer.existingSecretName` naming a Secret that holds `DB_PASSWORD`, `IDP_M2M_CLIENT_SECRET` and `LICENSE_KEY` (or the license through `tracer.licenseFile.existingSecret`) | With an existing Secret the chart does not render the Tracer Secret and ignores every `tracer.secrets.*`. |
| `PLUGIN_AUTH_ADDRESS` (or `global.auth.host`) | Cluster address of the installation's Access Manager auth; unset, it falls back to the chart default |
| `IDP_HOST` | The installation's identity service |
| `IDP_M2M_CLIENT_ID` | The Tracer's declaration application; its secret goes through the secrets path above |
| `TRACER_SEAM_ALLOWED_CLIENTS` | Client ids allowed to call the seam, in two steps (below) |

`TRACER_SEAM_ALLOWED_CLIENTS` changes in two steps. First boot: only the declaration application's client id, because a single-tenant Tracer with auth refuses to boot with an empty list outside `DEPLOYMENT_MODE=local`. Once the callers' service credentials exist: their client ids instead.

Callers reach the seam at `midaz-tracer.<namespace>:4021` (gRPC). In `byoc` the Tracer logs expected warnings at boot: the seam has no `TRACER_TLS_MODE`, `AUTH_CACHE_TTL` is unset, API keys are disabled, and PostgreSQL TLS is off while `ssl` keeps the chart default. Only a missing PostgreSQL host fails the render: an unset `PLUGIN_AUTH_ADDRESS` falls back to the chart default `http://plugin-access-manager-auth:4000`, so set it to the installation's auth address.

> **Images.** Every image this chart references is expected to be pullable anonymously, so no `imagePullSecrets` are needed for a default install; anonymous manifest requests for the ledger, ledger-migrations, tracer, tracer-migrations and CRM tags in `values.yaml` returned HTTP 200 on Docker Hub when this was last checked. If you mirror the images to a private registry, set `imagePullSecrets` and `image.repository` on each component.

## Observability

This chart deploys no observability stack. It creates no Grafana Deployment,
Service or Ingress, and it bundles no collector.

The application workloads export OpenTelemetry traces and metrics to a
collector you run yourself. That export is configured with
`otel-collector-lerian.enabled` — see
[OpenTelemetry Collector wiring](#opentelemetry-collector-wiring) for the
supported settings and for how to point the workloads at a collector that is
not node-local.

### Plaintext OTEL to the node-local collector (`ALLOW_INSECURE_OTEL`)

With a component's node-local collector wiring on (`otel-collector-lerian.enabled`) and no explicit endpoint, the pod ships telemetry to the collector on its own node at `http://$(HOST_IP):4317`, in plaintext. lib-observability refuses a plaintext exporter in production unless `ALLOW_INSECURE_OTEL` carries a reason, so the chart sets that variable on the container. `<component>` is `ledger`, `crm` or `tracer`. The value resolves in this order:

1. `<component>.configmap.ALLOW_INSECURE_OTEL`
2. `global.observability.allowInsecureOtel`, one value for the whole environment
3. the default reason, `node-local collector on the pod's own node`

`null` counts as unset. An empty string is an explicit refusal, and the app then refuses the plaintext exporter in production. The ConfigMap carries the configmap value, or else the global one, so the setting also reaches the app when the node-local collector is off and you point at an explicit plaintext endpoint.

A key in `<component>.extraEnvVars` is the legacy route. It still works, and the chart then adds no entry of its own. With `useExistingSecret: true` the chart cannot see the Secret, so the container entry overrides any `ALLOW_INSECURE_OTEL` held there; set `<component>.configmap.ALLOW_INSECURE_OTEL` instead. This needs `lerian-common-helm` 2.7.0 or later, which the chart depends on.

## Dependencies

This chart includes the following dependencies for the default installation. All dependencies are enabled by default.

### Valkey

- **Version:** 2.4.7
- **Repository:** oci://registry-1.docker.io/bitnamicharts
- **How to disable:** Set `valkey.enabled` to `false` in the values file.
- **Note:** If you have an existing Valkey or Redis instance, you can disable this dependency and configure Midaz Components to use your external instance, like this:

  ```yaml
  ledger:
    configmap:
      REDIS_HOST: { your-host }:{ your-host-port }

    secrets:
      REDIS_PASSWORD: { your-host-pass }
  ```

- **Important: Valkey is a datastore, not a cache.** The Ledger keeps state in Valkey that no other store holds: balances not yet synced to PostgreSQL, idempotency keys, engine receipts, account-block exceptions and the open fee debts of `deferrable` fees. An eviction or a lost write loses that state: a retried request can post twice, and an open fee debt is a receivable gone. The bundled Valkey therefore:
  - keeps its append-only file (`appendonly yes` from the subchart configuration) on its own volume, the claim `valkey-data-midaz-valkey-primary` (8Gi, ReadWriteOnce; `valkey.primary.persistence.size` and `valkey.primary.persistence.storageClass` change it). The claim is kept on `helm uninstall`, like the PostgreSQL and MongoDB volumes. Under Argo CD it survives deleting the application, but a sync with pruning deletes it once it leaves the rendered manifests (Valkey or its persistence turned off, `kind` changed, a sync to an older chart). To keep it then too, add `argocd.argoproj.io/sync-options: Prune=false` to `valkey.primary.persistence.annotations` (default `kind: Deployment`; Helm merges maps, so the chart's `helm.sh/resource-policy: keep` stays). A restart reloads the file.
  - runs with `--appendfsync always`: Valkey writes each change to disk before it answers, so a host crash loses no write the Ledger saw succeed. Under `everysec`, the Valkey default, a host crash loses the last second of writes, which can fork a balance from its operations, drop a fee debt or let a retry post twice. Every Ledger request that writes waits for the disk, so a slow volume shows in its latency.
  - runs with `--maxmemory-policy noeviction`. A full Valkey refuses new writes and the Ledger answers those requests with an error; no key is ever evicted.
  - uses the `Recreate` strategy, so an upgrade that changes the Valkey pod stops the old pod before the new one starts and two pods never write the same file. The Ledger answers errors until the new pod is ready. With `valkey.primary.kind: StatefulSet`, set `valkey.primary.updateStrategy.type: RollingUpdate`: a StatefulSet refuses `Recreate`.
  - runs an image pinned by digest, so the Valkey version that opens the volume changes only on a chart upgrade.

- **Sizing:** in the Lua engine (the default), `--maxmemory` must be at least 14 KB × (approvals per second × `X-TTL` + open `PENDING` transactions) + 1 KB × balances used in the last 24 hours, plus room for the open fee-debt lists and the balance-sync schedule. The client sets `X-TTL` per request (300 seconds by default, at most 604800), so use the longest one your clients send. At the default `X-TTL` and with few balances, 640mb holds about 150 approvals per second; about 600,000 balances used in a day fill it alone. The 14 KB is a two-leg transaction with little metadata: more legs, fees and metadata hold more, so measure your own with `MEMORY USAGE`. When you raise `--maxmemory`, raise the pod memory too (`valkey.primary.resourcesPreset` or `valkey.primary.resources`), leaving room for the copy an AOF rewrite makes, and raise `valkey.primary.persistence.size` to about three times `--maxmemory`, which the append-only file can reach during a rewrite. Growing an existing claim needs a StorageClass with `allowVolumeExpansion`. `extraFlags` is a list: setting it replaces the chart default, so restate every flag you want to keep:

  ```yaml
  valkey:
    primary:
      extraFlags:
        - "--maxmemory { your-size }"
        - "--maxmemory-policy noeviction"
        - "--appendfsync always"
        - "--hz 100"
        - "--maxclients 10000"
  ```

  With `valkey.primary.kind: StatefulSet` (not the default), Kubernetes refuses a new `persistence.size`, because it changes the StatefulSet's claim template. Set the new size (16Gi here) in your values, grow the claim itself, and delete the StatefulSet but not its pod or claim, so the next upgrade or Argo CD sync creates it again with the new template:

  ```bash
  kubectl -n midaz patch pvc valkey-data-midaz-valkey-primary-0 \
    -p '{"spec":{"resources":{"requests":{"storage":"16Gi"}}}}'
  kubectl -n midaz delete statefulset midaz-valkey-primary --cascade=orphan
  ```

  With an external Valkey or Redis instance, configure the same persistence, `appendfsync always` included, and `maxmemory-policy noeviction` on that instance. A `volatile-*` policy keeps fee debts, which carry no TTL, but still evicts idempotency keys.

### PostgreSQL

- **Version:** 16.3.5
- **Repository:** https://charts.bitnami.com/bitnami
- **How to disable:** Set `postgresql.enabled` to `false` in the values file.
- **Note:** If you have an existing PostgreSQL instance, you can disable this dependency and configure Midaz Components to use your external PostgreSQL, like this:

  ```yaml
  ledger:
    configmap:
      DB_ONBOARDING_HOST: { your-host }
      DB_ONBOARDING_USER: { your-host-user }
      DB_ONBOARDING_PORT: { your-host-port }
      DB_ONBOARDING_REPLICA_HOST: { your-replication-host }
      DB_ONBOARDING_REPLICA_USER: { your-replication-host-user }
      DB_ONBOARDING_REPLICA_PORT: { your-replication-host-port }
      DB_TRANSACTION_HOST: { your-host }
      DB_TRANSACTION_USER: { your-host-user }
      DB_TRANSACTION_PORT: { your-host-port }
      DB_TRANSACTION_REPLICA_HOST: { your-replication-host }
      DB_TRANSACTION_REPLICA_USER: { your-replication-host-user }
      DB_TRANSACTION_REPLICA_PORT: { your-replication-host-port }

    secrets:
      DB_ONBOARDING_PASSWORD: { your-host-pass }
      DB_ONBOARDING_REPLICA_PASSWORD: { your-replication-host-pass }
      DB_TRANSACTION_PASSWORD: { your-host-pass }
      DB_TRANSACTION_REPLICA_PASSWORD: { your-replication-host-pass }
  ```

#### External PostgreSQL Bootstrap Job

When using an external PostgreSQL (i.e., `postgresql.enabled: false`), this chart provides a one-shot bootstrap Job that:

- Creates the `onboarding` and `transaction` databases (and `tracer` when `tracer.enabled`) if they do not exist.
- Creates the `midaz` role/user if it does not exist and sets its password.
- Grants database privileges and `public` schema permissions so `midaz` can create tables.
- With `global.externalPostgresDefinitions.midazMigratesTransaction: false` (another role owns the transaction tables), `midaz` gets `USAGE` only on `public` in the transaction database and loses its `CREATE` on every run, including the skip run. Setting it back to `true` grants `midaz` its `CREATE` again on every run, including the skip run, while the chart's ledger migration Job migrates that database as `midaz`. The render fails while the chart's ledger migration Job still migrates that database as `midaz`.
- On every run, while the chart's Job migrates the transaction database as `midaz` and the ledger has not migrated it yet (no `public.schema_migrations`), it also revokes `CREATE` on `public` from `pg_database_owner`, so a non-superuser admin that owns the database does not hold it. A database already migrated keeps its ACL.
- Waits for connectivity with a 300s timeout.
- Is idempotent: if everything already exists, it prints and exits.

- Template: `charts/midaz/templates/bootstrap-postgres.yaml`
- Job name: `midaz-bootstrap-postgres`

Configure in `values.yaml`:

```yaml
postgresql:
  enabled: false  # disable bundled PostgreSQL to use an external one

global:
  externalPostgresDefinitions:
    enabled: true
    connection:
      host: "your-postgres-host"
      port: "5432"
    postgresAdminLogin:
      # Option A: Use an existing Secret (recommended)
      # Required keys: DB_USER_ADMIN, DB_ADMIN_PASSWORD
      useExistingSecret:
        name: "my-postgres-admin-secret"
      # Option B: Inline credentials (not recommended in production)
      # username: "postgres"
      # password: "s3cret"
    midazCredentials:
      # Option A: Use an existing Secret (recommended)
      # Required key: DB_PASSWORD_MIDAZ
      useExistingSecret:
        name: "my-midaz-credentials-secret"
      # Option B: Inline password (not recommended in production)
      # password: "midaz-password"
```

Notes:
- All secrets must be in the same namespace as the release.
- The Job has a TTL of 300 seconds after completion.

### MongoDB

- **Version:** 16.4.0
- **Repository:** https://charts.bitnami.com/bitnami
- **How to disable:** Set `mongodb.enabled` to `false` in the values file.
- **Note:** If you have an existing MongoDB instance, you can disable this dependency and configure Midaz Components to use your external MongoDB, like this:

  ```yaml
  ledger:
    configmap:
      MONGO_ONBOARDING_HOST: { your-host }
      MONGO_ONBOARDING_NAME: { your-host-name }
      MONGO_ONBOARDING_USER: { your-host-user }
      MONGO_ONBOARDING_PORT: { your-host-port }
      MONGO_TRANSACTION_HOST: { your-host }
      MONGO_TRANSACTION_NAME: { your-host-name }
      MONGO_TRANSACTION_USER: { your-host-user }
      MONGO_TRANSACTION_PORT: { your-host-port }
      MONGO_CRM_HOST: { your-host }
      MONGO_FEES_HOST: { your-host }

    secrets:
      MONGO_ONBOARDING_PASSWORD: { your-host-pass }
      MONGO_TRANSACTION_PASSWORD: { your-host-pass }
      MONGO_CRM_PASSWORD: { your-host-pass }
      MONGO_FEES_PASSWORD: { your-host-pass }
  ```

#### MongoDB replica set (chart 11.0.0)

The bundled MongoDB is now a one-member replica set (`mongodb.architecture: replicaset`, `replicaCount: 1`, no arbiter). The ledger records fee quota usage in a Mongo transaction, and a single-tenant ledger refuses to boot on a standalone MongoDB. The ledger and CRM hosts now default to `midaz-mongodb-headless`.

**Who is affected:** every release with `mongodb.enabled: true` (the default). An external MongoDB is untouched, but it must be a replica set or DocumentDB 4.0+ instance-based.

**Upgrading without acting:** the replica set starts on a new empty volume (`datadir-midaz-mongodb-0`), because a StatefulSet cannot mount the old claim `midaz-mongodb`, so holders, fee packages and every other Mongo document appear to be gone. With the Helm CLI the old volume is kept, unmounted. With Argo CD and prune on, the old claim is deleted and, with reclaimPolicy `Delete`, so is the data. With Argo CD and prune off (the default), the old Deployment `midaz-mongodb` keeps running and its pod is selected by the new `midaz-mongodb-headless` Service, so the ledger splits its connections between the old and the new MongoDB; delete `deploy/midaz-mongodb` and `svc/midaz-mongodb` before the ledger runs again.

**Option A, stay standalone for now.** Valid only while the ledger runs a release that does not record quota usage in a transaction; a newer single-tenant ledger refuses to boot on standalone.

```yaml
mongodb:
  architecture: standalone
  updateStrategy:
    type: Recreate
```

**Option B, migrate the data.** Commands assume release `midaz` in namespace `midaz`; turn Argo CD auto-sync off first. Under Argo CD the sync would undo the scale to 0 below on an install with autoscaling off (the Deployments then render `spec.replicas` from `replicaCount`), so before the sync that takes 11.0.0 set `ledger.autoscaling.enabled: false` and `ledger.replicaCount: 0` in the application values (and `crm.autoscaling.enabled: false` and `crm.replicaCount: 0` when `crm.enabled`): the Deployments then carry `replicas: 0` through the sync, which runs with prune (safe once the volume is patched to Retain). Run the `wait` before the dump. There is no Helm release to `helm upgrade`: after the restore, put the original values back and sync, then check that the ledger has ready pods (`kubectl -n midaz get deploy -l 'app.kubernetes.io/instance=midaz,app.kubernetes.io/name=midaz-ledger'`). With autoscaling on (the default) the Deployments omit `spec.replicas` and the HPA does not scale a Deployment sitting at 0, so scale both explicitly: `kubectl -n midaz scale deploy -l 'app.kubernetes.io/instance=midaz,app.kubernetes.io/name in (midaz-ledger,midaz-crm)' --replicas=<n>`, `<n>` being the `autoscaling.minReplicas` you use.

```console
$ kubectl -n midaz scale deploy -l 'app.kubernetes.io/instance=midaz,app.kubernetes.io/name in (midaz-ledger,midaz-crm)' --replicas=0
$ kubectl -n midaz wait --for=delete pod -l 'app.kubernetes.io/instance=midaz,app.kubernetes.io/name in (midaz-ledger,midaz-crm)' --timeout=120s
$ kubectl -n midaz exec deploy/midaz-mongodb -- sh -c 'mongodump --username "$MONGODB_ROOT_USER" --password "$MONGODB_ROOT_PASSWORD" --authenticationDatabase admin --archive' > midaz-mongo.archive
$ PV=$(kubectl -n midaz get pvc midaz-mongodb -o jsonpath='{.spec.volumeName}')
$ kubectl patch pv "$PV" -p '{"spec":{"persistentVolumeReclaimPolicy":"Retain"}}'
$ helm upgrade midaz oci://registry-1.docker.io/lerianstudio/midaz-helm --version 11.0.0 -n midaz -f values.yaml --set ledger.autoscaling.enabled=false,ledger.replicaCount=0,crm.autoscaling.enabled=false,crm.replicaCount=0
$ kubectl -n midaz rollout status sts/midaz-mongodb
$ kubectl -n midaz exec -i midaz-mongodb-0 -- sh -c 'mongorestore --username "$MONGODB_ROOT_USER" --password "$MONGODB_ROOT_PASSWORD" --authenticationDatabase admin --archive --drop --nsExclude "admin.*" --nsExclude "config.*"' < midaz-mongo.archive
$ helm upgrade midaz oci://registry-1.docker.io/lerianstudio/midaz-helm --version 11.0.0 -n midaz -f values.yaml
```

The password comes from the container's own `MONGODB_ROOT_USER` and `MONGODB_ROOT_PASSWORD` variables, so it never travels in the `pods/exec` request (kubectl sends exec arguments as query parameters, which an audit log records) and a custom `mongodb.auth.rootUser` needs no change. Inside the container `--password` is still visible in the mongod-side process list for the duration of the command: the MongoDB tools read no password from the environment, and a `--config` file would put it on disk. Then check holders and fee packages through the API, and once satisfied delete the old claim and its disk: `kubectl patch pv "$PV" -p '{"spec":{"persistentVolumeReclaimPolicy":"Delete"}}'`, then `kubectl -n midaz delete pvc midaz-mongodb`.

**Also check:**

- an own `mongodb.auth.existingSecret` needs a `mongodb-replica-set-key` key;
- an Argo CD install that sets `mongodb.auth.rootPassword` also sets `mongodb.auth.replicaSetKey`, or the key changes on every render;
- values that pin a Mongo host to `midaz-mongodb` change to `midaz-mongodb-headless`;
- values that set `mongodb.updateStrategy.type: Recreate` drop it, unless they also pin `mongodb.architecture: standalone` (Option A): a StatefulSet refuses Recreate and the upgrade fails;
- connection strings do not change.

### RabbitMQ

- **Version:** 2.1.11
- **Repository:** https://groundhog2k.github.io/helm-charts
- **How to disable:** Set `rabbitmq.enabled` to `false` in the values file.
- **Broker version:** the bundled image is RabbitMQ 3.13.6. The Midaz ledger documents RabbitMQ 4.1.x as its supported broker, so for production use an external RabbitMQ 4.1.x.

- **Important — no persistent volume:** by default, the bundled RabbitMQ has no persistent volume. When its pod is recreated, it loses its queues and messages. For production, give it a volume with `rabbitmq.storage.requestedSize` (for example `8Gi`, plus `rabbitmq.storage.className` if you need a specific StorageClass), or use an external RabbitMQ instance. Kubernetes refuses changes to a StatefulSet's `volumeClaimTemplates`, so adding the volume to an existing release requires deleting the RabbitMQ StatefulSet first.

- **Important:** When using an external RabbitMQ instance, it is essential to create the `transaction` and `consumer` users and load the RabbitMQ definitions from the [`load_definitions.json`](https://github.com/LerianStudio/helm/blob/main/charts/midaz/files/rabbitmq/load_definitions.json) file. These definitions contain crucial configurations (the two users' permissions, queues, exchanges, bindings) required for Midaz Components to function correctly. Without these definitions, Midaz Components will not operate as expected.

- **You have two options to load the definitions:**

1. **Automatically:**
Enable the bootstrap job in your values.yaml to automatically apply the RabbitMQ definitions to your external instance:

      ```yaml
      global:
        externalRabbitmqDefinitions:
          enabled: true
      ```

2. **Manually:**
You can also apply them with RabbitMQ's HTTP API. First create the two users with your own passwords, the ones you give the ledger as `RABBITMQ_DEFAULT_PASS` and `RABBITMQ_CONSUMER_PASS` (JSON-escape a `"` or `\` in them), then load the definitions, whose permissions need those users:

    ```console
    curl -u {admin-user}:{admin-pass} -X PUT -H "Content-Type: application/json" \
      -d '{"password":"{transaction-pass}","tags":"management"}' http://{host}:{port}/api/users/transaction
    curl -u {admin-user}:{admin-pass} -X PUT -H "Content-Type: application/json" \
      -d '{"password":"{consumer-pass}","tags":"management"}' http://{host}:{port}/api/users/consumer
    curl -u {admin-user}:{admin-pass} -X POST -H "Content-Type: application/json" \
      -d @load_definitions.json http://{host}:{port}/api/definitions
    ```
    The load_definitions.json file is located at:

    ```console
    charts/midaz/files/rabbitmq/load_definitions.json
    ```

#### External RabbitMQ Bootstrap Job

To streamline external RabbitMQ setup, this chart provides a one-shot Job that:

- Applies the standard definitions file (`charts/midaz/files/rabbitmq/load_definitions.json`) via the HTTP API.
- Creates/updates the `transaction` and `consumer` users with custom passwords.
- Waits for AMQP connectivity with a 300s timeout.

- Template: `charts/midaz/templates/bootstrap-rabbitmq.yaml`
- Job name: `midaz-bootstrap-rabbitmq`

Configure in `values.yaml`:

```yaml
rabbitmq:
  enabled: false  # disable bundled RabbitMQ to use an external one

global:
  externalRabbitmqDefinitions:
    enabled: true
    connection:
      protocol: "http"          # http or https
      host: "your-rabbitmq-host"
      port: "15672"             # HTTP management port
      portAmqp: "5672"          # AMQP port (for connectivity check)
    rabbitmqAdminLogin:
      # Option A: Use an existing Secret (recommended)
      # Required keys: RABBITMQ_ADMIN_USER, RABBITMQ_ADMIN_PASS
      useExistingSecret:
        name: "my-rabbitmq-admin-secret"
      # Option B: Inline credentials (not recommended in production)
      # username: "admin"
      # password: "s3cret"
    appCredentials:
      # Option A: Use an existing Secret (recommended)
      # Required keys: RABBITMQ_DEFAULT_PASS, RABBITMQ_CONSUMER_PASS
      useExistingSecret:
        name: "my-rabbitmq-app-credentials"
      # Option B: Inline passwords (not recommended in production)
      # transactionPassword: "transaction-pass"
      # consumerPassword: "consumer-pass"
```

Notes:
- All secrets must be in the same namespace as the release.
- A successful Job is deleted; a failed one keeps its pods, so `kubectl logs job/midaz-bootstrap-rabbitmq` shows the reason.

 
#### RabbitMQ over TLS/SSL

If your RabbitMQ server requires TLS/SSL, update the client environment variables to use secure protocols:

```yaml
ledger:
  configmap:
    RABBITMQ_URI: "amqps"      # was "amqp"
```

### OpenTelemetry Collector wiring

Since `8.4.0` the `otel-collector-lerian` subchart is no longer installed as a dependency of this chart (the dependency was removed; see [`UPGRADE-8.4.md`](docs/UPGRADE-8.4.md) for the migration story). The `otel-collector-lerian.enabled` flag now only controls whether `HOST_IP`, `POD_IP`, `OTEL_EXPORTER_OTLP_ENDPOINT=$(HOST_IP):4317` and `OTEL_RESOURCE_ATTRIBUTES=k8s.pod.ip=$(POD_IP)` are injected into the `ledger`, `crm` and `tracer` deployments.

By default `enabled: true` — Midaz expects a node-local OTel collector listening on `4317` (`hostPort` or `hostNetwork`). Install the [otel-collector-lerian chart](../otel-collector-lerian) separately or point your own collector at the same port.

```yaml
otel-collector-lerian:
  enabled: true    # injects OTEL env vars (default)
```

If you don't want telemetry exported, or you want to send telemetry to an endpoint that isn't a node-local collector on `:4317`, leave `enabled: false` and configure `OTEL_EXPORTER_OTLP_ENDPOINT` directly in the application configmap:

```yaml
otel-collector-lerian:
  enabled: false

ledger:
  configmap:
    OTEL_EXPORTER_OTLP_ENDPOINT: "https://your-collector.example.com:4317"
crm:
  configmap:
    OTEL_EXPORTER_OTLP_ENDPOINT: "https://your-collector.example.com:4317"
```

The schema declares only `enabled` under `otel-collector-lerian:` and does not reject other keys (`additionalProperties` is `true`), but the templates read only `enabled`: legacy keys such as `external`, `extraEnvs`, `exporters` or `opentelemetry-collector` render without error and have no effect.
