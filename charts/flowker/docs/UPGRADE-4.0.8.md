# Helm Upgrade from v4.0.7 to v4.0.8

## Topics

- **[XSD Validator Volume Mount Fix](#xsd-validator-volume-mount-fix)**
  - [What changed](#what-changed)
  - [Why it matters](#why-it-matters)
  - [Migration steps](#migration-steps)
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## XSD Validator Volume Mount Fix

This patch release adds a writable `/tmp` volume mount to the XSD validator sidecar container to support schema compilation when running with a read-only root filesystem.

### What changed

The XSD validator sidecar container now mounts an in-memory `emptyDir` volume at `/tmp` to provide a writable temporary directory for schema compilation. This change affects both the main API Deployment and the worker Deployment when the XSD validator is enabled.

**Template changes:**

**Before (v4.0.7):**

```yaml
# XSD validator container (excerpt)
- name: xsd-validator
  image: ghcr.io/lerianstudio/xsd-validator:latest
  ports:
    - name: xsd
      containerPort: 8080
      protocol: TCP
  readinessProbe:
    httpGet:
      path: /health
      port: xsd
  resources:
    limits:
      memory: 256Mi
    requests:
      cpu: 50m
      memory: 128Mi
```

**After (v4.0.8):**

```yaml
# XSD validator container (excerpt)
- name: xsd-validator
  image: ghcr.io/lerianstudio/xsd-validator:latest
  ports:
    - name: xsd
      containerPort: 8080
      protocol: TCP
  readinessProbe:
    httpGet:
      path: /health
      port: xsd
  # The schema compile needs a writable /tmp; the rootfs stays read-only.
  volumeMounts:
    - name: xsd-validator-tmp
      mountPath: /tmp
  resources:
    limits:
      memory: 256Mi
    requests:
      cpu: 50m
      memory: 128Mi
```

**Volume definition added:**

```yaml
volumes:
  - name: xsd-validator-tmp
    emptyDir:
      medium: Memory
      sizeLimit: 64Mi
```

The chart also improves the volume declaration logic to ensure the `volumes:` block is rendered when either a license secret or XSD validator is enabled (previously it was only rendered when AWS Roles Anywhere or a license secret was enabled).

### Why it matters

- **Read-only filesystem compatibility**: The XSD validator container performs schema compilation at runtime, which requires write access to `/tmp`. Without this mount, the validator may fail when deployed with security contexts that enforce a read-only root filesystem
- **Memory-backed storage**: The `emptyDir` volume uses in-memory storage (`medium: Memory`) with a 64Mi size limit, ensuring fast access without consuming persistent storage
- **Security posture**: This change enables operators to run the XSD validator with stricter security contexts (e.g., `readOnlyRootFilesystem: true`) without breaking schema compilation functionality
- **Automatic deployment**: The volume is only added when the XSD validator is enabled (`flowker.xsdValidator.enabled: true`), so deployments without the validator are unaffected

### Migration steps

**If you are NOT using the XSD validator** (default configuration):

No action required. The XSD validator is disabled by default, and this change will not affect your deployment.

**If you ARE using the XSD validator** (`flowker.xsdValidator.enabled: true`):

1. Review your current XSD validator configuration:

```yaml
flowker:
  xsdValidator:
    enabled: true
    # ... other settings
```

2. Upgrade to v4.0.8 using the standard upgrade command. The new volume mount will be automatically added to both the API and worker Deployments.

3. After upgrading, verify that the XSD validator containers are running successfully:

```bash
kubectl get pods -n flowker -l app.kubernetes.io/name=flowker
kubectl logs -n flowker -l app.kubernetes.io/name=flowker -c xsd-validator --tail=50
```

4. If you have custom security contexts that enforce `readOnlyRootFilesystem: true`, this upgrade will resolve any previous issues with schema compilation failures.

> **Note:** The in-memory volume uses up to 64Mi of memory per pod. This is in addition to the XSD validator container's memory limits (default: 256Mi limit, 128Mi request). Ensure your nodes have sufficient memory capacity if running many replicas.

> **Important:** If you have custom pod security policies or security contexts that restrict `emptyDir` volumes with `medium: Memory`, you may need to adjust those policies to allow this volume type for the flowker pods.

## Preview changes before upgrading

```bash
helm diff upgrade flowker oci://ghcr.io/lerianstudio/flowker-helm -n flowker --version 4.0.8
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade flowker oci://ghcr.io/lerianstudio/flowker-helm -n flowker --version 4.0.8
```
