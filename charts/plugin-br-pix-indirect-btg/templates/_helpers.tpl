{{/*
================================================================================
PLUGIN BR PIX INDIRECT BTG - HELM TEMPLATE HELPERS
================================================================================
This file contains all helper templates for the chart.
Unified from helpers.tpl and _helpers.tpl
================================================================================
*/}}

{{/*
Health preset (probes, ports, env, grace, strategy, replicas, PDB, HPA floor). minImage is
the first image that serves /readyz on the health port.
*/}}
{{/*
PDB and rollout strategy come from the health preset, and workers have no Service or Ingress; an
operator override of any of them fails the render instead of being silently ignored.
*/}}
{{- define "plugin-br-pix-indirect-btg.presetOwned" -}}
{{- range $k := .keys -}}
{{- if hasKey $.component $k -}}{{- fail (printf "plugin-br-pix-indirect-btg: %s.%s is owned by the health preset (PDB maxUnavailable 1, RollingUpdate, workers expose no Service or Ingress); remove it" $.name $k) -}}{{- end -}}
{{- end -}}
{{- end -}}
{{- define "plugin-br-pix-indirect-btg.minImage" -}}1.14.0-beta.6{{- end }}
{{- define "plugin-br-pix-indirect-btg.health" -}}
{{- include "plugin-br-pix-indirect-btg.presetOwned" (dict "name" "pix" "component" .Values.pix "keys" (list "pdb" "deploymentStrategy")) -}}
{{- include "lerian-common.health" (dict "name" (include "plugin-br-pix-indirect-btg.fullname" .) "component" .Values.pix "health" .Values.pix.health "port" .Values.pix.service.port "minImage" (include "plugin-br-pix-indirect-btg.minImage" .) "replicas" .Values.pix.replicaCount "autoscaling" .Values.pix.autoscaling) -}}
{{- end }}
{{- define "inbound.health" -}}
{{- include "plugin-br-pix-indirect-btg.presetOwned" (dict "name" "inbound" "component" .Values.inbound "keys" (list "pdb" "deploymentStrategy" "service" "ingress")) -}}
{{- include "lerian-common.health" (dict "name" (include "inbound.fullname" .) "component" .Values.inbound "health" .Values.inbound.health "minImage" (include "plugin-br-pix-indirect-btg.minImage" .) "replicas" .Values.inbound.replicaCount "autoscaling" .Values.inbound.autoscaling) -}}
{{- end }}
{{- define "outbound.health" -}}
{{- include "plugin-br-pix-indirect-btg.presetOwned" (dict "name" "outbound" "component" .Values.outbound "keys" (list "pdb" "deploymentStrategy" "service" "ingress")) -}}
{{- include "lerian-common.health" (dict "name" (include "outbound.fullname" .) "component" .Values.outbound "health" .Values.outbound.health "minImage" (include "plugin-br-pix-indirect-btg.minImage" .) "replicas" .Values.outbound.replicaCount "autoscaling" .Values.outbound.autoscaling) -}}
{{- end }}
{{- define "reconciliation.health" -}}
{{- include "plugin-br-pix-indirect-btg.presetOwned" (dict "name" "reconciliation" "component" .Values.reconciliation "keys" (list "pdb" "deploymentStrategy" "service" "ingress")) -}}
{{- include "lerian-common.health" (dict "name" (include "reconciliation.fullname" .) "component" .Values.reconciliation "health" .Values.reconciliation.health "minImage" (include "plugin-br-pix-indirect-btg.minImage" .) "replicas" .Values.reconciliation.replicaCount "autoscaling" .Values.reconciliation.autoscaling) -}}
{{- end }}
{{- define "schedule.health" -}}
{{- include "plugin-br-pix-indirect-btg.presetOwned" (dict "name" "schedule" "component" .Values.schedule "keys" (list "pdb" "deploymentStrategy" "service" "ingress")) -}}
{{- include "lerian-common.health" (dict "name" (include "schedule.fullname" .) "component" .Values.schedule "health" .Values.schedule.health "minImage" (include "plugin-br-pix-indirect-btg.minImage" .) "replicas" .Values.schedule.replicaCount "autoscaling" .Values.schedule.autoscaling) -}}
{{- end }}

{{/*
================================================================================
NAME HELPERS
================================================================================
*/}}

{{/*
Expand the name of the chart.
*/}}
{{- define "plugin-br-pix-indirect-btg.name" -}}
{{- default .Values.pix.name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Expand the name for inbound worker.
*/}}
{{- define "inbound.name" -}}
{{- default "plugin-br-pix-indirect-btg-worker-inbound" .Values.inbound.name | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Expand the name for outbound worker.
*/}}
{{- define "outbound.name" -}}
{{- default "plugin-br-pix-indirect-btg-worker-outbound" .Values.outbound.name | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Expand the name for reconciliation worker.
*/}}
{{- define "reconciliation.name" -}}
{{- default "plugin-br-pix-indirect-btg-worker-reconciliation" .Values.reconciliation.name | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Expand the name for schedule worker.
*/}}
{{- define "schedule.name" -}}
{{- default "plugin-br-pix-indirect-btg-worker-schedule" .Values.schedule.name | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
================================================================================
FULLNAME HELPERS
================================================================================
*/}}

{{/*
Create a default fully qualified app name for pix.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
*/}}
{{- define "plugin-br-pix-indirect-btg.fullname" -}}
{{- if .Values.fullnameOverride }}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- default "plugin-br-pix-indirect-btg" .Values.pix.name | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}

{{/*
Create a default fully qualified app name for inbound worker.
*/}}
{{- define "inbound.fullname" -}}
{{- default "plugin-br-pix-indirect-btg-worker-inbound" .Values.inbound.name | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name for outbound worker.
*/}}
{{- define "outbound.fullname" -}}
{{- default "plugin-br-pix-indirect-btg-worker-outbound" .Values.outbound.name | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name for reconciliation worker.
*/}}
{{- define "reconciliation.fullname" -}}
{{- default "plugin-br-pix-indirect-btg-worker-reconciliation" .Values.reconciliation.name | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name for schedule worker.
*/}}
{{- define "schedule.fullname" -}}
{{- include "schedule.name" . }}
{{- end }}

{{/*
================================================================================
CHART HELPERS
================================================================================
*/}}

{{/*
Create chart name and version as used by the chart label.
*/}}
{{- define "plugin-br-pix-indirect-btg.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create chart name for inbound.
*/}}
{{- define "inbound.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create chart name for outbound.
*/}}
{{- define "outbound.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create chart name for reconciliation.
*/}}
{{- define "reconciliation.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create chart name for schedule.
*/}}
{{- define "schedule.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create app version.
*/}}
{{- define "plugin.version" -}}
{{- printf "%s" .Chart.AppVersion | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Lenient truthiness, used ONLY for the retired ANTIFRAUD_HOOK_ENABLED guard (the app reads that one with
GetenvBoolOrDefault, a ParseBool-style read): trimmed, case-insensitive true/1/t (string or bool). Renders
"true" or nothing. Input: the value. The hold and cautelar flags use strictFlag instead.
*/}}
{{- define "plugin-br-pix-indirect-btg.truthy" -}}
{{- if has (lower (trim (toString .))) (list "true" "1" "t") -}}true{{- end -}}
{{- end }}

{{/*
A flag the app reads through lib-commons SetConfigFromEnvVars: only a trimmed, case-sensitive "true" or
"false" is accepted, blank is the default (false), anything else refuses boot. Renders "true", "false" or
"invalid" (nil or blank is "false"; a bool counts as its string). Input: the value.
*/}}
{{- define "plugin-br-pix-indirect-btg.strictFlag" -}}
{{- if kindIs "invalid" . -}}false
{{- else -}}
{{- $v := trim (toString .) -}}
{{- if eq $v "" -}}false{{- else if eq $v "true" -}}true{{- else if eq $v "false" -}}false{{- else -}}invalid{{- end -}}
{{- end -}}
{{- end }}

{{/*
A Go duration (15m, 90s, 1h30m, 500ms, 1.5h) or a bare number of seconds (the schedule worker accepts
both) as float seconds; "invalid" for anything else (negative, unknown unit, empty). Input: the value.
*/}}
{{- define "plugin-br-pix-indirect-btg.durationSeconds" -}}
{{- $s := trim (toString .) -}}
{{- $num := "([0-9]+\\.?[0-9]*|\\.[0-9]+)" -}}
{{- $s = trimPrefix "+" $s -}}
{{- $unit := "(ns|us|µs|μs|ms|s|m|h)" -}}
{{- if regexMatch (printf "^%s$" $num) $s -}}
{{- float64 $s -}}
{{- else if regexMatch (printf "^(%s%s)+$" $num $unit) $s -}}
{{- $mult := dict "ns" 0.000000001 "us" 0.000001 "µs" 0.000001 "μs" 0.000001 "ms" 0.001 "s" 1.0 "m" 60.0 "h" 3600.0 -}}
{{- $tot := 0.0 -}}
{{- range $p := regexFindAll (printf "%s%s" $num $unit) $s -1 -}}
{{- $n := regexFind "^[0-9.]+" $p -}}
{{- $tot = addf $tot (mulf (float64 $n) (index $mult (trimPrefix $n $p))) -}}
{{- end -}}
{{- $tot -}}
{{- else -}}
invalid
{{- end -}}
{{- end }}

{{/*
Antifraud deploy-level guards, run once from validateRequired (a failed render, not a boot loop):

1. App 2.x removed the ANTIFRAUD_HOOK_* family: ANTIFRAUD_HOOK_ENABLED=true refuses boot, and dropping
   the var would run antifraud off. A truthy ENABLED (true/True/1/t, string or bool) in pix.configmap or
   pix.extraEnvVars fails the render. The other retired HOOK_* keys, and ENABLED false, are ignored
   (not rendered): a values file that still carries the old defaults keeps working.
2. ANTIFRAUD_OUT_REVIEW_HOLD_ENABLED and ANTIFRAUD_IN_CAUTELAR_ENABLED must be exactly "true" or "false"
   (trimmed, case-sensitive, blank = false): the app reads them with lib-commons SetConfigFromEnvVars, which
   refuses boot on anything else, so any other value fails the render. When either is "true" (pix.extraEnvVars
   wins over pix.configmap, as in the ConfigMap), the schedule worker must run: the SCHEDULE_WORKER_ENABLED
   the schedule ConfigMap renders (extraEnvVars wins; blank or unset configmap value defaults to "true") must
   be exactly "true" (the app accepts only that), and the schedule Deployment must not run zero pods
   (replicaCount 0, or autoscaling minReplicas 0). Its tick calls expire-due, the only thing that releases a
   held Pix or a cautelar block.
3. The tick interval is bounded per flag (Lerian docs, Pix BTG antifraud page and environment variables
   page): ANTIFRAUD_OUT_REVIEW_HOLD_ENABLED "true" needs SCHEDULE_WORKER_INTERVAL <= 30s (a Pix in analysis
   that reaches decideBy waits for the next tick), ANTIFRAUD_IN_CAUTELAR_ENABLED "true" needs <= 1m (a block
   that is due waits for the next tick). Both on: the stricter, 30s, applies. The app's own default is 15s;
   this chart's default is 15m and satisfies neither bound.
*/}}
{{- define "plugin-br-pix-indirect-btg.antifraudGuards" -}}
{{- $pix := .Values.pix -}}
{{- range $src, $m := dict "pix.configmap" ($pix.configmap | default dict) "pix.extraEnvVars" ($pix.extraEnvVars | default dict) -}}
{{- if hasKey $m "ANTIFRAUD_HOOK_ENABLED" -}}
{{- if include "plugin-br-pix-indirect-btg.truthy" (index $m "ANTIFRAUD_HOOK_ENABLED") -}}
{{- fail (printf "plugin-br-pix-indirect-btg: %s.ANTIFRAUD_HOOK_ENABLED is retired. App 2.x removed the ANTIFRAUD_HOOK_* family and refuses to boot with it true. Remove every ANTIFRAUD_HOOK_* key, then configure antifraud at runtime (systemplane keys and the secret-manager bundle); deploy-level keys are ANTIFRAUD_SECRETS_BACKEND, ANTIFRAUD_ALLOWED_PRIVATE_HOSTS, ANTIFRAUD_OUT_REVIEW_HOLD_ENABLED and ANTIFRAUD_IN_CAUTELAR_ENABLED, plus ANTIFRAUD_PARTNER_HOSTS and ANTIFRAUD_PARTNER_TOKEN_URLS for app 2.2.0+" $src) -}}
{{- end -}}
{{- end -}}
{{- end -}}
{{- $cm := $pix.configmap | default dict -}}
{{- $x := $pix.extraEnvVars | default dict -}}
{{- $flagState := dict -}}
{{- range $k := list "ANTIFRAUD_OUT_REVIEW_HOLD_ENABLED" "ANTIFRAUD_IN_CAUTELAR_ENABLED" -}}
{{- $raw := ternary (index $x $k) (index $cm $k) (hasKey $x $k) -}}
{{- $st := include "plugin-br-pix-indirect-btg.strictFlag" $raw -}}
{{- if eq $st "invalid" -}}
{{- fail (printf "plugin-br-pix-indirect-btg: %s %q is not a valid flag. The app (lib-commons SetConfigFromEnvVars) accepts only \"true\" or \"false\" (case-sensitive; blank means false) and refuses to boot on anything else (True, 1, t, yes). Set it to \"true\" or \"false\"" $k (toString $raw)) -}}
{{- end -}}
{{- $_ := set $flagState $k $st -}}
{{- end -}}
{{- $hold := ternary "true" "" (eq (index $flagState "ANTIFRAUD_OUT_REVIEW_HOLD_ENABLED") "true") -}}
{{- $caut := ternary "true" "" (eq (index $flagState "ANTIFRAUD_IN_CAUTELAR_ENABLED") "true") -}}
{{- if or $hold $caut -}}
{{- $scm := .Values.schedule.configmap | default dict -}}
{{- $sx := .Values.schedule.extraEnvVars | default dict -}}
{{- $flags := join " and " (compact (list (ternary "ANTIFRAUD_OUT_REVIEW_HOLD_ENABLED" "" (eq $hold "true")) (ternary "ANTIFRAUD_IN_CAUTELAR_ENABLED" "" (eq $caut "true")))) -}}
{{- $enRaw := ternary (index $sx "SCHEDULE_WORKER_ENABLED") (include "plugin-br-pix-indirect-btg.flagDefaultTrue" (index $scm "SCHEDULE_WORKER_ENABLED")) (hasKey $sx "SCHEDULE_WORKER_ENABLED") -}}
{{- if ne (trim (toString $enRaw)) "true" -}}
{{- fail (printf "plugin-br-pix-indirect-btg: %s true needs the schedule worker on, but SCHEDULE_WORKER_ENABLED renders as %q and the app accepts only exactly \"true\" (anything else leaves the worker off or refuses boot). Its tick calls expire-due, the only release of a held Pix or a cautelar block. Set schedule.configmap.SCHEDULE_WORKER_ENABLED to \"true\"" $flags (toString $enRaw)) -}}
{{- end -}}
{{- $sh := include "schedule.health" . | fromYaml -}}
{{- $zero := false -}}
{{- if hasKey $sh "replicas" -}}{{- if eq (int $sh.replicas) 0 -}}{{- $zero = true -}}{{- end -}}{{- end -}}
{{- if $sh.autoscaling -}}{{- if eq (int $sh.autoscaling.minReplicas) 0 -}}{{- $zero = true -}}{{- end -}}{{- end -}}
{{- if $zero -}}
{{- fail (printf "plugin-br-pix-indirect-btg: %s true needs a running schedule worker, but the schedule Deployment would run zero pods (schedule.replicaCount 0, or schedule.autoscaling.minReplicas 0). Its tick calls expire-due, the only release of a held Pix or a cautelar block. Set schedule.replicaCount to 1 or more" $flags) -}}
{{- end -}}
{{- $ivRaw := ternary (index $sx "SCHEDULE_WORKER_INTERVAL") (index $scm "SCHEDULE_WORKER_INTERVAL") (hasKey $sx "SCHEDULE_WORKER_INTERVAL") -}}
{{- $iv := trim (toString (default "15m" $ivRaw)) | default "15m" -}}
{{- $secs := include "plugin-br-pix-indirect-btg.durationSeconds" $iv -}}
{{- if eq $secs "invalid" -}}
{{- fail (printf "plugin-br-pix-indirect-btg: SCHEDULE_WORKER_INTERVAL %q is not a duration (15s, 30s, 1m, 1h30m or a bare number of seconds), so the interval needed by %s cannot be checked" (toString $ivRaw) $flags) -}}
{{- end -}}
{{- if and $hold (gt (float64 $secs) 30.0) -}}
{{- fail (printf "plugin-br-pix-indirect-btg: ANTIFRAUD_OUT_REVIEW_HOLD_ENABLED true needs SCHEDULE_WORKER_INTERVAL of 30s or less, got %q (the chart default is 15m). The schedule worker tick is the only release of a held Pix: a Pix in analysis that reaches its decision deadline (decideBy) waits for the next tick, and /resolve is refused from decideBy on. Set schedule.configmap.SCHEDULE_WORKER_INTERVAL to 30s or less (the app default is 15s)" $iv) -}}
{{- end -}}
{{- if and $caut (gt (float64 $secs) 60.0) -}}
{{- fail (printf "plugin-br-pix-indirect-btg: ANTIFRAUD_IN_CAUTELAR_ENABLED true needs SCHEDULE_WORKER_INTERVAL of 1m or less, got %q (the chart default is 15m). The schedule worker tick is the only release of a cautelar block: a block that is due waits for the next tick. Set schedule.configmap.SCHEDULE_WORKER_INTERVAL to 1m or less (the app default is 15s)" $iv) -}}
{{- end -}}
{{- end -}}
{{- end }}

{{/*
A flag that defaults to "true". Sprig `default` treats an explicit boolean false
as empty, so a bool is rendered as-is. Input: the value.
*/}}
{{- define "plugin-br-pix-indirect-btg.flagDefaultTrue" -}}
{{- if kindIs "bool" . }}{{ . }}{{ else }}{{ . | default "true" }}{{ end -}}
{{- end }}

{{/*
================================================================================
LABEL HELPERS
================================================================================
*/}}

{{/*
Common labels for pix
*/}}
{{- define "plugin-br-pix-indirect-btg.labels" -}}
helm.sh/chart: {{ include "plugin-br-pix-indirect-btg.chart" .context }}
{{ include "plugin-br-pix-indirect-btg.selectorLabels" (dict "context" .context "name" .name) }}
app.kubernetes.io/version: {{ include "plugin.version" .context }}
app.kubernetes.io/managed-by: {{ .context.Release.Service }}
{{- end }}

{{/*
Common labels for inbound
*/}}
{{- define "inbound.labels" -}}
helm.sh/chart: {{ include "inbound.chart" .context }}
{{ include "inbound.selectorLabels" (dict "context" .context "name" .name) }}
app.kubernetes.io/version: {{ include "plugin.version" .context }}
app.kubernetes.io/managed-by: {{ .context.Release.Service }}
{{- end }}

{{/*
Common labels for outbound
*/}}
{{- define "outbound.labels" -}}
helm.sh/chart: {{ include "outbound.chart" .context }}
{{ include "outbound.selectorLabels" (dict "context" .context "name" .name) }}
app.kubernetes.io/version: {{ include "plugin.version" .context }}
app.kubernetes.io/managed-by: {{ .context.Release.Service }}
{{- end }}

{{/*
Common labels for reconciliation
*/}}
{{- define "reconciliation.labels" -}}
helm.sh/chart: {{ include "reconciliation.chart" .context }}
{{ include "reconciliation.selectorLabels" (dict "context" .context "name" .name) }}
app.kubernetes.io/version: {{ include "plugin.version" .context }}
app.kubernetes.io/managed-by: {{ .context.Release.Service }}
{{- end }}

{{/*
Common labels for schedule
*/}}
{{- define "schedule.labels" -}}
helm.sh/chart: {{ include "schedule.chart" .context }}
{{ include "schedule.selectorLabels" (dict "context" .context "name" .name) }}
app.kubernetes.io/version: {{ include "plugin.version" .context }}
app.kubernetes.io/managed-by: {{ .context.Release.Service }}
{{- end }}

{{/*
================================================================================
SELECTOR LABEL HELPERS
================================================================================
*/}}

{{/*
Selector labels for pix
*/}}
{{- define "plugin-br-pix-indirect-btg.selectorLabels" -}}
{{- if .name -}}
app.kubernetes.io/name: {{ include "plugin-br-pix-indirect-btg.name" .context }}
{{- end }}
app.kubernetes.io/instance: {{ .context.Release.Name }}
{{- if .name }}
app.kubernetes.io/component: {{ .name }}
{{- end }}
{{- end }}

{{/*
Selector labels for inbound
*/}}
{{- define "inbound.selectorLabels" -}}
{{- if .name -}}
app.kubernetes.io/name: {{ include "inbound.name" .context }}
{{- end }}
app.kubernetes.io/instance: {{ .context.Release.Name }}
{{- end }}

{{/*
Selector labels for outbound
*/}}
{{- define "outbound.selectorLabels" -}}
{{- if .name -}}
app.kubernetes.io/name: {{ include "outbound.name" .context }}
{{- end }}
app.kubernetes.io/instance: {{ .context.Release.Name }}
{{- end }}

{{/*
Selector labels for reconciliation
*/}}
{{- define "reconciliation.selectorLabels" -}}
{{- if .name -}}
app.kubernetes.io/name: {{ include "reconciliation.name" .context }}
{{- end }}
app.kubernetes.io/instance: {{ .context.Release.Name }}
{{- end }}

{{/*
Selector labels for schedule
*/}}
{{- define "schedule.selectorLabels" -}}
{{- if .name -}}
app.kubernetes.io/name: {{ include "schedule.name" .context }}
{{- end }}
app.kubernetes.io/instance: {{ .context.Release.Name }}
{{- end }}

{{/*
================================================================================
SERVICE ACCOUNT HELPER
================================================================================
*/}}

{{/*
Create the name of the service account to use
*/}}
{{- define "plugin-br-pix-indirect-btg.serviceAccountName" -}}
{{- if .Values.pix.serviceAccount.create }}
{{- default (include "plugin-br-pix-indirect-btg.fullname" .) .Values.pix.serviceAccount.name }}
{{- else }}
{{- default "default" .Values.pix.serviceAccount.name }}
{{- end }}
{{- end }}

{{/*
================================================================================
NAMESPACE HELPER
================================================================================
*/}}

{{/*
Expand the namespace of the release.
Allows overriding it for multi-namespace deployments in combined charts.
*/}}
{{- define "global.namespace" -}}
{{- default .Release.Namespace .Values.pix.namespaceOverride | trunc 63 | trimSuffix "-" -}}
{{- end }}

{{/*
================================================================================
SINGLE-SOURCE INFRA SECRETS (Pattern A)
================================================================================
Bitnami postgresql / mongodb auto-generate their password into their OWN Secret.
The application reads it via a discrete secretKeyRef env entry rather than keeping
a second copy in the app Secret. valkey.io has no Secret-based password, so
REDIS_PASSWORD stays operator-provided (see README).
See docs/helm-chart-standard.md "Single-Source Infra Secrets".
================================================================================
*/}}

{{/*
plugin-br-pix-indirect-btg.postgresInternal — true when the bundled Bitnami postgresql
subchart provides the DB (enabled and not flagged external). Nil-aware: an explicit
`postgresql.enabled=false` correctly yields false (Helm `default` would coerce it back to true).
*/}}
{{- define "plugin-br-pix-indirect-btg.postgresInternal" -}}
{{- $pg := default dict .Values.postgresql -}}
{{- if and (ne (toString $pg.enabled) "false") (not $pg.external) -}}true{{- else -}}false{{- end -}}
{{- end }}

{{/*
plugin-br-pix-indirect-btg.mongoInternal — true when the bundled Bitnami mongodb subchart
provides the DB.
*/}}
{{- define "plugin-br-pix-indirect-btg.mongoInternal" -}}
{{- $mongo := default dict .Values.mongodb -}}
{{- if and (ne (toString $mongo.enabled) "false") (not $mongo.external) -}}true{{- else -}}false{{- end -}}
{{- end }}

{{/*
plugin-br-pix-indirect-btg.compUsesExistingSecret — true when the component is configured to consume
an operator-managed existing Secret (useExistingSecrets: true with a non-empty existingSecretName).
That Secret supplies the infra credentials via envFrom (the documented "Creating ... Secret Manually"
workflow), so the chart trusts it the same way the deployment's envFrom does: no app Secret is rendered,
and the infra-password gates/discrete-env emission stand down on the external path.
Input (dict): context (root .), component (component key under .Values).
*/}}
{{- define "plugin-br-pix-indirect-btg.compUsesExistingSecret" -}}
{{- $comp := index .context.Values .component -}}
{{- if and $comp.useExistingSecrets $comp.existingSecretName -}}true{{- else -}}false{{- end -}}
{{- end }}

{{/*
plugin-br-pix-indirect-btg.infraSecretRef — emit a `- name: <envName> valueFrom: secretKeyRef: {name,key}`
env entry pointing at a Bitnami subchart's generated Secret (or the operator's existingSecret override).
Inputs (dict): context (root .), subchart ("postgresql"|"mongodb"), key, envName.
*/}}
{{- define "plugin-br-pix-indirect-btg.infraSecretRef" -}}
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
plugin-br-pix-indirect-btg.postgresHost — collapse-aware Bitnami postgresql Service name (the
primary/standalone Service shares the dependency fullname). Honors nameOverride/fullnameOverride
and the release-name collapse via common.names.dependency.fullname. Derived ONLY when the subchart
is bundled — when postgresql is external/disabled the common library is not loaded, so this returns
empty and the operator must set DB_HOST explicitly.
*/}}
{{- define "plugin-br-pix-indirect-btg.postgresHost" -}}
{{- if eq (include "plugin-br-pix-indirect-btg.postgresInternal" .) "true" -}}
{{- include "common.names.dependency.fullname" (dict "chartName" "postgresql" "chartValues" .Values.postgresql "context" .) -}}
{{- end -}}
{{- end }}

{{/*
plugin-br-pix-indirect-btg.mongoHost — collapse-aware Bitnami mongodb Service name. Derived ONLY
when the subchart is bundled (see postgresHost).
*/}}
{{- define "plugin-br-pix-indirect-btg.mongoHost" -}}
{{- if eq (include "plugin-br-pix-indirect-btg.mongoInternal" .) "true" -}}
{{- include "common.names.dependency.fullname" (dict "chartName" "mongodb" "chartValues" .Values.mongodb "context" .) -}}
{{- end -}}
{{- end }}

{{/*
plugin-br-pix-indirect-btg.valkeyHost — collapse-aware valkey.io Service name. valkey.io is NOT
Bitnami: its fullname helper collapses <release>-valkey to just <release> when the release name
already contains "valkey", and emits a single Service (no -master/-primary split). Replicated here
because common.names.dependency.fullname is Bitnami-specific.
*/}}
{{- define "plugin-br-pix-indirect-btg.valkeyHost" -}}
{{- $vk := default dict .Values.valkey -}}
{{- $name := default "valkey" $vk.nameOverride -}}
{{- if $vk.fullnameOverride -}}
{{- $vk.fullnameOverride | trunc 63 | trimSuffix "-" -}}
{{- else if contains $name .Release.Name -}}
{{- .Release.Name | trunc 63 | trimSuffix "-" -}}
{{- else -}}
{{- printf "%s-%s" .Release.Name $name | trunc 63 | trimSuffix "-" -}}
{{- end -}}
{{- end }}

{{/*
plugin-br-pix-indirect-btg.apiURL — this release's API Service, which the inbound, reconciliation and
schedule workers call.
*/}}
{{- define "plugin-br-pix-indirect-btg.apiURL" -}}
{{- printf "http://%s.%s.svc.cluster.local:%v" (include "plugin-br-pix-indirect-btg.fullname" .) .Release.Namespace .Values.pix.service.port -}}
{{- end }}

{{/*
plugin-br-pix-indirect-btg.dbPasswordRequired — fail-loud gate. When the bundled postgresql
subchart is NOT the source (external or disabled) and no operator credential or existingSecret is
supplied, fail the render naming the exact value. On the bundled path the password comes from the
subchart Secret, so the gate does not fire.
Input (dict): context (root .), component (component key under .Values).
*/}}
{{- define "plugin-br-pix-indirect-btg.dbPasswordRequired" -}}
{{- $ctx := .context -}}
{{- $comp := .component -}}
{{- $pgAuth := default dict (index $ctx.Values "postgresql" "auth") -}}
{{- $secrets := default dict (index $ctx.Values $comp "secrets") -}}
{{- $usesExisting := eq (include "plugin-br-pix-indirect-btg.compUsesExistingSecret" (dict "context" $ctx "component" $comp)) "true" -}}
{{- if and (ne (include "plugin-br-pix-indirect-btg.postgresInternal" $ctx) "true") (not $pgAuth.existingSecret) (not $secrets.DB_PASSWORD) (not $usesExisting) -}}
{{- fail (printf "\n\nERROR: %s.secrets.DB_PASSWORD is REQUIRED when the bundled postgresql subchart is disabled or external.\n   The password is no longer sourced from the subchart Secret.\n   Set %s.secrets.DB_PASSWORD, set postgresql.auth.existingSecret, or provide it via %s.useExistingSecrets + %s.existingSecretName.\n" $comp $comp $comp $comp) -}}
{{- end -}}
{{- end }}

{{/*
plugin-br-pix-indirect-btg.mongoPasswordRequired — fail-loud gate for MongoDB, mirror of the
postgres gate. Only invoked for components that consume MongoDB.
Input (dict): context (root .), component (component key under .Values).
*/}}
{{- define "plugin-br-pix-indirect-btg.mongoPasswordRequired" -}}
{{- $ctx := .context -}}
{{- $comp := .component -}}
{{- $mongoAuth := default dict (index $ctx.Values "mongodb" "auth") -}}
{{- $secrets := default dict (index $ctx.Values $comp "secrets") -}}
{{- $usesExisting := eq (include "plugin-br-pix-indirect-btg.compUsesExistingSecret" (dict "context" $ctx "component" $comp)) "true" -}}
{{- if and (ne (include "plugin-br-pix-indirect-btg.mongoInternal" $ctx) "true") (not $mongoAuth.existingSecret) (not $secrets.MONGO_PASSWORD) (not $usesExisting) -}}
{{- fail (printf "\n\nERROR: %s.secrets.MONGO_PASSWORD is REQUIRED when the bundled mongodb subchart is disabled or external.\n   The password is no longer sourced from the subchart Secret.\n   Set %s.secrets.MONGO_PASSWORD, set mongodb.auth.existingSecret, or provide it via %s.useExistingSecrets + %s.existingSecretName.\n" $comp $comp $comp $comp) -}}
{{- end -}}
{{- end }}

{{/*
plugin-br-pix-indirect-btg.dbHostRequired — fail-loud. When the bundled postgresql subchart is not
the source (external/disabled), the host helper returns empty, so the operator MUST set
<component>.configmap.DB_HOST. On the bundled path the host is derived; the gate does not fire.
Input (dict): context (root .), component (component key under .Values).
*/}}
{{- define "plugin-br-pix-indirect-btg.dbHostRequired" -}}
{{- $ctx := .context -}}
{{- $comp := .component -}}
{{- $cfg := default dict (index $ctx.Values $comp "configmap") -}}
{{- if and (ne (include "plugin-br-pix-indirect-btg.postgresInternal" $ctx) "true") (not $cfg.DB_HOST) -}}
{{- fail (printf "\n\nERROR: %s.configmap.DB_HOST is REQUIRED when the bundled postgresql subchart is disabled or external.\n   The in-cluster Service name is not derived on the external path.\n   Set %s.configmap.DB_HOST to the external PostgreSQL host.\n" $comp $comp) -}}
{{- end -}}
{{- end }}

{{/*
plugin-br-pix-indirect-btg.mongoHostRequired — fail-loud gate for MongoDB, mirror of the postgres
host gate. Only invoked for components that consume MongoDB.
Input (dict): context (root .), component (component key under .Values).
*/}}
{{- define "plugin-br-pix-indirect-btg.mongoHostRequired" -}}
{{- $ctx := .context -}}
{{- $comp := .component -}}
{{- $cfg := default dict (index $ctx.Values $comp "configmap") -}}
{{- if and (ne (include "plugin-br-pix-indirect-btg.mongoInternal" $ctx) "true") (not $cfg.MONGO_HOST) -}}
{{- fail (printf "\n\nERROR: %s.configmap.MONGO_HOST is REQUIRED when the bundled mongodb subchart is disabled or external.\n   Set %s.configmap.MONGO_HOST to the external MongoDB host.\n" $comp $comp) -}}
{{- end -}}
{{- end }}

{{/*
plugin-br-pix-indirect-btg.infraEnv — emit the discrete infra-password env entries for a component
container, single-sourced.
- DB_PASSWORD / DB_REPLICA_PASSWORD: bundled postgresql -> secretKeyRef to <dep>/password (the
  auth.username user; postgres is standalone here so the replica reuses the same Secret/key).
  External/disabled with operator DB_PASSWORD -> secretKeyRef to the component Secret. With
  postgresql.auth.existingSecret -> that Secret/password.
- MONGO_PASSWORD (only when the component declares it in secrets): bundled mongodb -> secretKeyRef
  to <dep>/mongodb-root-password (the app connects as the root user pix_btg). External/disabled with
  operator MONGO_PASSWORD -> component Secret. With mongodb.auth.existingSecret -> that Secret/mongodb-root-password.
The fail-loud gates above guarantee a credential exists before this emits a component-Secret ref.
On the external path with the component's own useExistingSecrets, the discrete entry is SKIPPED: the
app Secret is not rendered (so a fullname ref would dangle) and the operator's existing Secret already
delivers the key via envFrom. The bundled path always emits the subchart ref, which wins over envFrom
(discrete env beats envFrom), keeping the subchart Secret the single source even when an existing app
Secret is also mounted.
Input (dict): context (root .), component (component key), secretName (component Secret name for the external+inline fallback).
*/}}
{{- define "plugin-br-pix-indirect-btg.infraEnv" -}}
{{- $ctx := .context -}}
{{- $comp := .component -}}
{{- $secretName := .secretName -}}
{{- $pgInternal := eq (include "plugin-br-pix-indirect-btg.postgresInternal" $ctx) "true" -}}
{{- $pgAuth := default dict (index $ctx.Values "postgresql" "auth") -}}
{{- $compSecrets := default dict (index $ctx.Values $comp "secrets") -}}
{{- $usesExisting := eq (include "plugin-br-pix-indirect-btg.compUsesExistingSecret" (dict "context" $ctx "component" $comp)) "true" -}}
{{- if or $pgInternal $pgAuth.existingSecret }}
{{ include "plugin-br-pix-indirect-btg.infraSecretRef" (dict "context" $ctx "subchart" "postgresql" "key" "password" "envName" "DB_PASSWORD") }}
{{ include "plugin-br-pix-indirect-btg.infraSecretRef" (dict "context" $ctx "subchart" "postgresql" "key" "password" "envName" "DB_REPLICA_PASSWORD") }}
{{- else if not $usesExisting }}
- name: DB_PASSWORD
  valueFrom:
    secretKeyRef:
      name: {{ $secretName }}
      key: DB_PASSWORD
- name: DB_REPLICA_PASSWORD
  valueFrom:
    secretKeyRef:
      name: {{ $secretName }}
      key: DB_REPLICA_PASSWORD
{{- end }}
{{- if hasKey $compSecrets "MONGO_PASSWORD" }}
{{- $mongoInternal := eq (include "plugin-br-pix-indirect-btg.mongoInternal" $ctx) "true" -}}
{{- $mongoAuth := default dict (index $ctx.Values "mongodb" "auth") -}}
{{- if or $mongoInternal $mongoAuth.existingSecret }}
{{ include "plugin-br-pix-indirect-btg.infraSecretRef" (dict "context" $ctx "subchart" "mongodb" "key" "mongodb-root-password" "envName" "MONGO_PASSWORD") }}
{{- else if not $usesExisting }}
- name: MONGO_PASSWORD
  valueFrom:
    secretKeyRef:
      name: {{ $secretName }}
      key: MONGO_PASSWORD
{{- end }}
{{- end }}
{{- end }}

{{/*
plugin-br-pix-indirect-btg.dbSecretData — emit DB_PASSWORD / DB_REPLICA_PASSWORD app-Secret data
entries ONLY on the external/disabled postgresql path (operator supplies them inline). On the bundled
path the password lives in the subchart Secret and these emit nothing (avoids double-definition).
Input (dict): context (root .), component (component key).
*/}}
{{- define "plugin-br-pix-indirect-btg.dbSecretData" -}}
{{- $ctx := .context -}}
{{- $comp := .component -}}
{{- $pgAuth := default dict (index $ctx.Values "postgresql" "auth") -}}
{{- $secrets := default dict (index $ctx.Values $comp "secrets") -}}
{{- if and (ne (include "plugin-br-pix-indirect-btg.postgresInternal" $ctx) "true") (not $pgAuth.existingSecret) -}}
DB_PASSWORD: {{ $secrets.DB_PASSWORD | default "" | toString | b64enc | quote }}
DB_REPLICA_PASSWORD: {{ $secrets.DB_REPLICA_PASSWORD | default "" | toString | b64enc | quote }}
{{- end -}}
{{- end }}

{{/*
plugin-br-pix-indirect-btg.mongoSecretData — emit MONGO_PASSWORD app-Secret data entry ONLY on the
external/disabled mongodb path. On the bundled path it lives in the subchart Secret.
Input (dict): context (root .), component (component key).
*/}}
{{- define "plugin-br-pix-indirect-btg.mongoSecretData" -}}
{{- $ctx := .context -}}
{{- $comp := .component -}}
{{- $mongoAuth := default dict (index $ctx.Values "mongodb" "auth") -}}
{{- $secrets := default dict (index $ctx.Values $comp "secrets") -}}
{{- if and (ne (include "plugin-br-pix-indirect-btg.mongoInternal" $ctx) "true") (not $mongoAuth.existingSecret) -}}
MONGO_PASSWORD: {{ $secrets.MONGO_PASSWORD | default "" | toString | b64enc | quote }}
{{- end -}}
{{- end }}

{{/*
================================================================================
VALIDATION HELPERS
================================================================================
These validations run before deployment to ensure critical fields are set.
- ERRORS (fail): Block deployment - used for truly required fields
================================================================================
*/}}

{{/*
Validate required configuration fields
*/}}
{{- define "plugin-br-pix-indirect-btg.validateRequired" -}}
{{- include "plugin-br-pix-indirect-btg.antifraudGuards" . -}}

{{/* ========== REQUIRED FIELDS (Block deployment) ========== */}}

{{/* BTG Configuration - Required */}}
{{- if not .Values.pix.configmap.BTG_BASE_URL }}
{{- fail "\n\nERROR: pix.configmap.BTG_BASE_URL is required. Set your BTG API URL (e.g., https://api.btgpactual.com or https://api.sandbox.developer.btgpactual.com).\n" }}
{{- end }}

{{- if not .Values.pix.configmap.PIX_ISPB }}
{{- fail "\n\nERROR: pix.configmap.PIX_ISPB is required. Set your bank's ISPB (8-digit code).\n" }}
{{- end }}

{{/* Midaz Configuration - Required */}}
{{- if not .Values.pix.configmap.MIDAZ_ORGANIZATION_ID }}
{{- fail "\n\nERROR: pix.configmap.MIDAZ_ORGANIZATION_ID is required. Set your Midaz organization ID.\n" }}
{{- end }}

{{- if not .Values.pix.configmap.MIDAZ_LEDGER_ID }}
{{- fail "\n\nERROR: pix.configmap.MIDAZ_LEDGER_ID is required. Set your Midaz ledger ID.\n" }}
{{- end }}

{{/* Required while the chart renders any Secret that reads them; only all-existing-Secrets frees them */}}
{{- if not (and .Values.pix.useExistingSecrets .Values.inbound.useExistingSecrets .Values.outbound.useExistingSecrets .Values.reconciliation.useExistingSecrets .Values.schedule.useExistingSecrets) }}
{{/* BTG Secrets - Required */}}
{{- if not .Values.pix.secrets.BTG_CLIENT_ID }}
{{- fail "\n\nERROR: pix.secrets.BTG_CLIENT_ID is required. Set your BTG client ID in secrets section.\n" }}
{{- end }}

{{- if not .Values.pix.secrets.BTG_CLIENT_SECRET }}
{{- fail "\n\nERROR: pix.secrets.BTG_CLIENT_SECRET is required. Set your BTG client secret in secrets section.\n" }}
{{- end }}

{{/* HMAC Internal Webhook Secret - Required (shared between pix and inbound) */}}
{{- if not .Values.pix.secrets.INTERNAL_WEBHOOK_SECRET }}
{{- fail "\n\nERROR: pix.secrets.INTERNAL_WEBHOOK_SECRET is required. Set your HMAC internal webhook secret (minimum 32 characters). This value is shared between pix and inbound components.\n" }}
{{- end }}

{{/* Midaz Secrets - Required */}}
{{- if not .Values.pix.secrets.MIDAZ_CLIENT_ID }}
{{- fail "\n\nERROR: pix.secrets.MIDAZ_CLIENT_ID is required. Set your Midaz client ID in secrets section.\n" }}
{{- end }}

{{- if not .Values.pix.secrets.MIDAZ_CLIENT_SECRET }}
{{- fail "\n\nERROR: pix.secrets.MIDAZ_CLIENT_SECRET is required. Set your Midaz client secret in secrets section.\n" }}
{{- end }}

{{/* License - Required unless a signed licence file is mounted (licenseFile.existingSecret) */}}
{{- if not (or .Values.pix.secrets.LICENSE_KEY (include "plugin-br-pix-indirect-btg.licenseSecret" .)) }}
{{- fail "\n\nERROR: pix.secrets.LICENSE_KEY is required unless licenseFile.existingSecret is set. Set your license key in secrets section.\n" }}
{{- end }}
{{- end }}

{{/* Organization IDs - Required */}}
{{- if not .Values.pix.configmap.ORGANIZATION_IDS }}
{{- fail "\n\nERROR: pix.configmap.ORGANIZATION_IDS is required. Set your organization IDs (comma-separated list or 'global' for all organizations).\n" }}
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
Outbound BTG client mTLS — ConfigMap data keys.
Only the enable flag and file PATHS live here (non-secret). The cert material is
mounted from `mtls.secretName` as a read-only volume (see the mtls volume helpers),
so rotating the Secret updates the files in place WITHOUT a pod rollout. The env
vars are static paths, so their values never change on rotation.
`CLIENT_TLS_CA_FILE` is only emitted when `mtls.caFileName` is set (it is optional:
it verifies BTG's server cert, not the CA that issued ours).
*/}}
{{- define "plugin-br-pix-indirect-btg.mtlsConfig" -}}
{{- if .Values.mtls.enabled -}}
{{- $mp := .Values.mtls.mountPath | default "/etc/btg/mtls" -}}
{{- $ca := .Values.mtls.caFileName -}}
{{- if and (not $ca) (index .Values.mtls "ca.crt") -}}{{- $ca = "ca.crt" -}}{{- end -}}
BTG_OUTBOUND_MTLS_ENABLED: "true"
CLIENT_TLS_CERT_FILE: {{ printf "%s/%s" $mp (.Values.mtls.certFileName | default "tls.crt") | quote }}
CLIENT_TLS_KEY_FILE: {{ printf "%s/%s" $mp (.Values.mtls.keyFileName | default "tls.key") | quote }}
{{- with $ca }}
CLIENT_TLS_CA_FILE: {{ printf "%s/%s" $mp . | quote }}
{{- end }}
{{- end -}}
{{- end -}}

{{/*
Outbound BTG client mTLS — checksum of the chart-managed cert material, used as a
pod annotation so a `helm upgrade` that changes the cert triggers a rollout (the
app snapshots the cert at startup, so it needs a restart to pick up a new one).
Only meaningful when the chart creates the Secret (mtls.tls.crt set).
*/}}
{{- define "plugin-br-pix-indirect-btg.mtlsChecksum" -}}
{{- printf "%s|%s|%s" (index .Values.mtls "tls.crt" | default "") (index .Values.mtls "tls.key" | default "") (index .Values.mtls "ca.crt" | default "") | sha256sum -}}
{{- end -}}

{{/*
Outbound BTG client mTLS — pod volume carrying the client cert/key/CA.
Mounted read-only at 0440. With the pod's fsGroup set (see the deployment), kubelet
makes the files root:fsGroup and group-readable, so the non-root app (uid 1000, in
that group) can read them. group-read is accepted by lib-commons v6's certificate
loader (>=6.1.1, forbidden-bits mask 0o027 = group-write + all other bits; group-READ
allowed) — the same way cert-manager/Istio ship keys. No init container, no
PersistentVolume. NOTE: the app snapshots the cert at startup (no hot-reload wired),
so rotating the Secret requires a pod restart.
*/}}
{{/*
Outbound BTG client mTLS — the Secret name. Optional in values: defaults to
"<fullname>-mtls" (matches the chart's naming and is collision-safe). Override
`mtls.secretName` only to consume an externally-managed Secret with a different name.
*/}}
{{- define "plugin-br-pix-indirect-btg.mtlsSecretName" -}}
{{- .Values.mtls.secretName | default (printf "%s-mtls" (include "plugin-br-pix-indirect-btg.fullname" .)) -}}
{{- end -}}

{{- define "plugin-br-pix-indirect-btg.mtlsVolume" -}}
{{- if .Values.mtls.enabled -}}
{{- $ca := .Values.mtls.caFileName -}}
{{- if and (not $ca) (index .Values.mtls "ca.crt") -}}{{- $ca = "ca.crt" -}}{{- end -}}
- name: btg-outbound-mtls
  secret:
    secretName: {{ include "plugin-br-pix-indirect-btg.mtlsSecretName" . }}
    defaultMode: 0440
    # Project only the cert/key (+ optional CA), never other keys the Secret may hold.
    items:
      - key: {{ .Values.mtls.certFileName | default "tls.crt" | quote }}
        path: {{ .Values.mtls.certFileName | default "tls.crt" | quote }}
      - key: {{ .Values.mtls.keyFileName | default "tls.key" | quote }}
        path: {{ .Values.mtls.keyFileName | default "tls.key" | quote }}
      {{- with $ca }}
      - key: {{ . | quote }}
        path: {{ . | quote }}
      {{- end }}
{{- end -}}
{{- end -}}

{{/*
Outbound BTG client mTLS — read-only volumeMount for the cert volume above.
*/}}
{{- define "plugin-br-pix-indirect-btg.mtlsVolumeMount" -}}
{{- if .Values.mtls.enabled -}}
- name: btg-outbound-mtls
  mountPath: {{ .Values.mtls.mountPath | default "/etc/btg/mtls" | quote }}
  readOnly: true
{{- end -}}
{{- end -}}

{{/*
Optional signed licence file: the Secret licenseFile.existingSecret is mounted as a
DIRECTORY (never subPath, so rotations propagate) on every component. The nil-safe
read keeps --reuse-values over old releases working.
*/}}
{{- define "plugin-br-pix-indirect-btg.licenseSecret" -}}
{{- (.Values.licenseFile | default dict).existingSecret | default "" -}}
{{- end -}}

{{- define "plugin-br-pix-indirect-btg.licenseFileEnv" -}}
{{- if include "plugin-br-pix-indirect-btg.licenseSecret" . }}
- name: LICENSE_FILE_PATH
  value: "/etc/lerian/license/license"
{{- end }}
{{- end -}}

{{- define "plugin-br-pix-indirect-btg.licenseFileMount" -}}
{{- if include "plugin-br-pix-indirect-btg.licenseSecret" . }}
- name: license-file
  mountPath: /etc/lerian/license
  readOnly: true
{{- end }}
{{- end -}}

{{- define "plugin-br-pix-indirect-btg.licenseFileVolume" -}}
{{- with include "plugin-br-pix-indirect-btg.licenseSecret" . }}
- name: license-file
  secret:
    secretName: {{ . | quote }}
    items:
      - key: license
        path: license
{{- end }}
{{- end -}}
