<!-- {% raw %} -->
# Helm Upgrade from v11.2.4 to v11.3.0

# Topics

- **[Features](#features)**
  - [1. Application Version Updates](#1-application-version-updates)
  - [2. Break-Glass First-Access Codes](#2-break-glass-first-access-codes)
- **[Configuration Reference](#configuration-reference)**
  - [Break-Glass Configuration](#break-glass-configuration)
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

# Features

### 1. Application Version Updates

This release updates the application versions for the identity and auth services in the plugin-access-manager chart.

| Service | v11.2.4 | v11.3.0 |
|---------|---------|---------|
| Identity | 3.19.0 | 3.21.0 |
| Auth | 3.19.0 | 3.21.0 |
| Chart appVersion | 3.19.0 | 3.21.0 |

**What this means for operators:**

This is a minor version update (v3.19.0 → v3.21.0) for the identity and auth services. The primary new capability is support for break-glass first-access codes, detailed in the section below.

### 2. Break-Glass First-Access Codes

The identity service now supports break-glass first-access codes (introduced in identity 3.21.0), which provide emergency access mechanisms for critical scenarios. This feature requires a new HMAC secret for generating and validating one-time access codes.

**What changed:**

A new secret variable `OTP_HMAC_SECRET` has been added to the identity service configuration, along with startup validation logic that enforces its presence when the break-glass feature is enabled.

**Before (v11.2.4):**

```yaml
identity:
  secrets:
    GOOGLE_DIRECTORY_CLIENT_SECRET: ""
    GOOGLE_DIRECTORY_ENCRYPTION_KEY: ""
```

**After (v11.3.0):**

```yaml
identity:
  secrets:
    GOOGLE_DIRECTORY_CLIENT_SECRET: ""
    GOOGLE_DIRECTORY_ENCRYPTION_KEY: ""
    OTP_HMAC_SECRET: ""
```

**Why this matters:**

- Enables emergency access codes for break-glass scenarios (e.g., when primary authentication is unavailable)
- The identity service **refuses to boot** if `BREAK_GLASS_ENABLED=true` but `OTP_HMAC_SECRET` is not set
- The chart includes validation logic that prevents deployment with invalid configurations
- Changing the secret invalidates all previously issued first-access codes

**Default behavior:**

If you don't specify `OTP_HMAC_SECRET`, it defaults to an empty string. The break-glass feature remains dormant unless you explicitly enable it by setting `BREAK_GLASS_ENABLED=true` in the identity service ConfigMap.

**How to enable break-glass first-access codes:**

**Step 1:** Generate a secure HMAC secret

The secret must be base64-encoded and decode to at least 32 bytes. Generate it using:

```bash
openssl rand -base64 32
```

**Step 2:** Configure the secret and enable the feature

Add the generated secret to your `values.yaml`:

```yaml
identity:
  secrets:
    OTP_HMAC_SECRET: "your-base64-encoded-secret-here"
  configmap:
    BREAK_GLASS_ENABLED: "true"
```

**Step 3:** Upgrade the chart

The chart will validate that:
- `OTP_HMAC_SECRET` is not empty when `BREAK_GLASS_ENABLED=true`
- The secret is not accidentally placed in `identity.configmap` or `identity.extraEnvVars` (which would expose it)

> **Important:** The `OTP_HMAC_SECRET` must be treated as highly sensitive. Store it securely and rotate it according to your security policies. Changing this secret will invalidate all existing first-access codes.

> **Warning:** The identity service will refuse to start if `BREAK_GLASS_ENABLED=true` but `OTP_HMAC_SECRET` is missing or empty. The chart's validation logic will also prevent such a deployment from being released.

> **Note:** For GitOps deployments using ArgoCD with vault plugins, the chart accepts placeholder values like `<path:...#OTP_HMAC_SECRET>` during `helm template` rendering. The actual base64 validation (minimum 32 bytes decoded) is performed by the identity service at boot time.

**Using an existing Secret:**

If you manage secrets externally, you can reference an existing Kubernetes Secret:

```yaml
identity:
  useExistingSecret: true
  existingSecretName: "identity-secrets"
  configmap:
    BREAK_GLASS_ENABLED: "true"
```

Your existing Secret must contain the `OTP_HMAC_SECRET` key:

```yaml
apiVersion: v1
kind: Secret
metadata:
  name: identity-secrets
type: Opaque
data:
  OTP_HMAC_SECRET: <base64-encoded-value>
```

> **Important:** When using `identity.useExistingSecret=true` with `BREAK_GLASS_ENABLED=true`, you must specify `identity.existingSecretName`. The chart validates that the Secret name is provided but cannot verify its contents during offline rendering.

**Validation logic:**

The chart includes comprehensive validation to prevent misconfigurations:

1. **Prevents secret exposure:** The chart fails if `OTP_HMAC_SECRET` is placed in `identity.configmap` or `identity.extraEnvVars` (which render to ConfigMaps)
2. **Enforces secret presence:** When `BREAK_GLASS_ENABLED=true`, the chart fails if:
   - `identity.useExistingSecret=false` and `identity.secrets.OTP_HMAC_SECRET` is empty
   - `identity.useExistingSecret=true` and `identity.existingSecretName` is empty
3. **Recognizes boolean values:** The validation checks for Go's `strconv.ParseBool` true values: `"true"`, `"TRUE"`, `"True"`, `"1"`, `"t"`, `"T"`

**Template changes:**

The identity Secret template now conditionally renders the `OTP_HMAC_SECRET` key:

**Before (v11.2.4):**

```yaml
# templates/identity/secrets.yaml
data:
  {{- with .Values.identity.secrets.GOOGLE_DIRECTORY_CLIENT_SECRET }}
  GOOGLE_DIRECTORY_CLIENT_SECRET: {{ . | b64enc | quote }}
  {{- end }}
  {{- with .Values.identity.secrets.GOOGLE_DIRECTORY_ENCRYPTION_KEY }}
  GOOGLE_DIRECTORY_ENCRYPTION_KEY: {{ . | b64enc | quote }}
  {{- end }}
```

**After (v11.3.0):**

```yaml
# templates/identity/secrets.yaml
data:
  {{- with .Values.identity.secrets.GOOGLE_DIRECTORY_CLIENT_SECRET }}
  GOOGLE_DIRECTORY_CLIENT_SECRET: {{ . | b64enc | quote }}
  {{- end }}
  {{- with .Values.identity.secrets.GOOGLE_DIRECTORY_ENCRYPTION_KEY }}
  GOOGLE_DIRECTORY_ENCRYPTION_KEY: {{ . | b64enc | quote }}
  {{- end }}
  {{- with .Values.identity.secrets.OTP_HMAC_SECRET }}
  OTP_HMAC_SECRET: {{ . | b64enc | quote }}
  {{- end }}
```

The new key is only rendered when `identity.secrets.OTP_HMAC_SECRET` is set, ensuring backward compatibility for deployments that don't use break-glass codes.

# Configuration Reference

### Break-Glass Configuration

Configure break-glass first-access codes for the identity service:

```yaml
identity:
  secrets:
    OTP_HMAC_SECRET: ""
  configmap:
    BREAK_GLASS_ENABLED: "false"
```

| Parameter | Default | Description |
|-----------|---------|-------------|
| `identity.secrets.OTP_HMAC_SECRET` | `""` (empty) | HMAC secret for signing and verifying first-access codes. Must be base64-encoded and decode to at least 32 bytes (e.g., `openssl rand -base64 32`). Required when `BREAK_GLASS_ENABLED=true`. |
| `identity.configmap.BREAK_GLASS_ENABLED` | `"false"` | Enable/disable break-glass first-access codes. When `"true"`, `OTP_HMAC_SECRET` must be set or the identity service will refuse to boot. |

**Example: Enable break-glass with inline secret**

```yaml
identity:
  secrets:
    OTP_HMAC_SECRET: "dGhpcyBpcyBhIHNlY3VyZSAzMi1ieXRlIHNlY3JldCE="
  configmap:
    BREAK_GLASS_ENABLED: "true"
```

**Example: Enable break-glass with existing Secret**

```yaml
identity:
  useExistingSecret: true
  existingSecretName: "identity-secrets"
  configmap:
    BREAK_GLASS_ENABLED: "true"
```

> **Note:** The `OTP_HMAC_SECRET` is only read by the identity service when `BREAK_GLASS_ENABLED=true`. If the feature is disabled, the secret can remain empty without affecting service operation.

> **Important:** Generate the secret using a cryptographically secure method. The example command `openssl rand -base64 32` produces a suitable value. Never use predictable or weak secrets in production.

**Validation behavior:**

The chart performs the following validations at deployment time:

1. If `OTP_HMAC_SECRET` appears in `identity.configmap` or `identity.extraEnvVars`, the deployment fails with:
   ```
   OTP_HMAC_SECRET is sensitive: use identity.secrets.OTP_HMAC_SECRET or identity.useExistingSecret, not identity.configmap or identity.extraEnvVars
   ```

2. If `BREAK_GLASS_ENABLED=true` and `identity.useExistingSecret=false` and `identity.secrets.OTP_HMAC_SECRET` is empty, the deployment fails with:
   ```
   BREAK_GLASS_ENABLED=true needs a non-empty identity.secrets.OTP_HMAC_SECRET (base64 of at least 32 bytes, e.g. openssl rand -base64 32), or identity.useExistingSecret with a Secret containing it; identity refuses to boot without it
   ```

3. If `BREAK_GLASS_ENABLED=true` and `identity.useExistingSecret=true` and `identity.existingSecretName` is empty, the deployment fails with:
   ```
   BREAK_GLASS_ENABLED=true needs identity.existingSecretName when identity.useExistingSecret=true; that Secret must contain OTP_HMAC_SECRET
   ```

# Preview changes before upgrading

```bash
helm diff upgrade plugin-access-manager oci://registry-1.docker.io/lerianstudio/plugin-access-manager -n midaz-plugins --version 11.3.0
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

# Command to upgrade

```bash
helm upgrade plugin-access-manager oci://registry-1.docker.io/lerianstudio/plugin-access-manager -n midaz-plugins --version 11.3.0
```
<!-- {% endraw %} -->
