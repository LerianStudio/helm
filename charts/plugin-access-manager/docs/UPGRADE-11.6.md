<!-- {% raw %} -->
# Helm Upgrade from v11.5.7 to v11.6.0

# Topics

- **[Breaking Changes](#breaking-changes)**
  - [1. Access Lock Configuration Removed](#1-access-lock-configuration-removed)
- **[Configuration Reference](#configuration-reference)**
  - [Removed Access Lock Fields](#removed-access-lock-fields)
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

# Breaking Changes

### 1. Access Lock Configuration Removed

Version 11.6.0 removes the `caradhras.access.lock` and `caradhras.access.keyOnly` configuration fields. The access lock is no longer controlled by the values file — it is now automatically activated when the organization's first seal is created.

**What changed:**

Two fields have been removed from `caradhras.access`:

| Field | v11.5.7 | v11.6.0 |
|-------|---------|---------|
| `caradhras.access.lock` | `false` (default) | **Removed** |
| `caradhras.access.keyOnly` | `false` (default) | **Removed** |

The chart now refuses to render if either field is present in the values file or if the corresponding environment variables (`accessLock`, `accessKeyOnly`) appear in `caradhras.extraEnvVars`.

**Why this matters:**

- **Lock activation is now application-controlled**: The access lock is a security feature that restricts Caradhras operations to cryptographically sealed requests. Previously, operators could enable it via the chart before creating any seals, which would cause all operations to fail. The lock now activates automatically when the first seal is created, ensuring the system is never in an unusable state
- **Values file no longer controls the lock**: Once a seal exists in the database, the lock is permanently on. Removing `lock: true` from the values file will not turn it off
- **Migration path enforced**: The chart detects leftover lock configuration and fails the upgrade with a detailed error message directing operators to the chart README

**Before (v11.5.7):**

Operators could enable the access lock via the values file:

```yaml
caradhras:
  access:
    lock: true
    keyOnly: false
    allowlist: false
    railguard: false
```

**After (v11.6.0):**

The `lock` and `keyOnly` fields are removed. The lock activates automatically when the first seal is created:

```yaml
caradhras:
  access:
    # lock and keyOnly removed - lock activates at first seal
    allowlist: false
    railguard: false
```

**Template changes:**

The chart no longer renders `accessLock` or `accessKeyOnly` environment variables in the Caradhras ConfigMap.

**Before (v11.5.7):**

```yaml
{{- define "plugin-caradhras.accessSwitchOn" -}}
{{- with .Values.caradhras.access }}{{ if or .lock .keyOnly .allowlist .railguard }}true{{ end }}{{ end }}
{{- end -}}

{{- range $k, $on := dict "accessLock" $access.lock "accessKeyOnly" $access.keyOnly "accessAllowlist" $access.allowlist "accessRailguard" $access.railguard "accessIsolatedMigration" $access.isolatedMigration }}
{{- if $on }}
{{ $k }}: "true"
{{- end }}
{{- end }}
```

**After (v11.6.0):**

```yaml
{{- /* accessLock and accessKeyOnly removed from the template */ -}}

{{- range $k, $on := dict "accessAllowlist" $access.allowlist "accessRailguard" $access.railguard "accessIsolatedMigration" $access.isolatedMigration }}
{{- if $on }}
{{ $k }}: "true"
{{- end }}
{{- end }}
```

**Validation changes:**

The chart now validates that lock-related fields are not present:

```yaml
{{- if or $access.lock $access.keyOnly (hasKey $xevAll "accessLock") (hasKey $xevAll "accessKeyOnly") }}
{{- fail "caradhras: the access lock (lock, keyOnly) is no longer a value; the organization's first seal turns it on. Remove it from the values file and run a Caradhras release that locks at the seal (chart README, Access lock)" }}
{{- end }}
```

**Impact on other validations:**

The `auth.initUser.enabled` validation now checks only for `allowlist` and `railguard`:

**Before (v11.5.7):**

```yaml
{{- if include "plugin-caradhras.accessSwitchOn" . }}
{{- fail "auth.initUser.enabled must be false once an access switch is on" }}
{{- end }}
```

**After (v11.6.0):**

```yaml
{{- $access := .Values.caradhras.access | default dict }}
{{- if or $access.allowlist $access.railguard }}
{{- fail "auth.initUser.enabled must be false once an access switch is on" }}
{{- end }}
```

The log level validation now checks only for `mode` and `mds`:

**Before (v11.5.7):**

```yaml
{{- if and (include "plugin-caradhras.accessSwitchOn" .) (has ($xevAll.LOG_LEVEL | default "" | toString | trim | lower) (list "warn" "warning" "error" "dpanic" "panic" "fatal")) }}
{{- fail "caradhras LOG_LEVEL above info drops the access_chain_anchor line; keep it at info or below while an access switch is on" }}
{{- end }}
```

**After (v11.6.0):**

```yaml
{{- if and (or $access.mode $access.mds) (has ($xevAll.LOG_LEVEL | default "" | toString | trim | lower) (list "warn" "warning" "error" "dpanic" "panic" "fatal")) }}
{{- fail "caradhras LOG_LEVEL above info drops the access_chain_anchor line; keep it at info or below while caradhras.access has a mode or an mds payload" }}
{{- end }}
```

**Migration steps:**

> **Important:** This change affects only the chart configuration. The access lock behavior in the Caradhras application is unchanged — it still activates when the first seal is created.

**Step 1: Check your current configuration**

Examine your values file for `caradhras.access.lock` or `caradhras.access.keyOnly`:

```bash
grep -A 5 "caradhras:" values.yaml | grep -E "lock:|keyOnly:"
```

**Step 2: Remove lock-related fields**

If either field is present, remove it from your values file:

```yaml
# Before (v11.5.7)
caradhras:
  access:
    lock: true
    keyOnly: false
    allowlist: false
    railguard: false
    mode: "production"

# After (v11.6.0)
caradhras:
  access:
    # lock and keyOnly removed
    allowlist: false
    railguard: false
    mode: "production"
```

**Step 3: Check extraEnvVars**

If you have set `accessLock` or `accessKeyOnly` in `caradhras.extraEnvVars`, remove them:

```yaml
# Before (v11.5.7)
caradhras:
  extraEnvVars:
    accessLock: "true"
    accessKeyOnly: "false"

# After (v11.6.0)
caradhras:
  extraEnvVars:
    # accessLock and accessKeyOnly removed
```

**Step 4: Verify before upgrading**

Use `helm diff` to confirm the lock-related environment variables are removed from the Caradhras ConfigMap:

```bash
helm diff upgrade plugin-access-manager oci://registry-1.docker.io/lerianstudio/plugin-access-manager --version 11.6.0 -n midaz-plugins -f values.yaml
```

Look for the `accessLock` and `accessKeyOnly` keys in the `plugin-access-manager-caradhras` ConfigMap. They should be absent in the new version.

**For deployments without seals:**

If your deployment has never created a seal (the access lock has never been activated):

1. Remove `lock` and `keyOnly` from your values file
2. Upgrade to v11.6.0
3. The access lock will remain off until you create the first seal

**For deployments with existing seals:**

If your deployment has already created seals (the access lock is active):

1. Remove `lock` and `keyOnly` from your values file
2. Upgrade to v11.6.0
3. The access lock remains active (controlled by the database, not the chart)

> **Note:** The presence of seals in the database determines whether the lock is active. The chart no longer controls this behavior.

**Error message:**

If you attempt to upgrade without removing the lock fields, you will see:

```
caradhras: the access lock (lock, keyOnly) is no longer a value; the organization's first seal turns it on. Remove it from the values file and run a Caradhras release that locks at the seal (chart README, Access lock)
```

**What about allowlist and railguard?**

The `allowlist` and `railguard` switches remain unchanged and continue to work as before:

```yaml
caradhras:
  access:
    allowlist: true  # Still supported
    railguard: true  # Still supported
```

These switches control additional access restrictions and are independent of the lock mechanism.

# Configuration Reference

### Removed Access Lock Fields

The following fields have been removed from `caradhras.access`:

| Field | v11.5.7 Default | v11.6.0 Status | Migration Action |
|-------|-----------------|----------------|------------------|
| `caradhras.access.lock` | `false` | **Removed** | Remove from values file |
| `caradhras.access.keyOnly` | `false` | **Removed** | Remove from values file |

**Remaining access fields (unchanged):**

```yaml
caradhras:
  access:
    # -- Enable allowlist-based access control
    allowlist: false

    # -- Enable railguard access control
    railguard: false

    # -- Access mode: "" | homologation | production
    mode: ""

    # -- Bootstrap keys for initial access setup
    bootstrapKeys: []

    # -- Enable isolated migration mode
    isolatedMigration: false

    # -- MDS (Master Data Seal) configuration
    mds: {}
```

## Preview changes before upgrading

```bash
helm diff upgrade plugin-access-manager oci://registry-1.docker.io/lerianstudio/plugin-access-manager -n midaz-plugins --version 11.6.0
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade plugin-access-manager oci://registry-1.docker.io/lerianstudio/plugin-access-manager -n midaz-plugins --version 11.6.0
```
<!-- {% endraw %} -->
