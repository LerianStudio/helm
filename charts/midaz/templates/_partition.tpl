{{/* Partition runner helpers. The midaz.partition* defines take (dict "context" . "product" "ledger"|"tracer"). */}}

{{/* Explicit settings win; auto enables inside the product's range; every image in it ships the runner. */}}
{{- define "midaz.partitionEnabled" -}}
{{- $p := index .context.Values .product | default dict -}}
{{- $enabled := dig "partition" "enabled" nil $p -}}
{{- if kindIs "invalid" $enabled -}}
{{- $tag := $p.image.tag | default .context.Chart.AppVersion | toString | trimPrefix "v" -}}
{{- /* Same anchored SemVer 2.0.0 guard as midaz.tagIsV4: semverCompare aborts the
       render on a malformed version instead of resolving to "off". */ -}}
{{- if regexMatch "^[0-9]+\\.[0-9]+\\.[0-9]+(-[0-9A-Za-z-]+(\\.[0-9A-Za-z-]+)*)?(\\+[0-9A-Za-z-]+(\\.[0-9A-Za-z-]+)*)?$" $tag -}}
{{- if semverCompare (index (dict "ledger" ">=4.5.0-beta.1" "tracer" ">=4.6.0-beta.30") .product) $tag -}}true{{- end -}}
{{- end -}}
{{- else if eq (toString $enabled) "true" -}}
true
{{- end -}}
{{- end -}}

{{/* The convert verb ships from 4.7.0-beta.77, the first ledger tag with every `/partition convert` step;
     4.7.0-rc.1 sorts after it but was cut before the verb and has none. */}}
{{- define "midaz.partitionConvertSupported" -}}
{{- $tag := .Values.ledger.image.tag | default .Chart.AppVersion | toString | trimPrefix "v" -}}
{{- if regexMatch "^[0-9]+\\.[0-9]+\\.[0-9]+(-[0-9A-Za-z-]+(\\.[0-9A-Za-z-]+)*)?(\\+[0-9A-Za-z-]+(\\.[0-9A-Za-z-]+)*)?$" $tag -}}
{{- if semverCompare ">=4.7.0-beta.77, != 4.7.0-rc.1" $tag -}}true{{- end -}}
{{- end -}}
{{- end -}}

{{/* The convert-intention verb ships from 4.7.0-beta.97; 4.7.0-rc.1 to rc.3 sort after it but were cut before it.
     A later 4.7.0 release candidate or the 4.7.0 release carries it only when cut after that beta. */}}
{{- define "midaz.partitionConvertIntentionSupported" -}}
{{- $tag := .Values.ledger.image.tag | default .Chart.AppVersion | toString | trimPrefix "v" -}}
{{- if regexMatch "^[0-9]+\\.[0-9]+\\.[0-9]+(-[0-9A-Za-z-]+(\\.[0-9A-Za-z-]+)*)?(\\+[0-9A-Za-z-]+(\\.[0-9A-Za-z-]+)*)?$" $tag -}}
{{- if semverCompare ">=4.7.0-beta.97, != 4.7.0-rc.1, != 4.7.0-rc.2, != 4.7.0-rc.3" $tag -}}true{{- end -}}
{{- end -}}
{{- end -}}

{{/* The archive-floor verb ships from 4.7.0-beta.140; 4.7.0-rc.1 to rc.3 sort after it but were cut before it.
     A later 4.7.0 release candidate or the 4.7.0 release carries it only when cut after that beta. */}}
{{- define "midaz.partitionArchiveFloorSupported" -}}
{{- $tag := .Values.ledger.image.tag | default .Chart.AppVersion | toString | trimPrefix "v" -}}
{{- if regexMatch "^[0-9]+\\.[0-9]+\\.[0-9]+(-[0-9A-Za-z-]+(\\.[0-9A-Za-z-]+)*)?(\\+[0-9A-Za-z-]+(\\.[0-9A-Za-z-]+)*)?$" $tag -}}
{{- if semverCompare ">=4.7.0-beta.140, != 4.7.0-rc.1, != 4.7.0-rc.2, != 4.7.0-rc.3" $tag -}}true{{- end -}}
{{- end -}}
{{- end -}}

{{/* The archive writes format 3 from 4.5.0-beta.51; earlier tags wrote formats 1 and 2, which later releases never read. */}}
{{- define "midaz.partitionArchiveSupported" -}}
{{- $tag := .Values.ledger.image.tag | default .Chart.AppVersion | toString | trimPrefix "v" -}}
{{- if regexMatch "^[0-9]+\\.[0-9]+\\.[0-9]+(-[0-9A-Za-z-]+(\\.[0-9A-Za-z-]+)*)?(\\+[0-9A-Za-z-]+(\\.[0-9A-Za-z-]+)*)?$" $tag -}}
{{- if semverCompare ">=4.5.0-beta.51" $tag -}}true{{- end -}}
{{- end -}}
{{- end -}}

{{/* Argo CD gates a sync on a resource's health only while a later wave, or a hook in the same wave, is
     still pending: both products' CronJobs go after every hook and Deployment so a Degraded one cannot stop them. */}}
{{- define "midaz.partitionLastWave" -}}
{{- $v := .context.Values -}}
{{- $w := list (dig "migrations" "deploymentSyncWave" "1" ($v.ledger | default dict) | int) (dig "migrations" "deploymentSyncWave" "1" ($v.tracer | default dict) | int) (dig "partition" "reconcile" "syncWave" "1" ($v.ledger | default dict) | int) -}}
{{- if and $v.tracer.enabled (include "midaz.partitionEnabled" (dict "context" .context "product" "tracer")) -}}
{{- $w = append $w (dig "partition" "reconcile" "syncWave" "1" $v.tracer | int) -}}
{{- end -}}
{{- $m := first $w -}}
{{- range $w }}{{ $m = max $m . }}{{ end -}}
{{- add 1 $m -}}
{{- end -}}

{{/* A CronJob name is capped at 52 characters (the controller appends an 11-character suffix to each Job it spawns). */}}
{{- define "midaz.partitionCronJobNameWithSuffix" -}}
{{- $full := include (printf "midaz-%s.fullname" .product) .context -}}
{{- $room := sub 51 (len .suffix) | int -}}
{{- if or (eq .product "ledger") (le (len $full) $room) -}}
{{- printf "%s-%s" ($full | trunc $room | trimSuffix "-") .suffix -}}
{{- else -}}
{{- /* Truncation drops the "-tracer" tail: a hash of the whole name keeps it apart from the ledger's. */ -}}
{{- printf "%s-%s-%s" ($full | trunc (sub $room 9 | int) | trimSuffix "-") (sha256sum $full | trunc 8) .suffix -}}
{{- end -}}
{{- end -}}

{{- define "midaz.partitionCronJobName" -}}
{{- include "midaz.partitionCronJobNameWithSuffix" (dict "context" .context "product" .product "suffix" "partition") -}}
{{- end -}}

{{- define "midaz.partitionBuildCronJobName" -}}
{{- include "midaz.partitionCronJobNameWithSuffix" (dict "context" .context "product" .product "suffix" "partition-build") -}}
{{- end -}}

{{- define "midaz.partitionConvertCronJobName" -}}
{{- include "midaz.partitionCronJobNameWithSuffix" (dict "context" .context "product" .product "suffix" (printf "partition-%s-%s" (.verb | default "convert") .step)) -}}
{{- end -}}

{{/* One index build bound as a quoted integer. */}}
{{- define "midaz.partitionBuildBound" -}}
{{- $v := .value -}}
{{- $kind := kindOf $v -}}
{{- if not (has $kind (list "int" "int64" "float64")) -}}
{{- fail (printf "midaz: %s must be a non-negative integer (0 means no bound), got %v" .path $v) -}}
{{- end -}}
{{- if or (lt (float64 $v) 0.0) (ne (float64 $v) (floor $v)) -}}
{{- fail (printf "midaz: %s must be a non-negative integer (0 means no bound), got %v" .path $v) -}}
{{- end -}}
{{- int64 $v | toString | quote -}}
{{- end -}}

{{/* Pods that can share the database instance: the HPA maximum, else the replica count. The runner's lock table check counts 28 connections per pod. */}}
{{- define "midaz.partitionLockPods" -}}
{{- $p := index .context.Values .product -}}
{{- if dig "autoscaling" "enabled" false $p -}}
{{- dig "autoscaling" "maxReplicas" 1 $p | int | max 1 -}}
{{- else -}}
{{- $p.replicaCount | default 1 | int | max 1 -}}
{{- end -}}
{{- end -}}

{{/* Include the image tag in the immutable reconcile Job name. */}}
{{- define "midaz.partitionReconcileJobName" -}}
{{- $p := index .context.Values .product -}}
{{- include "midaz.migrationsJobName" (dict "base" (include (printf "midaz-%s.fullname" .product) .context) "tag" ($p.image.tag | default .context.Chart.AppVersion | toString) "suffix" "partition-reconcile" "hashBase" (ne .product "ledger")) -}}
{{- end -}}

{{- define "midaz.partitionLicenseHookSecretName" -}}
{{- printf "%s-license-hook" (include (printf "midaz-%s.fullname" .product) .context) -}}
{{- end -}}

{{/* The daily pass retries index reconciliation and never prunes partitions. */}}
{{- define "midaz.partitionCronJob" -}}
{{- $ctx := .context -}}
{{- $partition := (index $ctx.Values .product).partition | default dict -}}
{{- $component := printf "%s-partition" (index $ctx.Values .product).name -}}
{{- $labels := dict "context" $ctx "component" $component "name" $component "fit" true }}
{{- $labelsFn := ternary "midaz.labels" "midaz-tracer.labels" (eq .product "ledger") }}
{{- $podLabelsFn := ternary "midaz.podLabels" "midaz-tracer.podLabels" (eq .product "ledger") }}
apiVersion: batch/v1
kind: CronJob
metadata:
  name: {{ include "midaz.partitionCronJobName" . }}
  labels:
    {{- include $labelsFn $labels | nindent 4 }}
  annotations:
    argocd.argoproj.io/sync-wave: {{ include "midaz.partitionLastWave" . | quote }}
spec:
  schedule: {{ $partition.schedule | default "0 6 * * *" | quote }}
  {{- with $partition.timeZone }}
  timeZone: {{ . | quote }}
  {{- end }}
  concurrencyPolicy: Forbid
  startingDeadlineSeconds: 3600
  successfulJobsHistoryLimit: 3
  failedJobsHistoryLimit: 3
  jobTemplate:
    metadata:
      labels:
        {{- include $labelsFn $labels | nindent 8 }}
    spec:
      backoffLimit: 0
      activeDeadlineSeconds: {{ $partition.activeDeadlineSeconds | default 1800 }}
      template:
        metadata:
          labels:
            {{- include $podLabelsFn $labels | nindent 12 }}
        spec:
          {{- include "midaz.partitionPodSpec" (dict "context" $ctx "product" .product "args" (list "ensure" "--reconcile-indexes") "owner" true "maxBuildBytes" (dig "maxBuildBytes" 12884901888 $partition) "buildWindowSeconds" (dig "buildWindowSeconds" 600 $partition) "boundsPath" (printf "%s.partition" .product)) | nindent 10 }}
{{- end -}}

{{/* Suspended: an operator starts it with kubectl create job --from=cronjob/<name>. */}}
{{- define "midaz.partitionBuildCronJob" -}}
{{- $ctx := .context -}}
{{- $partition := (index $ctx.Values .product).partition | default dict -}}
{{- $build := dig "build" dict $partition -}}
{{- $component := printf "%s-partition-build" (index $ctx.Values .product).name -}}
{{- $labels := dict "context" $ctx "component" $component "name" $component "fit" true }}
{{- $labelsFn := ternary "midaz.labels" "midaz-tracer.labels" (eq .product "ledger") }}
{{- $podLabelsFn := ternary "midaz.podLabels" "midaz-tracer.podLabels" (eq .product "ledger") }}
apiVersion: batch/v1
kind: CronJob
metadata:
  name: {{ include "midaz.partitionBuildCronJobName" . }}
  labels:
    {{- include $labelsFn $labels | nindent 4 }}
  annotations:
    argocd.argoproj.io/sync-wave: {{ include "midaz.partitionLastWave" . | quote }}
spec:
  suspend: true
  schedule: {{ $partition.schedule | default "0 6 * * *" | quote }}
  {{- with $partition.timeZone }}
  timeZone: {{ . | quote }}
  {{- end }}
  concurrencyPolicy: Forbid
  successfulJobsHistoryLimit: 1
  failedJobsHistoryLimit: 1
  jobTemplate:
    metadata:
      labels:
        {{- include $labelsFn $labels | nindent 8 }}
    spec:
      backoffLimit: 0
      {{- with dig "activeDeadlineSeconds" nil $build }}
      activeDeadlineSeconds: {{ . | int64 }}
      {{- end }}
      ttlSecondsAfterFinished: {{ dig "ttlSecondsAfterFinished" 259200 $build | int64 }}
      template:
        metadata:
          labels:
            {{- include $podLabelsFn $labels | nindent 12 }}
        spec:
          {{- include "midaz.partitionPodSpec" (dict "context" $ctx "product" .product "args" (list "reconcile-indexes") "owner" true "maxBuildBytes" 0 "buildWindowSeconds" 0 "boundsPath" (printf "%s.partition.build" .product)) | nindent 10 }}
{{- end -}}

{{/* Suspended, one CronJob per step of a convert verb (`convert`, or `convert-intention` with its values under
     convertIntention): an operator starts a step with kubectl create job --from=cronjob/<name>.
     The runner validates every flag it is given on every step (--cut against the clock), so each step gets only its own. */}}
{{- define "midaz.partitionConvertCronJob" -}}
{{- $ctx := .context -}}
{{- $step := .step -}}
{{- $verb := .verb | default "convert" -}}
{{- $key := ternary "convertIntention" "convert" (eq $verb "convert-intention") -}}
{{- $partition := (index $ctx.Values .product).partition | default dict -}}
{{- $convert := dig $key dict $partition -}}
{{- $component := printf "%s-partition-%s-%s" (index $ctx.Values .product).name $verb $step -}}
{{- $labels := dict "context" $ctx "component" $component "name" $component "fit" true }}
{{- $args := list $verb "--step" $step -}}
{{- with $convert.tenant }}{{ $args = concat $args (list "--tenant" (toString .)) }}{{ end -}}
{{- if eq $verb "convert-intention" -}}
{{- if and (has $step (list "check" "run")) (not (kindIs "invalid" $convert.freeBytes)) }}{{ $args = concat $args (list "--free-bytes" (int64 $convert.freeBytes | toString)) }}{{ end -}}
{{- else -}}
{{- if eq $step "prepare" -}}
{{- with $convert.cut }}{{ $args = concat $args (list "--cut" (toString .)) }}{{ end -}}
{{- if not (kindIs "invalid" $convert.freeBytes) }}{{ $args = concat $args (list "--free-bytes" (int64 $convert.freeBytes | toString)) }}{{ end -}}
{{- end -}}
{{- if and (has $step (list "prepare" "swap")) (eq (toString $convert.allowUnidentifiedSessions) "true") }}{{ $args = append $args "--allow-unidentified-sessions" }}{{ end -}}
{{- if and (eq $step "prepare") (eq (toString $convert.allowEnsureNotSeen) "true") }}{{ $args = append $args "--allow-ensure-not-seen" }}{{ end -}}
{{- if eq $step "swap" -}}
{{- if eq (toString $convert.allowOldPending) "true" }}{{ $args = append $args "--allow-old-pending" }}{{ end -}}
{{- with $convert.swapLockWait }}{{ $args = concat $args (list "--swap-lock-wait" (toString .)) }}{{ end -}}
{{- with $convert.swapExecution }}{{ $args = concat $args (list "--swap-execution" (toString .)) }}{{ end -}}
{{- end -}}
{{- end }}
apiVersion: batch/v1
kind: CronJob
metadata:
  name: {{ include "midaz.partitionConvertCronJobName" (dict "context" $ctx "product" .product "verb" $verb "step" $step) }}
  labels:
    {{- include "midaz.labels" $labels | nindent 4 }}
  annotations:
    argocd.argoproj.io/sync-wave: {{ include "midaz.partitionLastWave" . | quote }}
spec:
  suspend: true
  schedule: {{ $partition.schedule | default "0 6 * * *" | quote }}
  {{- with $partition.timeZone }}
  timeZone: {{ . | quote }}
  {{- end }}
  concurrencyPolicy: Forbid
  {{- /* Jobs from kubectl create job --from carry this CronJob as controller, so these limits
         also prune them: keep them high and let ttlSecondsAfterFinished decide. */}}
  successfulJobsHistoryLimit: 100
  failedJobsHistoryLimit: 100
  jobTemplate:
    metadata:
      labels:
        {{- include "midaz.labels" $labels | nindent 8 }}
    spec:
      backoffLimit: 0
      {{- with dig "activeDeadlineSeconds" nil $convert }}
      activeDeadlineSeconds: {{ . | int64 }}
      {{- end }}
      ttlSecondsAfterFinished: {{ dig "ttlSecondsAfterFinished" 2592000 $convert | int64 }}
      template:
        metadata:
          labels:
            {{- include "midaz.podLabels" $labels | nindent 12 }}
        spec:
          {{- include "midaz.partitionPodSpec" (dict "context" $ctx "product" .product "args" $args "owner" true "extraEnv" (list (dict "name" "PARTITION_CONVERT_ENABLED" "value" "true")) "maxBuildBytes" 0 "buildWindowSeconds" 0 "boundsPath" (printf "%s.partition.%s" .product $key)) | nindent 10 }}
{{- end -}}

{{/* Hourly, never as the owner login. The bucket (ARCHIVE_STORE_*) arrives through the ledger ConfigMap;
     credentials from the ledger service account, or from storeCredentials. TMPDIR spills to a volume of its own. */}}
{{- define "midaz.partitionArchiveCronJob" -}}
{{- $ctx := .context -}}
{{- $p := $ctx.Values.ledger -}}
{{- $archive := dig "partition" "archive" dict $p -}}
{{- $tmp := dig "tmp" dict $archive -}}
{{- $size := required "midaz: ledger.partition.archive.tmp.size is required when ledger.partition.archive.enabled is true: size the runner's TMPDIR volume (\"Runner sizing for operators\" in the Midaz archive report: 1.5 x the peak temp files of the largest unit)" ($tmp.size | default "" | toString) -}}
{{- $component := printf "%s-partition-archive" $p.name -}}
{{- $labels := dict "context" $ctx "component" $component "name" $component "fit" true }}
{{- $args := list "archive" -}}
{{- with $archive.before }}{{ $args = concat $args (list "--before" (toString .)) }}{{ end -}}
{{- with $archive.tenant }}{{ $args = concat $args (list "--tenant" (toString .)) }}{{ end -}}
{{- $env := list (dict "name" "TMPDIR" "value" "/scratch") (dict "name" "GOMEMLIMIT" "value" ($archive.goMemLimit | default "1260MiB" | toString)) -}}
{{- $floor := dig "partition" "archiveFloor" dict $p -}}
{{- if and (eq (toString $floor.enabled) "true") (include "midaz.partitionArchiveFloorSupported" $ctx) -}}
{{- $env = append $env (dict "name" "ARCHIVE_FLOOR_SLICES_ENABLED" "value" "true") -}}
{{- if not (kindIs "invalid" $floor.slicesPerPass) }}{{ $env = append $env (dict "name" "ARCHIVE_FLOOR_SLICES_PER_PASS" "value" (int64 $floor.slicesPerPass | toString)) }}{{ end -}}
{{- if eq (toString $floor.reverifyDownload) "true" }}{{ $env = append $env (dict "name" "ARCHIVE_FLOOR_REVERIFY_DOWNLOAD" "value" "true") }}{{ end -}}
{{- end -}}
{{- $secretName := ternary $p.existingSecretName (include "midaz-ledger.fullname" $ctx) $p.useExistingSecret -}}
{{- $entries := include "midaz-ledger.partitionArchiveMongoEnv" (dict "context" $ctx "secretName" $secretName) | fromYamlArray -}}
{{- $store := dig "storeCredentials" dict $archive -}}
{{- with $store.existingSecret }}
{{- $entries = append $entries (dict "name" "AWS_ACCESS_KEY_ID" "valueFrom" (dict "secretKeyRef" (dict "name" (toString .) "key" ($store.accessKeyIdKey | default "AWS_ACCESS_KEY_ID")))) }}
{{- $entries = append $entries (dict "name" "AWS_SECRET_ACCESS_KEY" "valueFrom" (dict "secretKeyRef" (dict "name" (toString .) "key" ($store.secretAccessKeyKey | default "AWS_SECRET_ACCESS_KEY")))) }}
{{- end }}
{{- $claim := dict "accessModes" (list "ReadWriteOnce") "resources" (dict "requests" (dict "storage" $size)) -}}
{{- with $tmp.storageClassName }}{{ $_ := set $claim "storageClassName" (toString .) }}{{ end -}}
{{- $volumes := list (dict "name" "scratch" "ephemeral" (dict "volumeClaimTemplate" (dict "spec" $claim))) -}}
{{- $mounts := list (dict "name" "scratch" "mountPath" "/scratch") -}}
{{- $resources := dig "resources" (dict "requests" (dict "memory" "1260Mi")) $archive -}}
{{- /* A fresh TMPDIR claim is root-owned: fsGroup from the container's group (else its user) makes it writable. */ -}}
{{- $podSecurity := deepCopy ($p.podSecurityContext | default dict) -}}
{{- $container := $p.securityContext | default dict -}}
{{- $group := ternary $container.runAsGroup $container.runAsUser (not (kindIs "invalid" $container.runAsGroup)) -}}
{{- if and (not (hasKey $podSecurity "fsGroup")) (not (kindIs "invalid" $group)) }}{{ $_ := set $podSecurity "fsGroup" $group }}{{ end -}}
{{- if and (hasKey $podSecurity "fsGroup") (not (hasKey $podSecurity "fsGroupChangePolicy")) }}{{ $_ := set $podSecurity "fsGroupChangePolicy" "OnRootMismatch" }}{{ end }}
apiVersion: batch/v1
kind: CronJob
metadata:
  name: {{ include "midaz.partitionCronJobNameWithSuffix" (dict "context" $ctx "product" "ledger" "suffix" "partition-archive") }}
  labels:
    {{- include "midaz.labels" $labels | nindent 4 }}
  annotations:
    argocd.argoproj.io/sync-wave: {{ include "midaz.partitionLastWave" . | quote }}
spec:
  schedule: {{ $archive.schedule | default "17 * * * *" | quote }}
  concurrencyPolicy: Forbid
  startingDeadlineSeconds: 3600
  successfulJobsHistoryLimit: 3
  failedJobsHistoryLimit: 3
  jobTemplate:
    metadata:
      labels:
        {{- include "midaz.labels" $labels | nindent 8 }}
    spec:
      backoffLimit: 0
      activeDeadlineSeconds: {{ $archive.activeDeadlineSeconds | default 21600 | int64 }}
      template:
        metadata:
          labels:
            {{- include "midaz.podLabels" $labels | nindent 12 }}
        spec:
          {{- include "midaz.partitionPodSpec" (dict "context" $ctx "product" "ledger" "args" $args "extraEnv" $env "envEntries" $entries "serviceAccount" true "volumes" $volumes "volumeMounts" $mounts "resources" $resources "podSecurityContext" $podSecurity "maxBuildBytes" 0 "buildWindowSeconds" 0 "boundsPath" "ledger.partition.archive") | nindent 10 }}
{{- end -}}

{{/* Suspended, one CronJob per `archive-floor` step (plan, status): an operator starts a step with
     kubectl create job --from=cronjob/<name>. Both only touch PostgreSQL, never as the owner login. */}}
{{- define "midaz.partitionArchiveFloorCronJob" -}}
{{- $ctx := .context -}}
{{- $step := .step -}}
{{- $partition := $ctx.Values.ledger.partition | default dict -}}
{{- $floor := dig "archiveFloor" dict $partition -}}
{{- $component := printf "%s-partition-archive-floor-%s" $ctx.Values.ledger.name $step -}}
{{- $labels := dict "context" $ctx "component" $component "name" $component "fit" true }}
{{- $args := list "archive-floor" "--step" $step -}}
{{- with $floor.tenant }}{{ $args = concat $args (list "--tenant" (toString .)) }}{{ end -}}
{{- $env := list -}}
{{- if eq $step "plan" -}}
{{- if not (kindIs "invalid" $floor.freeBytes) }}{{ $args = concat $args (list "--free-bytes" (int64 $floor.freeBytes | toString)) }}{{ end -}}
{{- if not (kindIs "invalid" $floor.maxRows) }}{{ $args = concat $args (list "--max-rows" (int64 $floor.maxRows | toString)) }}{{ end -}}
{{- $env = list (dict "name" "ARCHIVE_FLOOR_SLICES_ENABLED" "value" "true") -}}
{{- end }}
apiVersion: batch/v1
kind: CronJob
metadata:
  name: {{ include "midaz.partitionConvertCronJobName" (dict "context" $ctx "product" "ledger" "verb" "archive-floor" "step" $step) }}
  labels:
    {{- include "midaz.labels" $labels | nindent 4 }}
  annotations:
    argocd.argoproj.io/sync-wave: {{ include "midaz.partitionLastWave" . | quote }}
spec:
  suspend: true
  schedule: {{ $partition.schedule | default "0 6 * * *" | quote }}
  {{- with $partition.timeZone }}
  timeZone: {{ . | quote }}
  {{- end }}
  concurrencyPolicy: Forbid
  {{- /* Jobs from kubectl create job --from carry this CronJob as controller, so these limits
         also prune them: keep them high and let ttlSecondsAfterFinished decide. */}}
  successfulJobsHistoryLimit: 100
  failedJobsHistoryLimit: 100
  jobTemplate:
    metadata:
      labels:
        {{- include "midaz.labels" $labels | nindent 8 }}
    spec:
      backoffLimit: 0
      {{- with dig "activeDeadlineSeconds" nil $floor }}
      activeDeadlineSeconds: {{ . | int64 }}
      {{- end }}
      ttlSecondsAfterFinished: {{ dig "ttlSecondsAfterFinished" 2592000 $floor | int64 }}
      template:
        metadata:
          labels:
            {{- include "midaz.podLabels" $labels | nindent 12 }}
        spec:
          {{- include "midaz.partitionPodSpec" (dict "context" $ctx "product" "ledger" "args" $args "extraEnv" $env "maxBuildBytes" 0 "buildWindowSeconds" 0 "boundsPath" "ledger.partition.archiveFloor") | nindent 10 }}
{{- end -}}

{{/* The Deployment's MongoDB passwords of the two databases the archive pass opens: transaction and Fees. */}}
{{- define "midaz-ledger.partitionArchiveMongoEnv" -}}
{{- $ctx := .context -}}
{{- include "midaz.mongodbAuthRequired" $ctx -}}
{{- $mongo := $ctx.Values.mongodb | default dict -}}
{{- if or (and (ne (toString $mongo.enabled) "false") (not $mongo.external)) (include "midaz.operatorSecret" (dict "context" $ctx "subchart" "mongodb")) }}
{{ include "midaz.infraSecretRef" (dict "context" $ctx "subchart" "mongodb" "key" "mongodb-root-password" "envName" "MONGO_TRANSACTION_PASSWORD") }}
{{ include "midaz.infraSecretRef" (dict "context" $ctx "subchart" "mongodb" "key" "mongodb-root-password" "envName" "MONGO_FEES_PASSWORD") }}
{{- else }}
{{- range $name := list "MONGO_TRANSACTION_PASSWORD" "MONGO_FEES_PASSWORD" }}
{{- if dig $name "" ($ctx.Values.ledger.secrets | default dict) }}
- name: {{ $name }}
  valueFrom:
    secretKeyRef:
      name: {{ $.secretName }}
      key: {{ $name }}
{{- end }}
{{- end }}
{{- end }}
{{- end -}}

{{/* Run after migrations; the daily pass retries unavailable databases or indexes. */}}
{{- define "midaz.partitionReconcileJob" -}}
{{- $ctx := .context -}}
{{- $p := index $ctx.Values .product -}}
{{- $reconcile := dig "partition" "reconcile" dict $p -}}
{{- $component := printf "%s-partition-reconcile" $p.name -}}
{{- $labels := dict "context" $ctx "component" $component "name" $component "fit" true }}
{{- $labelsFn := ternary "midaz.labels" "midaz-tracer.labels" (eq .product "ledger") }}
{{- $podLabelsFn := ternary "midaz.podLabels" "midaz-tracer.podLabels" (eq .product "ledger") }}
{{- $hookSecret := and (eq .product "ledger") $p.secrets.LICENSE_KEY (not $p.useExistingSecret) }}
{{- if $hookSecret }}
{{- /* The hook runs before this release's Secret is written: carry LICENSE_KEY alone, ahead of the Job. */}}
apiVersion: v1
kind: Secret
metadata:
  name: {{ include "midaz.partitionLicenseHookSecretName" . }}
  labels:
    {{- include $labelsFn $labels | nindent 4 }}
  annotations:
    argocd.argoproj.io/hook: Sync
    argocd.argoproj.io/hook-delete-policy: BeforeHookCreation
    argocd.argoproj.io/sync-wave: {{ sub (dig "syncWave" "1" $reconcile | int) 1 | toString | quote }}
    helm.sh/hook: pre-install,pre-upgrade
    helm.sh/hook-weight: "5"
    helm.sh/hook-delete-policy: before-hook-creation
type: Opaque
data:
  LICENSE_KEY: {{ $p.secrets.LICENSE_KEY | b64enc | quote }}
---
{{- end }}
apiVersion: batch/v1
kind: Job
metadata:
  name: {{ include "midaz.partitionReconcileJobName" . }}
  labels:
    {{- include $labelsFn $labels | nindent 4 }}
  annotations:
    argocd.argoproj.io/hook: Sync
    argocd.argoproj.io/hook-delete-policy: BeforeHookCreation,HookSucceeded
    argocd.argoproj.io/sync-wave: {{ dig "syncWave" "1" $reconcile | toString | quote }}
    helm.sh/hook: {{ ternary "post-install,pre-upgrade" "post-install,post-upgrade" (eq .product "ledger") }}
    helm.sh/hook-weight: "10"
    helm.sh/hook-delete-policy: before-hook-creation,hook-succeeded
spec:
  backoffLimit: 2
  activeDeadlineSeconds: {{ dig "activeDeadlineSeconds" 1800 $reconcile }}
  ttlSecondsAfterFinished: {{ dig "ttlSecondsAfterFinished" 259200 $reconcile }}
  template:
    metadata:
      labels:
        {{- include $podLabelsFn $labels | nindent 8 }}
    spec:
      {{- include "midaz.partitionPodSpec" (dict "context" $ctx "product" .product "args" (list "reconcile-indexes" "--tolerate-unavailable") "owner" true "licenseHook" $hookSecret "maxBuildBytes" (dig "maxBuildBytes" 2147483648 $reconcile) "buildWindowSeconds" (dig "buildWindowSeconds" 60 $reconcile) "boundsPath" (printf "%s.partition.reconcile" .product)) | nindent 6 }}
{{- end -}}

{{/* Every partition workload uses the product's connections and migration credentials. */}}
{{- define "midaz.partitionPodSpec" -}}
{{- $ctx := .context -}}
{{- if or (not (hasKey . "maxBuildBytes")) (not (hasKey . "buildWindowSeconds")) -}}
{{- fail "midaz.partitionPodSpec: the caller must pass maxBuildBytes and buildWindowSeconds" -}}
{{- end -}}
{{- $maxBuildBytes := include "midaz.partitionBuildBound" (dict "value" .maxBuildBytes "path" (printf "%s.maxBuildBytes" .boundsPath)) -}}
{{- $buildWindowSeconds := include "midaz.partitionBuildBound" (dict "value" .buildWindowSeconds "path" (printf "%s.buildWindowSeconds" .boundsPath)) -}}
{{- $p := index $ctx.Values .product -}}
{{- $partition := $p.partition | default dict -}}
{{- $secretName := ternary $p.existingSecretName (include (printf "midaz-%s.fullname" .product) $ctx) $p.useExistingSecret -}}
{{- $owner := dict -}}
{{- if and .owner (eq .product "ledger") -}}
{{- $owner = include "midaz-ledger.partitionOwner" $ctx | fromYaml -}}
{{- end -}}
restartPolicy: Never
{{- if .serviceAccount }}
serviceAccountName: {{ include (printf "midaz-%s.serviceAccountName" .product) $ctx }}
automountServiceAccountToken: true
{{- else }}
automountServiceAccountToken: false
{{- end }}
{{- with $p.imagePullSecrets }}
imagePullSecrets:
  {{- toYaml . | nindent 2 }}
{{- end }}
securityContext:
  {{- toYaml (ternary .podSecurityContext $p.podSecurityContext (hasKey . "podSecurityContext")) | nindent 2 }}
containers:
  - name: partition
    image: "{{ $p.image.repository }}:{{ $p.image.tag | default $ctx.Chart.AppVersion }}"
    imagePullPolicy: {{ $p.image.pullPolicy }}
    command: ["/partition"]
    args: {{ toJson .args }}
    securityContext:
      {{- toYaml $p.securityContext | nindent 6 }}
    envFrom:
      - secretRef:
          name: {{ $secretName }}
      - configMapRef:
          name: {{ include (printf "midaz-%s.fullname" .product) $ctx }}
    env:
      {{- with include "midaz.licenseFileEnv" $p }}
      {{- . | nindent 6 }}
      {{- end }}
      {{- if .licenseHook }}
      - name: LICENSE_KEY
        valueFrom:
          secretKeyRef:
            name: {{ include "midaz.partitionLicenseHookSecretName" . }}
            key: LICENSE_KEY
            optional: true
      {{- end }}
      {{- with include "midaz.partitionOtelEnv" (dict "context" $ctx "product" .product) }}
      {{- . | nindent 6 }}
      {{- end }}
      {{- if eq .product "ledger" }}
      {{- $inline := include "midaz-ledger.partitionInlineEnv" $ctx | fromYaml }}
      {{- with $owner.user }}{{ $_ := set $inline "DB_TRANSACTION_USER" . }}{{ end }}
      {{- range $name, $value := $inline }}
      - name: {{ $name }}
        value: {{ $value | toString | quote }}
      {{- end }}
      {{- end }}
      {{- if $owner.user }}
      - name: DB_TRANSACTION_PASSWORD
        valueFrom:
          secretKeyRef:
            name: {{ $owner.existingSecret }}
            key: {{ $owner.passwordKey }}
      {{- else }}
      {{- with include (printf "midaz-%s.partitionSecretEnv" .product) (dict "context" $ctx "secretName" $secretName) }}
      {{- . | nindent 6 }}
      {{- end }}
      {{- end }}
      {{- range .extraEnv }}
      - name: {{ .name }}
        value: {{ .value | quote }}
      {{- end }}
      {{- with .envEntries }}
      {{- toYaml . | nindent 6 }}
      {{- end }}
      {{- if not $owner.user }}
      {{- with include "midaz.partitionMaintenanceEnv" (dict "context" $ctx "product" .product) }}
      {{- . | nindent 6 }}
      {{- end }}
      {{- end }}
      - name: PARTITION_INDEX_BUILD_MAX_BYTES
        value: {{ $maxBuildBytes }}
      - name: PARTITION_INDEX_BUILD_WINDOW_SECONDS
        value: {{ $buildWindowSeconds }}
      - name: PARTITION_LOCK_CHECK_PODS
        value: {{ include "midaz.partitionLockPods" . | quote }}
    {{- $licenseMount := include "midaz.licenseFileVolumeMount" $p }}
    {{- if or $licenseMount .volumeMounts }}
    volumeMounts:
      {{- with $licenseMount }}
      {{- . | nindent 6 }}
      {{- end }}
      {{- with .volumeMounts }}
      {{- toYaml . | nindent 6 }}
      {{- end }}
    {{- end }}
    resources:
      {{- toYaml (ternary .resources $partition.resources (hasKey . "resources")) | nindent 6 }}
{{- $licenseVolume := include "midaz.licenseFileVolume" $p }}
{{- if or $licenseVolume .volumes }}
volumes:
  {{- with $licenseVolume }}
  {{- . | nindent 2 }}
  {{- end }}
  {{- with .volumes }}
  {{- toYaml . | nindent 2 }}
  {{- end }}
{{- end }}
{{- with $p.nodeSelector }}
nodeSelector:
  {{- toYaml . | nindent 2 }}
{{- end }}
{{- with $p.affinity }}
affinity:
  {{- toYaml . | nindent 2 }}
{{- end }}
{{- with $p.tolerations }}
tolerations:
  {{- toYaml . | nindent 2 }}
{{- end }}
{{- end -}}

{{/* History maintenance credential: only the partition pod spec calls this, so no application pod ever gets it.
     Multi-tenant: the API key of the Tenant Manager service <APPLICATION_NAME>-maintenance; single-tenant: the maintenance database login. */}}
{{- define "midaz.partitionMaintenanceEnv" -}}
{{- $p := index .context.Values .product -}}
{{- $m := dig "partition" "maintenance" dict $p -}}
{{- with $m.existingSecret }}
{{- $secret := tpl . $.context }}
{{- $mt := eq (include "midaz.isTrue" (($p.configmap | default dict).MULTI_TENANT_ENABLED | default "false")) "true" }}
{{- $names := ternary (list (list "MULTI_TENANT_MAINTENANCE_SERVICE_API_KEY" $m.serviceApiKeyKey)) (list (list (ternary "DB_TRANSACTION_MAINTENANCE_USER" "DB_MAINTENANCE_USER" (eq $.product "ledger")) $m.userKey) (list (ternary "DB_TRANSACTION_MAINTENANCE_PASSWORD" "DB_MAINTENANCE_PASSWORD" (eq $.product "ledger")) $m.passwordKey)) $mt }}
{{- range $names }}
- name: {{ index . 0 }}
  valueFrom:
    secretKeyRef:
      name: {{ $secret }}
      key: {{ index . 1 | required (printf "midaz: %s.partition.maintenance key for %s must not be empty" $.product (index . 0)) }}
{{- end }}
{{- end }}
{{- end -}}

{{/* Inline values override stale ConfigMaps during pre-upgrade hooks. */}}
{{- define "midaz-ledger.partitionInlineEnv" -}}
{{- $cm := .Values.ledger.configmap | default dict -}}
{{- $dsl := .Values.ledger.datastores -}}
{{- $dv := "lerian-common.datastore.value" -}}
{{- $mtEnabled := eq (include "midaz.isTrue" ($cm.MULTI_TENANT_ENABLED | default "false")) "true" }}
DB_TRANSACTION_HOST: {{ include $dv (dict "context" . "dedicated" $dsl "configmap" $cm "type" "postgresTransaction" "field" "host" "nativeKey" "DB_TRANSACTION_HOST" "default" "midaz-postgresql-primary") | quote }}
DB_TRANSACTION_PORT: {{ include $dv (dict "context" . "dedicated" $dsl "configmap" $cm "type" "postgresTransaction" "field" "port" "nativeKey" "DB_TRANSACTION_PORT" "default" "5432") | quote }}
DB_TRANSACTION_NAME: {{ include $dv (dict "context" . "dedicated" $dsl "configmap" $cm "type" "postgresTransaction" "field" "name" "nativeKey" "DB_TRANSACTION_NAME" "default" "transaction") | quote }}
DB_TRANSACTION_USER: {{ include $dv (dict "context" . "dedicated" $dsl "configmap" $cm "type" "postgresTransaction" "field" "user" "nativeKey" "DB_TRANSACTION_USER" "default" "midaz") | quote }}
DB_TRANSACTION_SSLMODE: {{ include $dv (dict "context" . "dedicated" $dsl "configmap" $cm "type" "postgres" "field" "ssl" "nativeKey" "DB_TRANSACTION_SSLMODE" "default" "disable") | quote }}
MULTI_TENANT_ENABLED: {{ $cm.MULTI_TENANT_ENABLED | default "false" | quote }}
{{ include "lerian-common.multiTenant.env" (dict "context" . "configmap" $cm "enabled" $mtEnabled "serviceName" "ledger" "emitRedis" true "requiredUrl" true "requiredRedisHost" true) }}
{{- end -}}

{{/* Password env: single-tenant runners use the migrations' PostgreSQL Secret; multi-tenant ones the licence store's Valkey. */}}
{{- define "midaz-ledger.partitionSecretEnv" -}}
{{- $ctx := .context -}}
{{- $values := $ctx.Values -}}
{{- $pg := $values.postgresql | default dict -}}
{{- $pgInternal := or (and (ne (toString $pg.enabled) "false") (not $pg.external)) (include "midaz.operatorSecret" (dict "context" $ctx "subchart" "postgresql")) -}}
{{- if ne (include "midaz.isTrue" ($values.ledger.configmap.MULTI_TENANT_ENABLED | default "false")) "true" }}
{{- if $pgInternal }}
{{- include "midaz.infraSecretRef" (dict "context" $ctx "subchart" "postgresql" "key" "password" "envName" "DB_TRANSACTION_PASSWORD") }}
{{- else if or $values.ledger.useExistingSecret $values.ledger.secrets.DB_TRANSACTION_PASSWORD -}}
- name: DB_TRANSACTION_PASSWORD
  valueFrom:
    secretKeyRef:
      name: {{ .secretName }}
      key: DB_TRANSACTION_PASSWORD
{{- end }}
{{- else }}
{{- $vk := $values.valkey | default dict }}
{{- $vkAuth := $vk.auth | default dict }}
{{- if or (and (ne (toString $vk.enabled) "false") (not $vk.external) $vkAuth.enabled) $vkAuth.existingSecret }}
{{- include "midaz.infraSecretRef" (dict "context" $ctx "subchart" "valkey" "key" "valkey-password" "envName" "REDIS_PASSWORD") }}
{{- end }}
{{- end }}
{{- end -}}

{{/* Owner role of transaction and operation for every ledger partition run; empty keeps the transaction credentials. */}}
{{- define "midaz-ledger.partitionOwner" -}}
{{- $o := dig "partition" "ownerCredentials" dict .Values.ledger -}}
{{- if or $o.user $o.existingSecret -}}
{{- if eq (include "midaz.isTrue" (.Values.ledger.configmap.MULTI_TENANT_ENABLED | default "false")) "true" -}}
{{- fail "midaz: ledger.partition.ownerCredentials cannot be set in multi-tenant mode (MULTI_TENANT_ENABLED=true): the runner takes each tenant's credentials from the tenant manager" -}}
{{- end -}}
{{- if not (and $o.user $o.existingSecret) -}}
{{- fail "midaz: ledger.partition.ownerCredentials needs both user and existingSecret" -}}
{{- end }}
user: {{ $o.user | toString | quote }}
existingSecret: {{ $o.existingSecret | toString | quote }}
passwordKey: {{ $o.passwordKey | default "password" | toString | quote }}
{{- end -}}
{{- end -}}

{{/* Password env: single-tenant runners read the bundled PostgreSQL Secret here (an external password arrives through envFrom); multi-tenant ones add nothing (the Tracer Secret carries the tenant settings). */}}
{{- define "midaz-tracer.partitionSecretEnv" -}}
{{- $ctx := .context -}}
{{- $pg := $ctx.Values.postgresql | default dict -}}
{{- $pgInternal := or (and (ne (toString $pg.enabled) "false") (not $pg.external)) (include "midaz.operatorSecret" (dict "context" $ctx "subchart" "postgresql")) -}}
{{- if ne (include "midaz.isTrue" (($ctx.Values.tracer.configmap | default dict).MULTI_TENANT_ENABLED | default "false")) "true" }}
{{- if $pgInternal }}
{{- include "midaz.infraSecretRef" (dict "context" $ctx "subchart" "postgresql" "key" "password" "envName" "DB_PASSWORD") }}
{{- end }}
{{- end }}
{{- end -}}

{{/* Same node-collector wiring as the product's Deployment; ENABLE_TELEMETRY and the service name arrive through the ConfigMap. */}}
{{- define "midaz.partitionOtelEnv" -}}
{{- if (index .context.Values "otel-collector-lerian").enabled -}}
- name: POD_IP
  valueFrom:
    fieldRef:
      fieldPath: status.podIP
- name: HOST_IP
  valueFrom:
    fieldRef:
      fieldPath: status.hostIP
- name: OTEL_EXPORTER_OTLP_ENDPOINT
  value: "$(HOST_IP):4317"
- name: OTEL_RESOURCE_ATTRIBUTES
  value: "k8s.pod.ip=$(POD_IP)"
{{- $p := index .context.Values .product }}
{{- if not (hasKey ($p.extraEnvVars | default dict) "ALLOW_INSECURE_OTEL") }}
- name: ALLOW_INSECURE_OTEL
  value: {{ include "lerian-common.otel.allowInsecure" (dict "context" .context "configmap" $p.configmap) | quote }}
{{- end }}
{{- end -}}
{{- end -}}
