<!-- {% raw %} -->
# Helm Upgrade from v11.4.4 to v11.5.0

# Topics

- **[Features](#features)**
  - [1. Access Lock Configuration](#1-access-lock-configuration)
  - [2. FIDO MDS3 Attestation Support](#2-fido-mds3-attestation-support)
  - [3. Isolated Installation Migration](#3-isolated-installation-migration)
- **[Configuration Reference](#configuration-reference)**
- **[Template Changes](#template-changes)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

# Features

### 1. Access Lock Configuration

> **Note:** `lock` and `keyOnly` were removed after 11.5.7, and setting either to `true` now fails the render. See "Access lock" in the chart README.

This release introduces a comprehensive access control framework for Caradhras through the new `caradhras.access` configuration block. The access lock system provides four independent switches that control authentication and authorization behavior.

**What changed:**

The chart now accepts a structured `caradhras.access` block with four boolean switches (`lock`, `keyOnly`, `allowlist`, `railguard`), an operational mode, and bootstrap key configuration. These settings render as environment variables on the Caradhras server and migration containers.

**Why this matters:**

Access lock controls enable operators to enforce hardware-backed authentication, IP allowlisting, and other security policies at the Caradhras level. The configuration is validated at render time to prevent startup failures and ensure compatibility with the Caradhras image version.

**Configuration structure:**

```yaml
caradhras:
  access:
    # Boolean switches (default: false for all)
    lock: false
    keyOnly: false
    allowlist: false
    railguard: false
    
    # Operational mode (required when any switch is on)
    mode: ""  # "" | homologation | production
    
    # Bootstrap keys for initial setup
    bootstrapKeys: []
    
    # Isolated installation migration switch
    isolatedMigration: false
    
    # FIDO MDS3 payload (see next section)
    mds: ""
```

**Access switches:**

| Switch | Environment Variable | Purpose |
|--------|---------------------|---------|
| `lock` | `accessLock` | Enables the access lock system |
| `keyOnly` | `accessKeyOnly` | Requires hardware-backed keys for authentication |
| `allowlist` | `accessAllowlist` | Enforces IP allowlist restrictions |
| `railguard` | `accessRailguard` | Activates railguard protection |

**Operational mode:**

When any access switch is enabled, `mode` must be set to one of the accepted values:

| Mode | Description |
|------|-------------|
| `homologation` | Pre-production testing environment |
| `production` | Production environment |

> **Important:** Caradhras refuses to start if any switch is enabled without a valid mode, or if an unknown mode is provided.

**Bootstrap keys:**

The `bootstrapKeys` field accepts exactly zero or two key objects. Each key must contain:

```yaml
caradhras:
  access:
    bootstrapKeys:
      - credentialId: "..."
        publicKey: "..."
        backupEligible: true
        aaguid: "..."
      - credentialId: "..."
        publicKey: "..."
        backupEligible: false
        aaguid: "..."
```

> **Warning:** Caradhras validates the bootstrap keys list at startup. An empty list or a list with exactly two entries is accepted; any other count causes startup failure.

**Version requirements:**

Access lock features require Caradhras server and migrations images >= 2.9.0-beta.7. The chart validates image tags at render time:

```yaml
caradhras:
  image:
    tag: 2.9.0-beta.7  # or later
  migrations:
    image:
      tag: 2.9.0-beta.7  # or later
```

> **Note:** Caradhras 2.8.x and earlier silently ignore access configuration. The chart enforces the version requirement only when access fields are set.

**Example configuration:**

```yaml
caradhras:
  image:
    tag: 2.9.0
  migrations:
    image:
      tag: 2.9.0
  access:
    lock: true
    keyOnly: true
    mode: production
    bootstrapKeys:
      - credentialId: "credential-1"
        publicKey: "public-key-1"
        backupEligible: true
        aaguid: "aaguid-1"
      - credentialId: "credential-2"
        publicKey: "public-key-2"
        backupEligible: false
        aaguid: "aaguid-2"
```

**Validation errors:**

The chart fails the render with detailed error messages when:

1. Any access field is set but image versions are below 2.9.0-beta.7:

```
ERROR: caradhras.access needs Caradhras server and migrations images >= 2.9.0-beta.7 (semver tags); got server 2.8.0, migrations 2.8.0.
```

2. Chart-owned environment variables are set in `extraEnvVars`:

```
caradhras.extraEnvVars.accessLock is chart-owned; use caradhras.access
```

3. Log level is set too high while access switches are on:

```
caradhras LOG_LEVEL above info drops the access_chain_anchor line; keep it at info or below while an access switch is on
```

> **Warning:** The access lock system logs critical audit information at info level. Setting `LOG_LEVEL` to `warn`, `warning`, `error`, `dpanic`, `panic`, or `fatal` suppresses these logs and breaks audit trails.

**Interaction with auth.initUser:**

The initial admin user creation feature (`auth.initUser.enabled`) is incompatible with access lock. The chart refuses to render when both are enabled:

```
auth.initUser.enabled must be false once an access switch is on
```

**Migration steps:**

If you need to enable access lock on an existing installation:

1. Ensure the first admin user already exists (created during initial installation with `auth.initUser.enabled: true`)

2. Disable `auth.initUser.enabled`:

```yaml
auth:
  initUser:
    enabled: false
```

3. Upgrade Caradhras images to 2.9.0-beta.7 or later:

```yaml
caradhras:
  image:
    tag: 2.9.0
  migrations:
    image:
      tag: 2.9.0
```

4. Enable access lock with required configuration:

```yaml
caradhras:
  access:
    lock: true
    mode: production
```

5. Verify the upgrade renders successfully:

```bash
helm template plugin-access-manager oci://registry-1.docker.io/lerianstudio/plugin-access-manager --version 11.5.0 -f values.yaml
```

### 2. FIDO MDS3 Attestation Support

The chart now supports mounting a filtered FIDO Metadata Service (MDS) version 3 payload for hardware authenticator attestation verification.

**What changed:**

A new `caradhras.access.mds` field accepts a JSON string containing a filtered MDS3 payload. When set, the chart creates a ConfigMap and mounts it read-only at `/etc/lerian/attestation/mds.json` on the Caradhras server container.

**Why this matters:**

FIDO MDS3 attestation allows Caradhras to verify that hardware authenticators (security keys, platform authenticators) are genuine and meet security requirements. The filtered payload reduces the mounted data size and limits verification to approved authenticator models.

**Configuration:**

```yaml
caradhras:
  access:
    mds: |
      {
        "legalHeader": "...",
        "no": 123,
        "nextUpdate": "2024-01-01",
        "entries": [...]
      }
```

> **Note:** The `mds` field accepts the raw JSON payload as a string. The chart renders it verbatim into a ConfigMap without validation or transformation.

**Version requirements:**

MDS3 support requires Caradhras server >= 2.9.0-beta.10. The chart validates the server image tag when `mds` is set:

```
ERROR: caradhras.access.mds needs the Caradhras server image >= 2.9.0-beta.10 (semver tag); got 2.9.0-beta.7.
```

> **Important:** Caradhras 2.9.0-beta.7 through 2.9.0-beta.9 silently ignore the MDS file. Only the server reads it; the migrations container does not mount it.

**Generating the filtered payload:**

Use the `caradhras cmd/mds-filter` command to generate a filtered MDS3 payload from the full FIDO Alliance metadata:

```bash
caradhras mds-filter --input fido-mds3.json --output filtered-mds.json --allow-aaguid <aaguid1> --allow-aaguid <aaguid2>
```

Then include the filtered JSON in your values:

```yaml
caradhras:
  image:
    tag: 2.9.0-beta.10
  access:
    mds: |
      {
        "legalHeader": "Retrieval and use of this BLOB indicates acceptance of the appropriate agreement located at https://fidoalliance.org/metadata/metadata-legal-terms/",
        "no": 1,
        "nextUpdate": "2024-12-31",
        "entries": [
          {
            "aaguid": "00000000-0000-0000-0000-000000000000",
            "metadataStatement": {...}
          }
        ]
      }
```

**ConfigMap and volume mount:**

When `mds` is set, the chart creates:

1. A ConfigMap named `<release>-caradhras-attestation` with key `mds.json`
2. A volume mount at `/etc/lerian/attestation` on the Caradhras server container
3. An environment variable `accessMdsFile=/etc/lerian/attestation/mds.json` on the server

**Before (v11.4.4):**

No MDS support existed. Attestation verification was not available.

**After (v11.5.0):**

```yaml
# ConfigMap created when caradhras.access.mds is set
apiVersion: v1
kind: ConfigMap
metadata:
  name: plugin-access-manager-caradhras-attestation
data:
  mds.json: |
    {"legalHeader":"...","no":1,"nextUpdate":"2024-12-31","entries":[...]}

# Volume and mount added to Caradhras Deployment
spec:
  template:
    spec:
      containers:
        - name: caradhras
          volumeMounts:
            - name: attestation
              mountPath: /etc/lerian/attestation
              readOnly: true
          env:
            - name: accessMdsFile
              value: /etc/lerian/attestation/mds.json
      volumes:
        - name: attestation
          configMap:
            name: plugin-access-manager-caradhras-attestation
            items:
              - key: mds.json
                path: mds.json
```

### 3. Isolated Installation Migration

The chart now supports an isolated installation migration mode through the `caradhras.access.isolatedMigration` flag.

**What changed:**

A new boolean flag `caradhras.access.isolatedMigration` renders the environment variable `accessIsolatedMigration=true` on both the Caradhras server container and the `migrate` init container when enabled.

**Why this matters:**

Isolated installations require special migration handling to seed initial data without external dependencies. This flag signals to both the migration runner and the server that isolated-mode initialization should be performed.

**Configuration:**

```yaml
caradhras:
  access:
    isolatedMigration: true
```

**Environment variable rendering:**

| Container | Environment Variable | Source |
|-----------|---------------------|--------|
| Caradhras server | `accessIsolatedMigration=true` | Rendered in ConfigMap, referenced by Deployment |
| `migrate` init container | `accessIsolatedMigration=true` | Rendered directly in Deployment spec |

**Before (v11.4.4):**

No isolated migration support existed.

**After (v11.5.0):**

```yaml
# In caradhras ConfigMap
apiVersion: v1
kind: ConfigMap
metadata:
  name: plugin-access-manager-caradhras
data:
  accessIsolatedMigration: "true"

# In caradhras Deployment
spec:
  template:
    spec:
      initContainers:
        - name: migrate
          env:
            - name: accessIsolatedMigration
              value: "true"
      containers:
        - name: caradhras
          envFrom:
            - configMapRef:
                name: plugin-access-manager-caradhras
```

**Validation:**

The chart prevents setting `accessIsolatedMigration` in `caradhras.migrations.extraEnvVars`:

```
caradhras.migrations.extraEnvVars.accessIsolatedMigration duplicates a chart-owned env of the migrate init container; use the chart value instead
```

# Configuration Reference

The chart now accepts the following new configuration under `caradhras.access`:

| Field | Type | Default | Description |
|-------|------|---------|-------------|
| `lock` | boolean | `false` | Enables the access lock system |
| `keyOnly` | boolean | `false` | Requires hardware-backed keys for authentication |
| `allowlist` | boolean | `false` | Enforces IP allowlist restrictions |
| `railguard` | boolean | `false` | Activates railguard protection |
| `mode` | string | `""` | Operational mode: `""`, `homologation`, or `production` (required when any switch is on) |
| `bootstrapKeys` | array | `[]` | List of exactly zero or two bootstrap key objects with `credentialId`, `publicKey`, `backupEligible`, and `aaguid` fields |
| `isolatedMigration` | boolean | `false` | Enables isolated installation migration mode |
| `mds` | string | `""` | Filtered FIDO MDS3 payload (JSON), mounted at `/etc/lerian/attestation/mds.json` |

**Schema validation:**

The chart's JSON schema now declares `caradhras.access` as an object with `additionalProperties: true`, accepting all fields listed above. Each field has its type constraint enforced at validation time.

**Chart-owned environment variables:**

The following environment variable names are now chart-owned and must not appear in `caradhras.extraEnvVars` or `caradhras.migrations.extraEnvVars`:

- `accessLock`
- `accessKeyOnly`
- `accessAllowlist`
- `accessRailguard`
- `accessMode`
- `accessBootstrapKeys`
- `accessIsolatedMigration`
- `accessMdsFile`

Attempting to set any of these in `extraEnvVars` causes a render failure:

```
caradhras.extraEnvVars.accessLock is chart-owned; use caradhras.access
```

**Migration from extraEnvVars:**

If you previously set any access-related environment variables directly in `extraEnvVars`, migrate them to the structured `caradhras.access` block:

**Before (v11.4.4 or earlier with custom configuration):**

```yaml
caradhras:
  extraEnvVars:
    accessLock: "true"
    accessMode: "production"
```

**After (v11.5.0):**

```yaml
caradhras:
  access:
    lock: true
    mode: production
```

# Template Changes

### Helper template additions

The chart adds four new helper templates in `templates/_helpers.tpl`:

**Before (v11.4.4):**

No access-related helpers existed.

**After (v11.5.0):**

```yaml
{{- define "plugin-caradhras.accessSwitchOn" -}}
{{- with .Values.caradhras.access }}{{ if or .lock .keyOnly .allowlist .railguard }}true{{ end }}{{ end }}
{{- end -}}

{{- define "plugin-caradhras.validateAccessImage" -}}
{{- /* Validates Caradhras image versions when access fields are set */ -}}
{{- end -}}

{{- define "plugin-caradhras.attestationMount" -}}
{{- /* Renders volume mount for MDS file when caradhras.access.mds is set */ -}}
{{- end -}}

{{- define "plugin-caradhras.attestationVolume" -}}
{{- /* Renders ConfigMap volume for MDS file when caradhras.access.mds is set */ -}}
{{- end -}}
```

**Operational impact:**

These helpers centralize access lock validation and volume mount logic. They are called from:

- `templates/caradhras/configmap.yaml` — validates image versions and renders access environment variables
- `templates/caradhras/deployment.yaml` — adds volume mounts and volumes for MDS file
- `templates/auth/init_user.yaml` — prevents enabling `auth.initUser` with access lock

### ConfigMap rendering

The Caradhras ConfigMap now renders access-related environment variables when `caradhras.access` fields are set.

**Before (v11.4.4):**

```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: plugin-access-manager-caradhras
data:
  # Only existing Caradhras configuration
  POSTGRES_HOST: "..."
  # ... other vars
```

**After (v11.5.0):**

```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: plugin-access-manager-caradhras
data:
  # Existing configuration
  POSTGRES_HOST: "..."
  
  # New access lock variables (when enabled)
  accessLock: "true"
  accessKeyOnly: "true"
  accessMode: "production"
  accessBootstrapKeys: '[{"credentialId":"...","publicKey":"...","backupEligible":true,"aaguid":"..."}]'
  accessIsolatedMigration: "true"
  accessMdsFile: "/etc/lerian/attestation/mds.json"
```

### Deployment volume mounts

The Caradhras Deployment now conditionally mounts the attestation ConfigMap when `caradhras.access.mds` is set.

**Before (v11.4.4):**

```yaml
spec:
  template:
    spec:
      containers:
        - name: caradhras
          volumeMounts:
            - name: license
              mountPath: /etc/lerian/license
              readOnly: true
      volumes:
        - name: license
          secret:
            secretName: plugin-access-manager-caradhras-license
```

**After (v11.5.0):**

```yaml
spec:
  template:
    spec:
      containers:
        - name: caradhras
          volumeMounts:
            - name: license
              mountPath: /etc/lerian/license
              readOnly: true
            - name: attestation
              mountPath: /etc/lerian/attestation
              readOnly: true
      volumes:
        - name: license
          secret:
            secretName: plugin-access-manager-caradhras-license
        - name: attestation
          configMap:
            name: plugin-access-manager-caradhras-attestation
            items:
              - key: mds.json
                path: mds.json
```

**Operational impact:**

The attestation volume and mount are added only when `caradhras.access.mds` is set. Existing installations without MDS configuration see no change to their Deployment spec.

### Init container environment

The `migrate` init container now receives `accessIsolatedMigration` when enabled.

**Before (v11.4.4):**

```yaml
initContainers:
  - name: migrate
    env:
      - name: POSTGRES_HOST
        value: "..."
      - name: MIGRATIONS_SKIP_RBAC_CHAIN
        value: "true"
```

**After (v11.5.0):**

```yaml
initContainers:
  - name: migrate
    env:
      - name: POSTGRES_HOST
        value: "..."
      - name: MIGRATIONS_SKIP_RBAC_CHAIN
        value: "true"
      - name: accessIsolatedMigration
        value: "true"
```

**Operational impact:**

The isolated migration flag is rendered directly in the init container's environment, not referenced from the ConfigMap. This ensures the migration runner sees the flag before the server starts.

### Auth init user validation

The `auth.initUser` template now validates that it is not enabled alongside access lock.

**Before (v11.4.4):**

```yaml
{{- if .Values.auth.initUser.enabled }}
{{- if and .Values.auth.initUser.useExistingSecret (not .Values.auth.initUser.adminPasswordSecretName) }}
{{- fail "ERROR: When auth.initUser.useExistingSecret is true, auth.initUser.adminPasswordSecretName must be specified" }}
{{- end }}
# ... version validation
{{- end }}
```

**After (v11.5.0):**

```yaml
{{- if .Values.auth.initUser.enabled }}
{{- if and .Values.auth.initUser.useExistingSecret (not .Values.auth.initUser.adminPasswordSecretName) }}
{{- fail "ERROR: When auth.initUser.useExistingSecret is true, auth.initUser.adminPasswordSecretName must be specified" }}
{{- end }}
{{- if include "plugin-caradhras.accessSwitchOn" . }}
{{- fail "auth.initUser.enabled must be false once an access switch is on" }}
{{- end }}
# ... version validation
{{- end }}
```

**Operational impact:**

Operators cannot enable both `auth.initUser.enabled` and any access lock switch in the same release. The initial admin user must be created before enabling access lock.

### Version validation refinement

The `auth.initUser` version validation now accepts prerelease versions of the minimum required versions.

**Before (v11.4.4):**

```yaml
{{- if not (and (regexMatch $plain $idTag) (semverCompare ">=3.17.0" $idTag) ...) }}
{{- fail (printf "\n\nERROR: auth.initUser.enabled needs identity >= 3.17.0 and Caradhras server and migrations >= 2.1.0 (plain semver tags, no prereleases or digests); got identity %s, caradhras server %s, caradhras migrations %s.\n..." $idTag $srvTag $migTag) }}
{{- end }}
```

**After (v11.5.0):**

```yaml
{{- if not (and (regexMatch $plain $idTag) (semverCompare ">=3.17.1-0 || 3.17.0" $idTag) ...) }}
{{- fail (printf "\n\nERROR: auth.initUser.enabled needs identity >= 3.17.0 and Caradhras server and migrations >= 2.1.0 (semver tags, no digests; a prerelease of 3.17.0 or 2.1.0 itself is refused); got identity %s, caradhras server %s, caradhras migrations %s.\n..." $idTag $srvTag $migTag) }}
{{- end }}
```

**Operational impact:**

The validation now accepts versions like `3.17.1-beta.1` or `2.1.1-rc.1`, but still rejects `3.17.0-beta.1` or `2.1.0-rc.1`. This allows operators to use prerelease versions of later releases while maintaining the minimum version gate.

## Preview changes before upgrading

```bash
helm diff upgrade plugin-access-manager oci://registry-1.docker.io/lerianstudio/plugin-access-manager -n midaz-plugins --version 11.5.0
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade plugin-access-manager oci://registry-1.docker.io/lerianstudio/plugin-access-manager -n midaz-plugins --version 11.5.0
```
<!-- {% endraw %} -->
