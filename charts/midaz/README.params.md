# Parameters

## Parameters

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| `global.externalRabbitmqDefinitions` | object | `{}` | Bootstrap job for external RabbitMQ: creates users, vhosts, and permissions |
| `global.externalRabbitmqDefinitions.enabled` | bool | `false` | Enable or disable the RabbitMQ bootstrap job |
| `global.externalRabbitmqDefinitions.connection` | object | `{}` | RabbitMQ connection settings |
| `global.externalRabbitmqDefinitions.connection.protocol` | string | `"http"` | RabbitMQ protocol (http or https) |
| `global.externalRabbitmqDefinitions.connection.host` | string | `"midaz-rabbitmq"` | RabbitMQ host (management API endpoint) |
| `global.externalRabbitmqDefinitions.connection.port` | string | `"15672"` | RabbitMQ HTTP management port |
| `global.externalRabbitmqDefinitions.connection.portAmqp` | string | `"5672"` | RabbitMQ AMQP port (for connectivity check) |
| `global.externalRabbitmqDefinitions.rabbitmqAdminLogin` | object | `{}` | Admin credentials for RabbitMQ management API |
| `global.externalRabbitmqDefinitions.rabbitmqAdminLogin.useExistingSecret.name` | string | `""` | Name of existing secret containing RABBITMQ_ADMIN_USER and RABBITMQ_ADMIN_PASS keys |
| `global.externalRabbitmqDefinitions.rabbitmqAdminLogin.username` | string | `"midaz"` | Admin username (ignored if useExistingSecret.name is set) |
| `global.externalRabbitmqDefinitions.rabbitmqAdminLogin.password` | string | `""` | Admin password (ignored if useExistingSecret.name is set) |
| `global.externalRabbitmqDefinitions.appCredentials` | object | `{}` | Credentials for application users created by the job |
| `global.externalRabbitmqDefinitions.appCredentials.useExistingSecret.name` | string | `""` | Name of existing secret containing RABBITMQ_DEFAULT_PASS and RABBITMQ_CONSUMER_PASS keys |
| `global.externalRabbitmqDefinitions.appCredentials.transactionPassword` | string | `""` | Password for transaction user (ignored if useExistingSecret.name is set) |
| `global.externalRabbitmqDefinitions.appCredentials.consumerPassword` | string | `""` | Password for consumer user (ignored if useExistingSecret.name is set) |
| `global.externalPostgresDefinitions` | object | `{}` | Bootstrap job for external PostgreSQL: creates databases, roles, and grants privileges |
| `global.externalPostgresDefinitions.enabled` | bool | `false` | Enable or disable the PostgreSQL bootstrap job |
| `global.externalPostgresDefinitions.connection` | object | `{}` | PostgreSQL connection settings |
| `global.externalPostgresDefinitions.connection.host` | string | `"midaz-postgresql-primary"` | PostgreSQL host |
| `global.externalPostgresDefinitions.connection.port` | string | `"5432"` | PostgreSQL port |
| `global.externalPostgresDefinitions.postgresAdminLogin` | object | `{}` | Admin credentials for PostgreSQL |
| `global.externalPostgresDefinitions.postgresAdminLogin.useExistingSecret.name` | string | `""` | Name of existing secret containing DB_USER_ADMIN and DB_ADMIN_PASSWORD keys |
| `global.externalPostgresDefinitions.postgresAdminLogin.username` | string | `"postgres"` | Admin username (ignored if useExistingSecret.name is set) |
| `global.externalPostgresDefinitions.postgresAdminLogin.password` | string | `""` | Admin password (ignored if useExistingSecret.name is set) |
| `global.externalPostgresDefinitions.midazCredentials` | object | `{}` | Credentials for midaz role created by the job |
| `global.externalPostgresDefinitions.midazCredentials.useExistingSecret.name` | string | `""` | Name of existing secret containing DB_PASSWORD_MIDAZ key |
| `global.externalPostgresDefinitions.midazCredentials.password` | string | `""` | Password for midaz role (ignored if useExistingSecret.name is set) |
| `global.externalPostgresDefinitions.midazMigratesTransaction` | bool | `true` | true (default): the ledger migrates the transaction database as `midaz`, which owns its tables and keeps CREATE on its `public` schema. false: another role owns them (set `ledger.migrations.enabled: false` and migrate as that owner); every run gives `midaz` USAGE only there and revokes its CREATE. Setting it back to true restores `midaz`'s CREATE on every run while the chart Job migrates that database as `midaz`. Onboarding and tracer keep the grant either way. |
| `global.externalMongoDefinitions` | object | `{}` | Bootstrap job for external MongoDB: creates users and grants privileges |
| `global.externalMongoDefinitions.enabled` | bool | `false` | Enable or disable the MongoDB bootstrap job |
| `global.externalMongoDefinitions.connection` | object | `{}` | MongoDB connection settings |
| `global.externalMongoDefinitions.connection.host` | string | `"midaz-mongodb"` | MongoDB host |
| `global.externalMongoDefinitions.connection.port` | string | `"27017"` | MongoDB port |
| `global.externalMongoDefinitions.mongoAdminLogin` | object | `{}` | Admin credentials for MongoDB (rootUser from bitnami subchart) |
| `global.externalMongoDefinitions.mongoAdminLogin.useExistingSecret.name` | string | `""` | Name of existing secret containing MONGO_ROOT_USER and MONGO_ROOT_PASSWORD keys |
| `global.externalMongoDefinitions.mongoAdminLogin.username` | string | `"midaz"` | Admin username (ignored if useExistingSecret.name is set) |
| `global.externalMongoDefinitions.mongoAdminLogin.password` | string | `""` | Admin password (ignored if useExistingSecret.name is set) |
| `global.externalMongoDefinitions.midazCredentials` | object | `{}` | Credentials for midaz user created by the job |
| `global.externalMongoDefinitions.midazCredentials.useExistingSecret.name` | string | `""` | Name of existing secret containing MONGO_APP_USER and MONGO_APP_PASSWORD keys |
| `global.externalMongoDefinitions.midazCredentials.username` | string | `"midaz"` | App username (ignored if useExistingSecret.name is set) |
| `global.externalMongoDefinitions.midazCredentials.password` | string | `""` | Password for midaz user (ignored if useExistingSecret.name is set) |
| `global.externalMongoDefinitions.midazCredentials.roles` | list | `readWrite` on `onboarding`, `transaction`, `crm`, `fees` | List of roles to grant to the user. Each item is a {role, db} pair. |
| `global.datastores` | object | `{}` | Shared datastore masks. Keys: postgresOnboarding / postgresTransaction / mongoOnboarding / mongoTransaction / mongoCrm / mongoFees / mongo / redis / broker. Each accepts host/port/user/replicaHost/name; `ssl` is honored only under the generic `postgres` key (and `global.cloud`), not under `postgresOnboarding`/`postgresTransaction`. |
| `global.observability` | object | `{}` | Env-wide observability (OTel collector): enabled / otlpEndpoint / deploymentEnvironment / allowInsecureOtel. |
| `global.multiTenant` | object | `{}` | Env-wide multi-tenant (tenant-manager): url / redisHost / redisPort / redisTls / ... |
| `global.streaming` | object | `{}` | Env-wide streaming (lib-streaming / RedPanda): brokers / saslMechanism / saslUsername / tlsEnabled / ... |
| `global.auth` | object | `{}` | Env-wide auth (plugin-access-manager): enabled / host. |
| `global.serviceDiscovery` | object | `{}` | Env-wide service discovery (Consul): see lerian-common.serviceDiscovery.env. |
| `global.scheduling.spread.enabled` | bool | `true` | Master switch for the topologySpreadConstraints preset (lerian-common.topologySpreadConstraints) applied to every Deployment (ledger, crm and tracer). Each constraint counts only the component's own pods of the same ReplicaSet (`matchLabelKeys: [pod-template-hash]`). |
| `global.scheduling.spread.hostname` | string | `"ScheduleAnyway"` | Spread across nodes (`kubernetes.io/hostname`): `ScheduleAnyway` (soft) \| `DoNotSchedule` (hard) \| `""` (off). |
| `global.scheduling.spread.zone` | string | `""` | Spread across zones (`topology.kubernetes.io/zone`): `ScheduleAnyway` \| `DoNotSchedule` \| `""` (off). Off by default: nodes without the zone label are skipped when scoring a soft spread, which would cancel the hostname spread on bare-metal/k3s. |
| `global.scheduling.spread.maxSkew` | int | `1` | Max allowed pod-count difference between topology domains (integer >= 1). |
| `global.scheduling.spread.minDomains` | int | `0` | Minimum eligible domains for `DoNotSchedule` constraints (0 = off). With fewer domains the scheduler treats the global minimum as 0, so a hard hostname spread never stacks replicas on one node. |
| `global.scheduling.spread.nodeTaintsPolicy` | string | `""` | `Honor` \| `Ignore` \| `""` (omitted = Kubernetes default `Ignore`). `Honor` counts only nodes whose taints the pod tolerates. |
| `ledger.name` | string | `ledger` | Service name |
| `ledger.enabled` | bool | `true` | Enable or disable the ledger service |
| `ledger.health.stack` | string | `go` | Runtime stack for the health preset; probes, `HEALTH_PORT` 8099, drain, grace, strategy and PDB come from it (image tag `4.5.0-beta.94` or later) |
| `ledger.health.shutdownSeconds` | int | unset (preset: `30`) | `SHUTDOWN_TIMEOUT`: the one shutdown budget after the drain; pod grace is drain + this + 10s |
| `ledger.replicaCount` | int | `2` | Number of replicas for the ledger service |
| `ledger.revisionHistoryLimit` | int | `10` | Number of old ReplicaSets to retain for deployment rollback |
| `ledger.image.repository` | string | `lerianstudio/midaz-ledger` | Repository for the ledger service container image |
| `ledger.image.pullPolicy` | string | `IfNotPresent` | Image pull policy |
| `ledger.image.tag` | string | `4.4.0` | Image tag used for deployment. A tag from `4.5.0-beta.94` on turns on the health preset; a lower tag keeps the 4.4 probes and ports |
| `ledger.migrations` | object | `{}` | Dedicated migration runner (`midaz-ledger-migrations`, built FROM migrate/migrate) applying the onboarding and transaction migration sets. |
| `ledger.migrations.enabled` | bool | `nil` | Run the migration Job. Unset means auto: on for 4.x ledger tags, which removed in-process migration, off for 3.x, which still migrates at startup. Set false to keep it off when the schema is applied out-of-band. |
| `ledger.migrations.image.repository` | string | `lerianstudio/midaz-ledger-migrations` | Repository for the ledger migration-runner image |
| `ledger.migrations.image.pullPolicy` | string | `IfNotPresent` | Image pull policy |
| `ledger.migrations.image.tag` | string | `""` | Migration image tag. Empty tracks `ledger.image.tag` so the schema and the binary reading it cannot drift. |
| `ledger.migrations.annotations` | object | `{}` | Extra Job annotations. The Job is an Argo CD Sync hook by default because the bundled PostgreSQL Secret it reads is only created during Sync; against a pre-provisioned database, set `argocd.argoproj.io/hook: PreSync` here to order it ahead of the Deployment. |
| `ledger.migrations.deploymentSyncWave` | string | `"1"` | Argo CD sync wave stamped on the ledger Deployment while this Job renders, so the Deployment is applied only once the Job reports Complete (the Job itself stays in the default wave, with the bundled PostgreSQL Secret it reads). Set to "" to drop the annotation and let both apply together. Ignored by plain `helm install`. |
| `ledger.migrations.backoffLimit` | int | `6` | Retries before the Job is marked failed |
| `ledger.migrations.activeDeadlineSeconds` | int | `600` | Hard timeout for the whole Job: every pending migration of both databases together, and the wait for PostgreSQL. An index build on a large `operation` table can outlast it, and plain Helm stops waiting at `--timeout` (5 minutes by default). A build cut short leaves an invalid index and a dirty version. On a large database, pre-build the pending concurrent indexes before the upgrade (Midaz migrations guide, "Upgrading a large database"), or raise this value together with `--timeout`. |
| `ledger.migrations.ttlSecondsAfterFinished` | int | `259200` | How long the finished Job is kept for inspection |
| `ledger.migrations.waitForPostgres` | object | `{}` | Wait for the PostgreSQL endpoint before running migrate |
| `ledger.migrations.waitForPostgres.enabled` | bool | `true` | Enable or disable the wait-for-postgres init container |
| `ledger.migrations.waitForPostgres.image.repository` | string | `busybox` | Repository for the wait-for-postgres init container image |
| `ledger.migrations.waitForPostgres.image.tag` | string | `"1.37"` | Image tag for the wait-for-postgres init container image |
| `ledger.migrations.resources.limits` | object | See `values.yaml` | CPU and memory limits for the migration Job |
| `ledger.migrations.resources.requests` | object | See `values.yaml` | Minimum CPU and memory requests for the migration Job |
| `ledger.partition` | object | `{}` | Partition runner (`/partition`, shipped in the ledger image). A CronJob runs `partition ensure` on its schedule, daily by default: it creates the time partitions of the partitioned transaction tables ahead of the clock and reports their health through its exit code (0 healthy or unpartitioned, 1 needs attention, 2 invalid configuration). In multi-tenant mode it visits every active tenant. |
| `ledger.partition.enabled` | bool | `nil` | Run the `partition ensure` CronJob. Unset (the default) means auto: on for ledger tags >= 4.5.0-beta.1 (every ledger image from that tag on ships the runner), off below that and for non-SemVer tags. Set true or false to override. |
| `ledger.partition.schedule` | string | `"0 6 * * *"` | Cron schedule of the `partition ensure` run, read in `timeZone`. The default, 06:00 in that zone, stays clear of the early-morning backup and maintenance windows managed PostgreSQL services often default to; pick a time outside your database's own windows. |
| `ledger.partition.timeZone` | string | `""` | IANA time zone for `schedule` (e.g. "America/Sao_Paulo"). Empty uses the time zone of the kube-controller-manager, UTC on most managed clusters; set it to pin the schedule to a zone. |
| `ledger.partition.activeDeadlineSeconds` | int | `1800` | Hard timeout for one run, in seconds |
| `ledger.partition.maxBuildBytes` | int | `12884901888` | Largest relation, in bytes (the table, or one partition), whose index build the scheduled `ensure --reconcile-indexes` run starts, rendered as `PARTITION_INDEX_BUILD_MAX_BYTES`. A larger one is not started: the entry stays `pending` with detail `build_deferred` and the run exits 1 until the index exists. `0` sets no limit. Default 12 GiB. Read by ledger images 4.7.0 and later; older images ignore it. |
| `ledger.partition.buildWindowSeconds` | int | `600` | Seconds, from the start of the scheduled run, during which it starts index builds, rendered as `PARTITION_INDEX_BUILD_WINDOW_SECONDS`; a build due later is deferred. `0` sets no window. Images 4.7.0 and later. |
| `ledger.partition.reconcile.enabled` | bool | `true` | Run `partition reconcile-indexes` as a Sync/upgrade hook Job after the migration Job. It exits 0 on an empty registry, an unpartitioned table or a database without the partition support migration, so it never blocks a sync on an older schema. |
| `ledger.partition.reconcile.syncWave` | string | `"1"` | Argo CD sync wave of the reconcile Job (after the migration Job's default wave 0). On plain Helm the hook weight "10" orders it instead. |
| `ledger.partition.reconcile.activeDeadlineSeconds` | int | `1800` | Hard timeout for the reconcile Job, in seconds (a concurrent index build on a large partition can take a while) |
| `ledger.partition.reconcile.maxBuildBytes` | int | `2147483648` | Largest relation, in bytes, whose index build the reconcile hook starts. A larger one stays `pending` (`build_deferred`) and the hook still exits 0, leaving it to the scheduled run or to `partition.build`. `0` sets no limit. Default 2 GiB. Raise it together with `reconcile.activeDeadlineSeconds` (and Helm `--timeout`) to keep building a larger table in the hook. Images 4.7.0 and later. |
| `ledger.partition.reconcile.buildWindowSeconds` | int | `60` | Seconds, from the start of the reconcile hook, during which it starts index builds. `0` sets no window. Images 4.7.0 and later. |
| `ledger.partition.build.enabled` | bool | `false` | Render `<fullname>-partition-build`, a suspended CronJob that runs `partition reconcile-indexes` with both build bounds at `0` (no limit, no window), for an index the bounded runs deferred. It never runs by itself: start it with `kubectl create job --from=cronjob/<name> <job-name> -n <namespace>`, then set this back to false. |
| `ledger.partition.build.activeDeadlineSeconds` | int | `nil` | Hard timeout for the on-demand build, in seconds. Empty sets no deadline. |
| `ledger.partition.build.ttlSecondsAfterFinished` | int | `259200` | How long a finished on-demand build Job is kept for inspection |
| `ledger.partition.convert.enabled` | bool | `false` | Ledger only. Render five suspended CronJobs, `<fullname>-partition-convert-<step>` for `check`, `prepare`, `swap`, `status` and `abort`, that convert a populated unpartitioned database (ledger tags from `4.7.0-beta.77` except `4.7.0-rc.1`). They never run by themselves: start a step with `kubectl create job --from=cronjob/<fullname>-partition-convert-<step> <job-name> -n <namespace>`. Turn it on only while a conversion is open. `PARTITION_CONVERT_PLAIN_BUILD_MAX_BYTES` is deliberately not a key here: set it in `ledger.extraEnvVars`, so every step reads one limit from the ledger ConfigMap. |
| `ledger.partition.convert.tenant` | string | `""` | Tenant whose database every step runs on (`--tenant`). Required in multi-tenant mode, refused in single-tenant mode. |
| `ledger.partition.convert.cut` | string | `""` | Cut of the range, a quoted UTC midnight in RFC 3339 (`--cut`), passed to `prepare` only. Empty takes the runner's default. |
| `ledger.partition.convert.freeBytes` | int | `nil` | Free disk of the database volume, in bytes (`--free-bytes`), passed to `prepare` only. Empty leaves the flag out. |
| `ledger.partition.convert.allowUnidentifiedSessions` | bool | `false` | Pass `--allow-unidentified-sessions` to `prepare` and `swap` |
| `ledger.partition.convert.allowEnsureNotSeen` | bool | `false` | Pass `--allow-ensure-not-seen` to `prepare` |
| `ledger.partition.convert.allowOldPending` | bool | `false` | Pass `--allow-old-pending` to `swap` |
| `ledger.partition.convert.swapLockWait` | string | `""` | Lock wait of one swap attempt, a Go duration (`--swap-lock-wait`), passed to `swap` only. Empty takes the runner's default. |
| `ledger.partition.convert.swapExecution` | string | `""` | Execution limit of one swap attempt, a Go duration (`--swap-execution`), passed to `swap` only. Empty takes the runner's default. |
| `ledger.partition.convert.activeDeadlineSeconds` | int | `nil` | Hard timeout for one step, in seconds. Empty sets no deadline (a deadline that cuts a key build loses it). |
| `ledger.partition.convert.ttlSecondsAfterFinished` | int | `2592000` | How long a finished convert Job and its log are kept (30 days) |
| `ledger.partition.convertIntention.enabled` | bool | `false` | Ledger only. Render four suspended CronJobs, `<fullname>-partition-convert-intention-<step>` for `check`, `run`, `status` and `abort`, that move a populated `transaction_intention` to the partitioned layout (ledger tags from the 4.8.0 line, `4.8.0-beta.1` on; `4.7.0` and its release candidates have no convert-intention command). They never run by themselves: start a step with `kubectl create job --from=cronjob/<fullname>-partition-convert-intention-<step> <job-name> -n <namespace>`. Turn it on only while a conversion is open. |
| `ledger.partition.convertIntention.tenant` | string | `""` | Tenant whose database every step runs on (`--tenant`). Required in multi-tenant mode, refused in single-tenant mode. |
| `ledger.partition.convertIntention.freeBytes` | int | `nil` | Free disk of the database volume, in bytes (`--free-bytes`), passed to `check` and `run` only. Empty leaves the flag out. |
| `ledger.partition.convertIntention.activeDeadlineSeconds` | int | `nil` | Hard timeout for one step, in seconds. Empty sets no deadline (a deadline that cuts the key build loses it). |
| `ledger.partition.convertIntention.ttlSecondsAfterFinished` | int | `2592000` | How long a finished convert-intention Job and its log are kept (30 days) |
| `ledger.partition.archive.enabled` | bool | `false` | Ledger only. Render `<fullname>-partition-archive`, an hourly CronJob (`concurrencyPolicy: Forbid`) that runs `partition archive` (ledger tags >= 4.5.0-beta.51, the first that writes archive format 3). It takes the maintenance login when `maintenance.existingSecret` is set, else the application login. It gets the transaction and Fees MongoDB passwords the API gets. The bucket, `ARCHIVE_STORE_*`, is deliberately not a key here: set it in `ledger.extraEnvVars`, which lands in the ledger ConfigMap the API and this Job both read. The archive pod sets `fsGroup` (and `fsGroupChangePolicy: OnRootMismatch`) from the container group, else its user, unless `ledger.podSecurityContext` sets them, so the `TMPDIR` volume is writable. |
| `ledger.partition.archive.schedule` | string | `"17 * * * *"` | Cron schedule of the archive run |
| `ledger.partition.archive.before` | string | `""` | Keep every unit ending after this instant, RFC 3339 (`--before`). Empty leaves the flag out. |
| `ledger.partition.archive.tenant` | string | `""` | Tenant to archive (`--tenant`), multi-tenant only. Empty archives every tenant. |
| `ledger.partition.archive.activeDeadlineSeconds` | int | `21600` | Hard timeout for one run, in seconds (6 h). Without it a stalled run holds the Job and every later run is skipped; size it above the export of the largest unit, or that export restarts at every kill. |
| `ledger.partition.archive.goMemLimit` | string | `"1260MiB"` | `GOMEMLIMIT` of the runner |
| `ledger.partition.archive.resources` | object | `{"requests":{"memory":"1260Mi"}}` | Resources of the archive runner; replaces `ledger.partition.resources` for this Job. No memory limit by default. |
| `ledger.partition.archive.tmp.size` | string | `""` | Size of the `TMPDIR` volume, mounted at `/scratch` from a generic ephemeral volume (`ReadWriteOnce`). Required when `enabled`: size it from "Runner sizing for operators" in the archive report. Temp files are unlinked at creation, so an `ephemeral-storage` limit cannot bound them. |
| `ledger.partition.archive.tmp.storageClassName` | string | `""` | Storage class of the `TMPDIR` volume. Empty takes the cluster default. |
| `ledger.partition.archive.storeCredentials.existingSecret` | string | `""` | Existing Secret with static bucket keys, mounted in this Job only. Empty uses the ledger service account (IRSA, its token is mounted in this Job) or the rest of the AWS default chain. |
| `ledger.partition.archive.storeCredentials.accessKeyIdKey` | string | `"AWS_ACCESS_KEY_ID"` | Key of the access key id in `existingSecret`, mounted as `AWS_ACCESS_KEY_ID` |
| `ledger.partition.archive.storeCredentials.secretAccessKeyKey` | string | `"AWS_SECRET_ACCESS_KEY"` | Key of the secret access key in `existingSecret`, mounted as `AWS_SECRET_ACCESS_KEY` |
| `ledger.partition.archiveFloor.enabled` | bool | `false` | Ledger only. Render two suspended CronJobs, `<fullname>-partition-archive-floor-<step>` for `plan` and `status`, that record and show the floor plan of a converted database (ledger tags from the 4.8.0 line, `4.8.0-beta.1` on; `4.7.0` and its release candidates have no archive-floor command). They never run by themselves: start a step with `kubectl create job --from=cronjob/<fullname>-partition-archive-floor-<step> <job-name> -n <namespace>`. `plan` gets `ARCHIVE_FLOOR_SLICES_ENABLED=true`; both run as the maintenance login when set, else the application login, with no bucket, MongoDB, service account or `TMPDIR` volume. It also sets `ARCHIVE_FLOOR_SLICES_ENABLED=true` in the chart's archive CronJob; an archive CronJob of your own must carry that key itself. |
| `ledger.partition.archiveFloor.tenant` | string | `""` | Tenant whose database both steps run on (`--tenant`). Required in multi-tenant mode, refused in single-tenant mode. |
| `ledger.partition.archiveFloor.freeBytes` | int | `nil` | Free disk of the database volume, in bytes (`--free-bytes`), passed to `plan` only. Empty leaves the flag out, and `plan` refuses with `disk_not_declared`. |
| `ledger.partition.archiveFloor.maxRows` | int | `nil` | Estimated rows of one slice, transactions and operations together (`--max-rows`), passed to `plan` only; at most `96000000`. Empty takes the runner's default. |
| `ledger.partition.archiveFloor.slicesPerPass` | int | `nil` | `ARCHIVE_FLOOR_SLICES_PER_PASS` of the chart's archive CronJob: slices one pass takes to `verified`, and units it takes to `done`, per database; `0` sets no cap. Empty takes the runner's default. |
| `ledger.partition.archiveFloor.reverifyDownload` | bool | `false` | Set `ARCHIVE_FLOOR_REVERIFY_DOWNLOAD=true` in the chart's archive CronJob, for a store that keeps no `sha256` label: each slice with an unlabeled object is verified once by download before the publication. |
| `ledger.partition.archiveFloor.activeDeadlineSeconds` | int | `nil` | Hard timeout for one step, in seconds. Empty sets no deadline. |
| `ledger.partition.archiveFloor.ttlSecondsAfterFinished` | int | `2592000` | How long a finished archive-floor Job and its log are kept (30 days) |
| `ledger.partition.resources.limits` | object | See `values.yaml` | CPU and memory limits for the partition runner |
| `ledger.partition.resources.requests` | object | See `values.yaml` | Minimum CPU and memory requests for the partition runner |
| `ledger.partition.maintenance.existingSecret` | string | `""` | Existing Secret with the history maintenance credential. Mounted in every ledger partition workload (scheduled run, reconcile hook, on-demand build, convert, convert-intention, archive and archive-floor Jobs), never in the application pods. Empty renders nothing and the jobs keep the application login. |
| `ledger.partition.maintenance.serviceApiKeyKey` | string | `"MULTI_TENANT_MAINTENANCE_SERVICE_API_KEY"` | Multi-tenant mode: key of the API key of the Tenant Manager service `<APPLICATION_NAME>-maintenance`, mounted as `MULTI_TENANT_MAINTENANCE_SERVICE_API_KEY`. |
| `ledger.partition.maintenance.userKey` | string | `"DB_TRANSACTION_MAINTENANCE_USER"` | Single-tenant mode: key of the maintenance database user, mounted as `DB_TRANSACTION_MAINTENANCE_USER`. |
| `ledger.partition.maintenance.passwordKey` | string | `"DB_TRANSACTION_MAINTENANCE_PASSWORD"` | Single-tenant mode: key of the maintenance database password, mounted as `DB_TRANSACTION_MAINTENANCE_PASSWORD`. |
| `ledger.imagePullSecrets` | list | `[]` | Secrets for pulling images from a private registry |
| `ledger.nameOverride` | string | `""` | Overrides the default generated name by Helm |
| `ledger.fullnameOverride` | string | `""` | Overrides the full name generated by Helm |
| `ledger.podAnnotations` | object | `{}` | Pod annotations for additional metadata |
| `ledger.securityContext.runAsGroup` | int | `1000` | Defines the group ID for the user running the process inside the container |
| `ledger.securityContext.runAsUser` | int | `1000` | Defines the user ID for the process running inside the container |
| `ledger.securityContext.runAsNonRoot` | bool | `true` | Ensures the process does not run as root |
| `ledger.securityContext.readOnlyRootFilesystem` | bool | `true` | Defines the root filesystem as read-only |
| `ledger.pdb` | object | `{}` | PodDisruptionBudget configuration |
| `ledger.pdb.enabled` | bool | `true` | Enable or disable PodDisruptionBudget |
| `ledger.pdb.annotations` | object | `{}` | Annotations for the PodDisruptionBudget |
| `ledger.service.type` | string | `ClusterIP` | Kubernetes service type |
| `ledger.service.port` | int | `3002` | Port for the HTTP API (all APIs on single port) |
| `ledger.ingress.enabled` | bool | `false` | Enable or disable ingress |
| `ledger.ingress.className` | string | `""` | Ingress class name |
| `ledger.ingress.annotations` | object | `{}` | Additional ingress annotations |
| `ledger.ingress.tls` | list | `[]` | TLS configuration for ingress |
| `ledger.resources.limits` | object | See `values.yaml` | CPU and memory limits for pods |
| `ledger.resources.requests` | object | See `values.yaml` | Minimum CPU and memory requests |
| `ledger.autoscaling.enabled` | bool | `true` | Enable or disable horizontal pod autoscaling |
| `ledger.autoscaling.minReplicas` | int | `2` | Minimum number of replicas |
| `ledger.autoscaling.maxReplicas` | int | `9` | Maximum number of replicas |
| `ledger.autoscaling.targetCPUUtilizationPercentage` | int | `80` | Target CPU utilization percentage for autoscaling |
| `ledger.spread` | object | `{}` | Per-component override of `global.scheduling.spread` (fields: enabled, hostname, zone, maxSkew, minDomains, nodeTaintsPolicy); each field set here wins over the global one. |
| `ledger.topologySpreadConstraints` | list | `[]` | Raw Kubernetes topologySpreadConstraints. Non-empty replaces the spread preset entirely; an entry without `labelSelector` gets the component's selector labels. |
| `ledger.nodeSelector` | object | `{}` | Node selector for scheduling pods on specific nodes |
| `ledger.tolerations` | array | `[]` | Tolerations for scheduling on tainted nodes |
| `ledger.affinity` | object | `{}` | Affinity rules for pod scheduling |
| `ledger.datastores` | object | `templates/ledger/configmap.yaml` | Dedicated datastore masks for this component (override global.datastores). Sub-keys: postgresOnboarding / postgresTransaction / mongoOnboarding / mongoTransaction / mongoCrm / mongoFees / redis / broker (host/port/user/replicaHost). The Postgres `ssl` field is read from the generic `postgres` key (`postgres.ssl`), not from `postgresOnboarding`/`postgresTransaction`: those keys' `ssl` is ignored. |
| `ledger.configmap` | object | `{}` | Escape hatch: any native env var (e.g. DB_ONBOARDING_MAX_OPEN_CONNS) overrides the template default. |
| `ledger.useExistingSecret` | bool | `false` | Existing secrets name |
| `ledger.licenseFile.existingSecret` | string | `""` | Existing Secret with a signed licence file (key `license`), mounted as a directory at /etc/lerian/license; `ledger.secrets.LICENSE_KEY` is then not required. Needs an image on lib-license-go v5. |
| `ledger.extraEnvVars` | object | `{}` | Extra environment variables |
| `ledger.secrets` | object | `templates/ledger/secrets.yaml` | Secrets for storing sensitive data |
| `ledger.secrets.DB_ONBOARDING_PASSWORD` | string | `""` | Onboarding module passwords. DB_ONBOARDING_PASSWORD / DB_ONBOARDING_REPLICA_PASSWORD are single-sourced from the Bitnami postgresql subchart Secret (key `password`, replicas included) and MONGO_ONBOARDING_PASSWORD from the mongodb subchart Secret (key `mongodb-root-password`). Only set these for an EXTERNAL backend (subchart disabled / .external=true) without an existingSecret override. |
| `ledger.secrets.DB_TRANSACTION_PASSWORD` | string | `""` | Transaction module passwords (same single-source rule as onboarding; both DB_* authenticate as role `midaz`, both MONGO_* as the mongo root user). |
| `ledger.secrets.MONGO_CRM_PASSWORD` | string | `""` | CRM and Fees module passwords. The unified ledger binary (midaz v4) opens these Mongo databases in-process; same single-source rule as the modules above. Rendered into the ledger Secret, never the ConfigMap. |
| `ledger.secrets.LCRYPTO_HASH_SECRET_KEY` | string | `""` | CRM holder-field crypto (lib-crypto). Operator-provided key material protecting PII at rest. Required when the ledger serves CRM and KMS_VENDOR is unset or "none" (legacy mode, local symmetric keys). |
| `ledger.secrets.KMS_VAULT_SECRET_ID` | string | `""` | Vault AppRole SecretID, the credential half of the KMS auth pair. Only set when ledger.configmap.KMS_VENDOR="hashicorp-vault" (envelope encryption). The RoleID counterpart is not secret and stays in the ConfigMap. |
| `ledger.secrets.LICENSE_KEY` | string | `""` | Product license key. Required unless `ledger.licenseFile.existingSecret` is set. |
| `ledger.secrets.REDIS_PASSWORD` | string | `""` | Shared passwords. REDIS_PASSWORD is single-sourced from the Bitnami valkey subchart Secret (key `valkey-password`); only set it for an EXTERNAL Valkey/Redis without an existingSecret override. RABBITMQ_* are operator-provided; the bundled RabbitMQ gives them to its `transaction` and `consumer` users. |
| `ledger.secrets.SD_TOKEN` | string | `""` | Service discovery (lib-service-discovery) Consul ACL token. Operator-provided; only set when the Consul server enforces ACLs. Rendered into the ledger Secret. |
| `ledger.secrets.STREAMING_SASL_PASSWORD` | string | `""` | Streaming (lib-streaming) SASL/TLS material. Operator-provided; only set when the streaming backend uses SASL auth and/or a private TLS CA. When set, they are rendered into the ledger Secret (never the ConfigMap). |
| `ledger.serviceAccount.create` | bool | `true` | Specifies whether a ServiceAccount should be created |
| `ledger.serviceAccount.annotations` | object | `{}` | Annotations for the ServiceAccount |
| `ledger.serviceAccount.name` | string | ``midaz-ledger.fullname`` | Name of the service account |
| `ledger.aws.rolesAnywhere.enabled` | bool | `false` | Enable the aws-signing-helper sidecar on the ledger (IAM Roles Anywhere, for clusters without IRSA). Keep false on EKS and use `ledger.serviceAccount.annotations` instead. |
| `ledger.aws.rolesAnywhere.trustAnchorArn` | string | `""` | Roles Anywhere trust anchor ARN. Required when enabled. |
| `ledger.aws.rolesAnywhere.profileArn` | string | `""` | Roles Anywhere profile ARN. Required when enabled. |
| `ledger.aws.rolesAnywhere.roleArn` | string | `""` | IAM role ARN the sidecar assumes. Required when enabled. |
| `ledger.aws.rolesAnywhere.region` | string | `"us-east-2"` | Region the credentials are minted in. |
| `ledger.aws.rolesAnywhere.sessionDuration` | int | `3600` | Credential lifetime in seconds; the helper refreshes before expiry. |
| `ledger.aws.rolesAnywhere.certificateSecretName` | string | ``<midaz-ledger.fullname>-iam-tls`` | Secret holding the client certificate (`tls.crt` / `tls.key`). Not created by this chart. |
| `ledger.aws.rolesAnywhere.sidecar.image.repository` | string | `"public.ecr.aws/rolesanywhere/credential-helper"` | Sidecar image repository. |
| `ledger.aws.rolesAnywhere.sidecar.image.tag` | string | `"latest-amd64"` | Sidecar image tag. Floating and amd64-only; pin a digest for production. |
| `ledger.aws.rolesAnywhere.sidecar.port` | int | `9911` | Loopback port the IMDS shim listens on. |
| `crm.readinessProbe` | object | `{}` | Readiness probe configuration. All fields override chart defaults. |
| `crm.livenessProbe` | object | `{}` | Liveness probe configuration. All fields override chart defaults. |
| `crm.name` | string | `crm` | Service name |
| `crm.enabled` | bool | `false` | Enable or disable the CRM service |
| `crm.replicaCount` | int | `1` | Number of replicas for the CRM service |
| `crm.revisionHistoryLimit` | int | `10` | Number of old ReplicaSets to retain for deployment rollback |
| `crm.image.repository` | string | `lerianstudio/midaz-crm` | Repository for the CRM service container image |
| `crm.image.pullPolicy` | string | `Always` | Image pull policy |
| `crm.image.tag` | string | See `values.yaml` | Image tag used for deployment |
| `crm.imagePullSecrets` | list | `[]` | Secrets for pulling images from a private registry |
| `crm.nameOverride` | string | `""` | Overrides the default generated name by Helm |
| `crm.fullnameOverride` | string | `""` | Overrides the full name generated by Helm |
| `crm.podAnnotations` | object | `{}` | Pod annotations for additional metadata |
| `crm.securityContext.runAsGroup` | int | `1000` | Defines the group ID for the user running the process inside the container |
| `crm.securityContext.runAsUser` | int | `1000` | Defines the user ID for the process running inside the container |
| `crm.securityContext.runAsNonRoot` | bool | `true` | Ensures the process does not run as root |
| `crm.securityContext.readOnlyRootFilesystem` | bool | `true` | Defines the root filesystem as read-only |
| `crm.pdb` | string | `{}` | PodDisruptionBudget configuration |
| `crm.pdb.enabled` | bool | `true` | Enable or disable PodDisruptionBudget |
| `crm.pdb.maxUnavailable` | int | `1` | Maximum number of unavailable pods; ignored when minAvailable is set. |
| `crm.pdb.annotations` | object | `{}` | Annotations for the PodDisruptionBudget |
| `crm.deploymentUpdate` | string | `{}` | Deployment update strategy |
| `crm.deploymentUpdate.type` | string | `RollingUpdate` | Type of deployment strategy |
| `crm.deploymentUpdate.maxSurge` | int | `1` | Maximum number of pods that can be created over the desired number of pods |
| `crm.deploymentUpdate.maxUnavailable` | int | `0` | Maximum number of pods that can be unavailable during the update |
| `crm.service.type` | string | `ClusterIP` | Kubernetes service type |
| `crm.service.port` | int | `4003` | Service port |
| `crm.ingress.enabled` | bool | `false` | Enable or disable ingress |
| `crm.ingress.className` | string | `""` | Ingress class name |
| `crm.ingress.annotations` | object | `{}` | Additional ingress annotations |
| `crm.ingress.tls` | list | `[]` | TLS configuration for ingress |
| `crm.resources.limits` | object | See `values.yaml` | CPU and memory limits for pods |
| `crm.resources.requests` | object | See `values.yaml` | Minimum CPU and memory requests |
| `crm.autoscaling.enabled` | bool | `true` | Enable or disable horizontal pod autoscaling |
| `crm.autoscaling.minReplicas` | int | `1` | Minimum number of replicas |
| `crm.autoscaling.maxReplicas` | int | `3` | Maximum number of replicas |
| `crm.autoscaling.targetCPUUtilizationPercentage` | int | `80` | Target CPU utilization percentage for autoscaling |
| `crm.spread` | object | `{}` | Per-component override of `global.scheduling.spread` (fields: enabled, hostname, zone, maxSkew, minDomains, nodeTaintsPolicy); each field set here wins over the global one. |
| `crm.topologySpreadConstraints` | list | `[]` | Raw Kubernetes topologySpreadConstraints. Non-empty replaces the spread preset entirely; an entry without `labelSelector` gets the component's selector labels. |
| `crm.nodeSelector` | object | `{}` | Node selector for scheduling pods on specific nodes |
| `crm.tolerations` | array | `[]` | Tolerations for scheduling on tainted nodes |
| `crm.affinity` | object | `{}` | Affinity rules for pod scheduling |
| `crm.datastores` | object | `templates/crm/configmap.yaml` | Dedicated datastore mask (override global.datastores). Sub-key: mongo (host/port/user). |
| `crm.configmap` | object | `{}` | Escape hatch: any native env var overrides the template default. |
| `crm.extraEnvVars` | object | `{}` | Extra environment variables |
| `crm.secrets` | string | `templates/crm/secrets.yaml` | Secrets for storing sensitive data |
| `crm.secrets.LCRYPTO_HASH_SECRET_KEY` | string | `""` | App crypto material (operator-provided, external boundary). |
| `crm.secrets.MONGO_PASSWORD` | string | `""` | MONGO_PASSWORD is single-sourced from the Bitnami mongodb subchart Secret (key `mongodb-root-password`); only set it for an EXTERNAL MongoDB (subchart disabled / .external=true) without an existingSecret override. |
| `crm.secrets.SD_TOKEN` | string | `""` | Service discovery (lib-service-discovery) Consul ACL token. Operator-provided; only set when the Consul server enforces ACLs. Rendered into the CRM Secret. |
| `crm.secrets.STREAMING_SASL_PASSWORD` | string | `""` | Streaming (lib-streaming) SASL/TLS material. Operator-provided; only set when the streaming backend uses SASL auth and/or a private TLS CA. When set, they are rendered into the CRM Secret (never the ConfigMap). |
| `crm.useExistingSecret` | bool | `false` | Existing secrets name |
| `tracer.name` | string | `tracer` | Service name |
| `tracer.enabled` | bool | `false` | Enable or disable the Tracer service (disabled by default; opt-in per env) |
| `tracer.health.stack` | string | `go` | Runtime stack for the health preset; probes, `HEALTH_PORT` 8099, drain, grace, strategy and PDB come from it (image tag `4.5.0-beta.94` or later) |
| `tracer.replicaCount` | int | `1` | Number of replicas for the Tracer service |
| `tracer.revisionHistoryLimit` | int | `10` | Number of old ReplicaSets to retain for deployment rollback |
| `tracer.image.repository` | string | `lerianstudio/midaz-tracer` | Repository for the Tracer service container image. In midaz v4 tracer ships from the monorepo (`components/tracer`) and the release pipeline publishes it as `midaz-tracer`; the standalone `lerianstudio/tracer` 1.x image predates the configuration contract this chart renders. |
| `tracer.image.pullPolicy` | string | `Always` | Image pull policy |
| `tracer.image.tag` | string | `4.4.0` | Image tag used for deployment. A tag from `4.5.0-beta.94` on turns on the health preset; a lower tag keeps the 4.4 probes and ports |
| `tracer.migrations` | object | `{}` | Dedicated migration runner (`midaz-tracer-migrations`, built FROM migrate/migrate). The v4 tracer no longer migrates at startup: it boots against an already-migrated schema, so this Job has to apply it. |
| `tracer.migrations.enabled` | bool | `true` | Enable or disable the tracer migration Job |
| `tracer.migrations.image.repository` | string | `lerianstudio/midaz-tracer-migrations` | Repository for the tracer migration-runner image |
| `tracer.migrations.image.pullPolicy` | string | `IfNotPresent` | Image pull policy |
| `tracer.migrations.image.tag` | string | `""` | Migration image tag. Empty tracks `tracer.image.tag` so the schema and the binary reading it cannot drift. |
| `tracer.migrations.annotations` | object | `{}` | Extra Job annotations. The Job is an Argo CD Sync hook by default because the bundled PostgreSQL Secret it reads is only created during Sync; against a pre-provisioned database, set `argocd.argoproj.io/hook: PreSync` here to order it ahead of the Deployment. |
| `tracer.migrations.deploymentSyncWave` | string | `"1"` | Argo CD sync wave stamped on the tracer Deployment while this Job renders, so the Deployment is applied only once the Job reports Complete (the Job itself stays in the default wave, with the bundled PostgreSQL Secret it reads). Set to "" to drop the annotation and let both apply together. Ignored by plain `helm install`. |
| `tracer.migrations.backoffLimit` | int | `6` | Retries before the Job is marked failed (also absorbs a database that is reachable but not yet provisioned by the bootstrap Job) |
| `tracer.migrations.activeDeadlineSeconds` | int | `600` | Hard timeout for the whole Job: every pending migration of the tracer database, and the wait for PostgreSQL. An index build on a large `transaction_validations` table can outlast it, and plain Helm stops waiting at `--timeout` (5 minutes by default). A build cut short leaves an invalid index and a dirty version. On a large database, pre-build the pending concurrent indexes before the upgrade (Midaz migrations guide, "Upgrading a large database"), or raise this value together with `--timeout`. |
| `tracer.migrations.ttlSecondsAfterFinished` | int | `259200` | How long the finished Job is kept for inspection |
| `tracer.migrations.waitForPostgres` | object | `{}` | Wait for the PostgreSQL endpoint before running migrate |
| `tracer.migrations.waitForPostgres.enabled` | bool | `true` | Enable or disable the wait-for-postgres init container |
| `tracer.migrations.waitForPostgres.image.repository` | string | `busybox` | Repository for the wait-for-postgres init container image |
| `tracer.migrations.waitForPostgres.image.tag` | string | `"1.37"` | Image tag for the wait-for-postgres init container image |
| `tracer.migrations.resources.limits` | object | See `values.yaml` | CPU and memory limits for the migration Job |
| `tracer.migrations.resources.requests` | object | See `values.yaml` | Minimum CPU and memory requests for the migration Job |
| `tracer.partition` | object | `{}` | Partition runner (`/partition`, shipped in the Tracer image). A CronJob runs `partition ensure --reconcile-indexes` on its schedule, daily by default: it creates the time partitions of the validation record ahead of the clock and reports their health through its exit code (0 healthy or unpartitioned, 1 needs attention, 2 invalid configuration). In multi-tenant mode it visits every active tenant. Takes the keys and defaults of `ledger.partition`. |
| `tracer.partition.enabled` | bool | `nil` | Run the scheduled runner. Unset (the default) means auto: on for tracer tags >= 4.6.0-beta.30 (`4.6.0-beta.30` is the first Tracer tag with the `/partition` command), off below that and for non-SemVer tags. Set true or false to override. |
| `tracer.partition.schedule` | string | `"0 6 * * *"` | Cron schedule of the `partition ensure` run, read in `timeZone`. The default, 06:00 in that zone, stays clear of the early-morning backup and maintenance windows managed PostgreSQL services often default to; pick a time outside your database's own windows. |
| `tracer.partition.timeZone` | string | `""` | IANA time zone for `schedule` (e.g. "America/Sao_Paulo"). Empty uses the time zone of the kube-controller-manager, UTC on most managed clusters; set it to pin the schedule to a zone. |
| `tracer.partition.activeDeadlineSeconds` | int | `1800` | Hard timeout for one run, in seconds |
| `tracer.partition.maxBuildBytes` | int | `12884901888` | Largest relation, in bytes (the table, or one partition), whose index build the scheduled `ensure --reconcile-indexes` run starts, rendered as `PARTITION_INDEX_BUILD_MAX_BYTES`. A larger one is not started: the entry stays `pending` with detail `build_deferred` and the run exits 1 until the index exists. `0` sets no limit. Default 12 GiB. Read by tracer images 4.7.0 and later; older images ignore it. |
| `tracer.partition.buildWindowSeconds` | int | `600` | Seconds, from the start of the scheduled run, during which it starts index builds, rendered as `PARTITION_INDEX_BUILD_WINDOW_SECONDS`; a build due later is deferred. `0` sets no window. Images 4.7.0 and later. |
| `tracer.partition.reconcile.enabled` | bool | `true` | Run `partition reconcile-indexes` as a hook Job after the migration Job. It exits 0 on an empty registry, an unpartitioned table or a database without the partition support migration, so an older schema does not fail it; a startup error (licence gateway included) still does. |
| `tracer.partition.reconcile.syncWave` | string | `"1"` | Argo CD sync wave of the reconcile Job (after the migration Job's default wave 0). On plain Helm it runs post-install and post-upgrade, ordered by hook weight "10". |
| `tracer.partition.reconcile.activeDeadlineSeconds` | int | `1800` | Hard timeout for the reconcile Job, in seconds (a concurrent index build on a large partition can take a while) |
| `tracer.partition.reconcile.ttlSecondsAfterFinished` | int | `259200` | How long a reconcile Job that stays after finishing, a failed one, is kept for inspection; a successful hook Job is deleted at once |
| `tracer.partition.reconcile.maxBuildBytes` | int | `2147483648` | Largest relation, in bytes, whose index build the reconcile hook starts. A larger one stays `pending` (`build_deferred`) and the hook still exits 0, leaving it to the scheduled run or to `partition.build`. `0` sets no limit. Default 2 GiB. Raise it together with `reconcile.activeDeadlineSeconds` (and Helm `--timeout`) to keep building a larger table in the hook. Images 4.7.0 and later. |
| `tracer.partition.reconcile.buildWindowSeconds` | int | `60` | Seconds, from the start of the reconcile hook, during which it starts index builds. `0` sets no window. Images 4.7.0 and later. |
| `tracer.partition.build.enabled` | bool | `false` | Render `<fullname>-partition-build`, a suspended CronJob that runs `partition reconcile-indexes` with both build bounds at `0` (no limit, no window), for an index the bounded runs deferred. It never runs by itself: start it with `kubectl create job --from=cronjob/<name> <job-name> -n <namespace>`, then set this back to false. |
| `tracer.partition.build.activeDeadlineSeconds` | int | `nil` | Hard timeout for the on-demand build, in seconds. Empty sets no deadline. |
| `tracer.partition.build.ttlSecondsAfterFinished` | int | `259200` | How long a finished on-demand build Job is kept for inspection |
| `tracer.partition.resources.limits` | object | See `values.yaml` | CPU and memory limits for the partition runner |
| `tracer.partition.resources.requests` | object | See `values.yaml` | Minimum CPU and memory requests for the partition runner |
| `tracer.partition.maintenance.existingSecret` | string | `""` | Existing Secret with the history maintenance credential. Mounted only in the partition workloads (scheduled run, reconcile hook, on-demand build), never in the application pods. Empty renders nothing and the jobs keep the application login. |
| `tracer.partition.maintenance.serviceApiKeyKey` | string | `"MULTI_TENANT_MAINTENANCE_SERVICE_API_KEY"` | Multi-tenant mode: key of the API key of the Tenant Manager service `<APPLICATION_NAME>-maintenance`, mounted as `MULTI_TENANT_MAINTENANCE_SERVICE_API_KEY`. |
| `tracer.partition.maintenance.userKey` | string | `"DB_MAINTENANCE_USER"` | Single-tenant mode: key of the maintenance database user, mounted as `DB_MAINTENANCE_USER`. |
| `tracer.partition.maintenance.passwordKey` | string | `"DB_MAINTENANCE_PASSWORD"` | Single-tenant mode: key of the maintenance database password, mounted as `DB_MAINTENANCE_PASSWORD`. |
| `tracer.imagePullSecrets` | list | `[]` | Secrets for pulling images from a private registry |
| `tracer.nameOverride` | string | `""` | Overrides the default generated name by Helm |
| `tracer.fullnameOverride` | string | `""` | Overrides the full name generated by Helm |
| `tracer.podAnnotations` | object | `{}` | Pod annotations for additional metadata |
| `tracer.securityContext.runAsGroup` | int | `1000` | Defines the group ID for the user running the process inside the container |
| `tracer.securityContext.runAsUser` | int | `1000` | Defines the user ID for the process running inside the container |
| `tracer.securityContext.runAsNonRoot` | bool | `true` | Ensures the process does not run as root |
| `tracer.securityContext.readOnlyRootFilesystem` | bool | `true` | Defines the root filesystem as read-only |
| `tracer.pdb` | object | `{}` | PodDisruptionBudget configuration |
| `tracer.pdb.enabled` | bool | `true` | Enable or disable PodDisruptionBudget |
| `tracer.pdb.annotations` | object | `{}` | Annotations for the PodDisruptionBudget |
| `tracer.service.type` | string | `ClusterIP` | Kubernetes service type |
| `tracer.service.port` | int | `4020` | Service port (HTTP API) |
| `tracer.service.grpcPort` | int | `4021` | gRPC reservation seam port, always published on the container and Service. The tracer always listens on gRPC (":4021" when TRACER_GRPC_PORT is unset). When `tracer.configmap.TRACER_GRPC_PORT` is set, its numeric tail takes precedence over this value. |
| `tracer.ingress.enabled` | bool | `false` | Enable or disable ingress |
| `tracer.ingress.className` | string | `""` | Ingress class name |
| `tracer.ingress.annotations` | object | `{}` | Additional ingress annotations |
| `tracer.ingress.tls` | list | `[]` | TLS configuration for ingress |
| `tracer.resources.limits` | object | See `values.yaml` | CPU and memory limits for pods |
| `tracer.resources.requests` | object | See `values.yaml` | Minimum CPU and memory requests |
| `tracer.autoscaling.enabled` | bool | `true` | Enable or disable horizontal pod autoscaling |
| `tracer.autoscaling.minReplicas` | int | `1` | Minimum number of replicas |
| `tracer.autoscaling.maxReplicas` | int | `5` | Maximum number of replicas |
| `tracer.autoscaling.targetCPUUtilizationPercentage` | int | `80` | Target CPU utilization percentage for autoscaling |
| `tracer.spread` | object | `{}` | Per-component override of `global.scheduling.spread` (fields: enabled, hostname, zone, maxSkew, minDomains, nodeTaintsPolicy); each field set here wins over the global one. |
| `tracer.topologySpreadConstraints` | list | `[]` | Raw Kubernetes topologySpreadConstraints. Non-empty replaces the spread preset entirely; an entry without `labelSelector` gets the component's selector labels. |
| `tracer.nodeSelector` | object | `{}` | Node selector for scheduling pods on specific nodes |
| `tracer.tolerations` | array | `[]` | Tolerations for scheduling on tainted nodes |
| `tracer.affinity` | object | `{}` | Affinity rules for pod scheduling |
| `tracer.datastores` | object | `templates/tracer/configmap.yaml` | Dedicated datastore mask (override global.datastores). Sub-key: postgres (host/port/user/ssl). |
| `tracer.configmap` | object | `{}` | Escape hatch: any native env var overrides the template default. |
| `tracer.licenseFile.existingSecret` | string | `""` | Existing Secret with a signed licence file (key `license`), mounted as a directory at /etc/lerian/license; `tracer.secrets.LICENSE_KEY` is then not required. Needs an image on lib-license-go v5. |
| `tracer.extraEnvVars` | object | `{}` | Extra environment variables |
| `tracer.secrets` | object | `templates/tracer/secrets.yaml` | Secrets for storing sensitive data |
| `tracer.secrets.DB_PASSWORD` | string | `""` | PostgreSQL password. Single-sourced from the Bitnami postgresql subchart Secret (key `password`) when internal; only set for an EXTERNAL PostgreSQL (subchart disabled / .external=true) without an existingSecret override. |
| `tracer.secrets.API_KEY` | string | `""` | API Key value (read by the app as $API_KEY when API_KEY_ENABLED=true). |
| `tracer.secrets.LICENSE_KEY` | string | `""` | Product license key. Required unless `tracer.licenseFile.existingSecret` is set. |
| `tracer.secrets.SD_TOKEN` | string | `""` | Service discovery (lib-service-discovery) Consul ACL token. Operator-provided; only set when the Consul server enforces ACLs. Emitted into the tracer Secret only when set. |
| `otel-collector-lerian` | object | `{}` | OTEL exporter configuration for midaz services. When enabled, HOST_IP, POD_IP, OTEL_EXPORTER_OTLP_ENDPOINT and OTEL_RESOURCE_ATTRIBUTES are injected into the `ledger`, `crm` and `tracer` deployments. Port is fixed at 4317. If you need a different collector endpoint, leave enabled=false and configure OTEL env vars directly in the application configmap (ledger.configmap / crm.configmap). |
| `otel-collector-lerian.enabled` | bool | `true` | Inject OTEL env vars into the midaz ledger, crm and tracer deployments |
