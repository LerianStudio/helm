# Helm Upgrade from v1.8.0 to v1.9.0

This guide covers the upgrade of the `plugin-br-sisbajud` Helm chart from version **1.8.0** to **1.9.0**. This is a minor release that enables multi-tenant support for the permanent block feature with the Mensageria executor mode.

## Table of Contents

- **[Overview](#overview)**
- **[Features](#features)**
  - [1. Multi-Tenant Support for Mensageria Permanent Blocks](#1-multi-tenant-support-for-mensageria-permanent-blocks)
- **[Configuration Reference](#configuration-reference)**
  - [Mensageria Permanent Block Configuration](#mensageria-permanent-block-configuration)
  - [Streaming TLS CA Certificate Requirement](#streaming-tls-ca-certificate-requirement)
- **[Migration Steps](#migration-steps)**
  - [Step 1: Review Multi-Tenant Permanent Block Requirements](#step-1-review-multi-tenant-permanent-block-requirements)
  - [Step 2: Configure Streaming TLS CA Certificate](#step-2-configure-streaming-tls-ca-certificate)
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

Version 1.9.0 removes the single-tenant restriction for the Mensageria permanent block feature, allowing multi-tenant deployments to use permanent blocks with additional configuration requirements.

**Key changes:**

- **Multi-tenant permanent blocks** now supported with Mensageria executor mode (requires application image >= 2.0.0-beta.32, not 2.0.0-rc.1)
- **Streaming TLS CA certificate** now required for multi-tenant permanent blocks even with public CAs
- **Deployment strategy requirement** for multi-tenant permanent blocks (must use `Recreate` strategy)
- **Direct permanent blocks** remain single-tenant only (no change)

**Application version:**

| Chart Version | App Version |
|---------------|-------------|
| 1.8.0 | (varies by deployment) |
| 1.9.0 | (varies by deployment) |

**Migration impact:**

- **No action required** for single-tenant deployments
- **Multi-tenant deployments** with `sisbajud.mensageria.permanentBlockEnabled=true` must upgrade to application image >= 2.0.0-beta.32 (not 2.0.0-rc.1), set `STREAMING_TLS_CA_CERT`, and use `deploymentStrategy.type=Recreate`
- **Direct permanent blocks** (`sisbajud.direct.permanentBlockEnabled`) still require single-tenant mode (no change from v1.8.0)

## Features

### 1. Multi-Tenant Support for Mensageria Permanent Blocks

**What changed:**

The chart now allows `sisbajud.mensageria.permanentBlockEnabled=true` with `global.multiTenant.enabled=true`, removing the single-tenant restriction for the Mensageria executor mode.

**Before (v1.8.0):**

The chart refused to render with both `global.multiTenant.enabled=true` and `sisbajud.mensageria.permanentBlockEnabled=true`:

```
Error: template: plugin-br-sisbajud/templates/_validate.tpl:106:2: executing "plugin-br-sisbajud.validate" at <include $f (dict "msg" ...)>: error calling include: template: plugin-br-sisbajud/templates/_validate.tpl:16:6: executing "plugin-br-sisbajud.fail" at <fail .msg>: error calling fail: sisbajud.mensageria.permanentBlockEnabled is true and requires a single-tenant install (MULTI_TENANT_ENABLED=false): the permanent block is not served multi-tenant (the app refuses the boot otherwise).
```

**After (v1.9.0):**

Multi-tenant permanent blocks are supported with additional requirements:

- Application image >= 2.0.0-beta.32 (not 2.0.0-rc.1)
- `STREAMING_TLS_CA_CERT` must be set (even for public CAs)
- `deploymentStrategy.type=Recreate` (see chart README)

**Why it matters:**

- **Multi-tenant deployments** can now use the Mensageria permanent block feature to handle SISBAJUD "P"/"D" orders
- **Each client** gets its own permanent block switch (one switch per tenant)
- **Streaming integration** is required for all tenants (the permanent result emitter follows the stream)

**Configuration requirements:**

| Requirement | Configuration | Notes |
|-------------|---------------|-------|
| Application image | `sisbajud.image.tag >= 2.0.0-beta.32` | Not 2.0.0-rc.1 (predates multi-tenant support) |
| Streaming TLS CA | `sisbajud.secrets.STREAMING_TLS_CA_CERT` | Required even for public CAs in multi-tenant mode |
| Deployment strategy | `sisbajud.deploymentStrategy.type=Recreate` | See chart README for rationale |
| Streaming enabled | `global.streaming.enabled=true` | Already required in v1.8.0 |
| Streaming brokers | `global.streaming.brokers` | Already required in v1.8.0 |
| Inbound auth | `global.auth.enabled=true` | Already required in v1.8.0 |

**Configuration example:**

```yaml
global:
  multiTenant:
    enabled: true
  
  auth:
    enabled: true
    host: "http://plugin-access-manager-auth.midaz-plugins.svc.cluster.local:4000"
  
  streaming:
    enabled: true
    brokers: "redpanda-0.redpanda.svc.cluster.local:9092,redpanda-1.redpanda.svc.cluster.local:9092"
    tlsEnabled: true
    saslMechanism: "SCRAM-SHA-512"
    saslUsername: "sisbajud-executor"

sisbajud:
  image:
    tag: "2.0.0-beta.32"
  
  deploymentStrategy:
    type: Recreate
  
  mensageria:
    permanentBlockEnabled: true
  
  secrets:
    STREAMING_SASL_PASSWORD: "your-sasl-password"
    STREAMING_TLS_CA_CERT: "<base64-encoded PEM CA certificate>"
```

> **Important:** The direct permanent block (`sisbajud.direct.permanentBlockEnabled`) still requires single-tenant mode. The chart refuses to render with `global.multiTenant.enabled=true` and `sisbajud.direct.permanentBlockEnabled=true`.

## Configuration Reference

### Mensageria Permanent Block Configuration

**Updated documentation:**

The `sisbajud.mensageria.permanentBlockEnabled` flag now supports multi-tenant deployments.

| Setting | v1.8.0 | v1.9.0 |
|---------|--------|--------|
| Multi-tenant support | Single-tenant only | Multi-tenant with image >= 2.0.0-beta.32 |
| Documentation | "needs global.streaming.enabled=true (written) and brokers, global.auth.enabled, single tenant, and the result emitter not false" | "needs global.streaming.enabled=true (written) and brokers, global.auth.enabled, and the result emitter not false. Multi-tenant: one switch for every client, image >= 2.0.0-beta.32 (not 2.0.0-rc.1) and deploymentStrategy.type=Recreate (see the README)" |

**values.yaml excerpt:**

```yaml
sisbajud:
  mensageria:
    # -- MENSAGERIA_PERMANENT_BLOCK_ENABLED (default false). true: permanent block
    #    through the Mensageria. Needs global.streaming.enabled=true (written) and
    #    brokers, global.auth.enabled, and the result emitter not "false".
    #    Multi-tenant: one switch for every client, image >= 2.0.0-beta.32 (not
    #    2.0.0-rc.1) and deploymentStrategy.type=Recreate (see the README).
    permanentBlockEnabled: false
```

**values.schema.json description:**

```
MENSAGERIA_PERMANENT_BLOCK_ENABLED (default false; needs global.streaming.enabled=true written and brokers, inbound auth on and the result emitter not false; multi-tenant also needs image >= 2.0.0-beta.32, not 2.0.0-rc.1). Never turns the stream on.
```

### Streaming TLS CA Certificate Requirement

**What changed:**

The chart now requires `STREAMING_TLS_CA_CERT` for multi-tenant permanent blocks even when using public CAs.

**Before (v1.8.0):**

The chart required `STREAMING_TLS_CA_CERT` only for private CAs:

```
STREAMING_TLS_ENABLED=true is required with STREAMING_ENABLED=true in a production-like environment (the app refuses the boot). Set global.streaming.tlsEnabled=true (+ sisbajud.secrets.STREAMING_TLS_CA_CERT for a private CA).
```

**After (v1.9.0):**

The chart requires `STREAMING_TLS_CA_CERT` for all multi-tenant permanent block deployments:

```
STREAMING_TLS_ENABLED=true is required with STREAMING_ENABLED=true in a production-like environment (the app refuses the boot). Set global.streaming.tlsEnabled=true (+ sisbajud.secrets.STREAMING_TLS_CA_CERT: the app consumers need it even for a public CA).
```

Additionally, the chart now validates that `STREAMING_TLS_CA_CERT` is set when:

- `global.multiTenant.enabled=true`
- `EXECUTOR_PERMANENT_RESULT_EMITTER_ENABLED=true` (follows the stream by default)
- `STREAMING_TLS_ENABLED=true`

**Why it matters:**

Without `STREAMING_TLS_CA_CERT` in multi-tenant mode:

- The pod stays Ready (passes health checks)
- The permanent block balance-change consumer does not start
- No credit is captured for permanent blocks

**Validation error:**

```
Error: template: plugin-br-sisbajud/templates/_validate.tpl:138:2: executing "plugin-br-sisbajud.validate" at <include $f (dict "msg" ...)>: error calling include: template: plugin-br-sisbajud/templates/_validate.tpl:16:6: executing "plugin-br-sisbajud.fail" at <fail .msg>: error calling fail: STREAMING_TLS_CA_CERT is required with STREAMING_TLS_ENABLED=true and the permanent result emitter on, even for a public CA: without it the pod stays Ready and captures no credit. Set sisbajud.secrets.STREAMING_TLS_CA_CERT (or sisbajud.useExistingSecret).
```

**Configuration example:**

```yaml
global:
  multiTenant:
    enabled: true
  
  streaming:
    enabled: true
    brokers: "redpanda.internal:9092"
    tlsEnabled: true

sisbajud:
  secrets:
    STREAMING_TLS_CA_CERT: "<base64-encoded PEM CA certificate>"
```

> **Note:** The CA certificate must be base64-encoded PEM format. Even if your RedPanda/Kafka brokers use a certificate from a public CA (e.g., Let's Encrypt), you must provide the CA certificate in multi-tenant mode with the permanent result emitter enabled.

## Migration Steps

### Step 1: Review Multi-Tenant Permanent Block Requirements

**If you have a multi-tenant deployment** (`global.multiTenant.enabled=true`) **and want to enable Mensageria permanent blocks:**

1. Check your current application image version:

```bash
kubectl get deployment -n sisbajud -l app.kubernetes.io/instance=plugin-br-sisbajud -o jsonpath='{.items[0].spec.template.spec.containers[0].image}'
```

2. If the image tag is < 2.0.0-beta.32 or is 2.0.0-rc.1, upgrade to >= 2.0.0-beta.32:

```yaml
sisbajud:
  image:
    tag: "2.0.0-beta.32"
```

3. Set the deployment strategy to `Recreate`:

```yaml
sisbajud:
  deploymentStrategy:
    type: Recreate
```

> **Important:** The `Recreate` strategy is required for multi-tenant permanent blocks. See the chart README for the rationale (related to consumer group coordination and partition assignment).

4. Enable the Mensageria permanent block:

```yaml
sisbajud:
  mensageria:
    permanentBlockEnabled: true
```

**If you have a single-tenant deployment:**

No action required. The existing configuration continues to work.

**If you have a multi-tenant deployment and do NOT want permanent blocks:**

No action required. Keep `sisbajud.mensageria.permanentBlockEnabled=false` (the default).

### Step 2: Configure Streaming TLS CA Certificate

**If you have a multi-tenant deployment with permanent blocks enabled:**

1. Obtain the CA certificate that issued your RedPanda/Kafka broker certificates (even for public CAs like Let's Encrypt)

2. Base64-encode the PEM certificate:

```bash
cat ca-certificate.pem | base64 -w 0
```

3. Set the CA certificate in your values:

```yaml
sisbajud:
  secrets:
    STREAMING_TLS_CA_CERT: "<base64-encoded PEM CA certificate>"
```

**If you use an existing secret:**

Add the `STREAMING_TLS_CA_CERT` key to your existing secret:

```bash
kubectl create secret generic sisbajud-secret \
  --from-file=STREAMING_TLS_CA_CERT=ca-certificate.pem \
  --dry-run=client -o yaml | kubectl apply -f -
```

Then reference it in your values:

```yaml
sisbajud:
  useExistingSecret: "sisbajud-secret"
```

**If you have a single-tenant deployment:**

No action required unless you are using streaming with TLS and a private CA (same requirement as v1.8.0).

> **Warning:** Without `STREAMING_TLS_CA_CERT` in multi-tenant mode with permanent blocks, the pod will appear healthy but will not capture any credit. The balance-change consumer will fail to start, and you will see errors in the logs.

## Preview changes before upgrading

```bash
helm diff upgrade plugin-br-sisbajud oci://ghcr.io/lerianstudio/plugin-br-sisbajud-helm -n sisbajud --version 1.9.0
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade plugin-br-sisbajud oci://ghcr.io/lerianstudio/plugin-br-sisbajud-helm -n sisbajud --version 1.9.0
```
