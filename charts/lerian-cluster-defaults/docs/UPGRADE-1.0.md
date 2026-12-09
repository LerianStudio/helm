# Helm Upgrade from v0.x to v1.x

## Topics

- **[Overview](#overview)**
- **[Breaking Changes](#breaking-changes)**
- **[Features](#features)**
  - [1. StorageClass Management](#1-storageclass-management)
  - [2. Multi-Cloud Support](#2-multi-cloud-support)
  - [3. Install-Time Guards](#3-install-time-guards)
- **[Configuration Reference](#configuration-reference)**
- **[Migration Steps](#migration-steps)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

Version 1.0.0 is the initial release of the `lerian-cluster-defaults` chart. This chart creates a default StorageClass for clusters that lack one, resolving the BYOC agent's `default_storage_class` preflight check failure. It renders a single StorageClass resource with no workloads, images, CRDs, webhooks, or RBAC, keeping it within the minimal cluster-scoped permissions the BYOC agent holds.

The chart defaults to AWS EKS configuration (gp3 volumes on the EBS CSI driver) but supports GKE, AKS, and other cloud providers through values overrides.

## Breaking Changes

This is the initial release (v1.0.0), so there are no breaking changes from a previous version. However, operators should be aware of the following constraints:

| Constraint | Impact |
|------------|--------|
| Requires Kubernetes 1.26.0+ | Kubernetes 1.26+ resolves multiple default StorageClasses deterministically (newest wins) instead of refusing classless claims |
| Single StorageClass only | The chart creates exactly one StorageClass; it does not manage multiple classes or other cluster resources |
| Fixed class name | The StorageClass name defaults to `gp3` and must not conflict with existing classes in the cluster |

> **Warning:** If your cluster already has a StorageClass named `gp3`, you must set `storageClass.name` to a different value before installing this chart, or Helm will refuse to take over an object another owner created.

## Features

### 1. StorageClass Management

The chart creates a single StorageClass resource with full control over its configuration. The default configuration creates an AWS EBS gp3 StorageClass marked as the cluster default.

**Default StorageClass configuration:**

```yaml
storageClass:
  name: gp3
  default: true
  provisioner: ebs.csi.aws.com
  parameters: {}
  reclaimPolicy: Delete
  volumeBindingMode: WaitForFirstConsumer
  allowVolumeExpansion: true
  mountOptions: []
  allowedTopologies: []
  labels: {}
  annotations: {}
```

| Flag | Default | Description |
|------|---------|-------------|
| `storageClass.name` | `gp3` | The StorageClass name; must not conflict with existing classes |
| `storageClass.default` | `true` | Marks this class as the cluster default via `storageclass.kubernetes.io/is-default-class` annotation |
| `storageClass.provisioner` | `ebs.csi.aws.com` | The CSI driver that provisions volumes; must match a driver running in the cluster |
| `storageClass.parameters` | `{}` | Extra or overriding parameters for the provisioner; merged with `provisionerParameters` |
| `storageClass.reclaimPolicy` | `Delete` | Volume reclaim policy; set to `Retain` for production to preserve data when claims are deleted |
| `storageClass.volumeBindingMode` | `WaitForFirstConsumer` | Creates volumes in the zone of the node the pod lands on |
| `storageClass.allowVolumeExpansion` | `true` | Allows expanding volumes after creation |

> **Important:** The default `reclaimPolicy: Delete` will destroy volumes when their PersistentVolumeClaims are deleted. For production clusters, override this to `Retain`:

```yaml
storageClass:
  reclaimPolicy: Retain
```

### 2. Multi-Cloud Support

The chart includes preset parameters for AWS EKS, Google GKE, and Azure AKS. Switching clouds requires changing only the `provisioner` value; the chart automatically applies the correct parameters for that cloud.

**Preset provisioner parameters:**

```yaml
provisionerParameters:
  # AWS EKS: gp3, encrypted
  ebs.csi.aws.com:
    type: gp3
    encrypted: "true"
  
  # Google GKE: balanced persistent disk
  pd.csi.storage.gke.io:
    type: pd-balanced
  
  # Azure AKS: standard SSD managed disk
  disk.csi.azure.com:
    skuName: StandardSSD_LRS
```

**Example: Configure for GKE**

```yaml
storageClass:
  name: pd-balanced
  provisioner: pd.csi.storage.gke.io
```

**Example: Configure for AKS**

```yaml
storageClass:
  name: managed-premium
  provisioner: disk.csi.azure.com
  parameters:
    skuName: Premium_LRS  # Override preset to use premium SSD
```

**Example: Override preset parameters**

```yaml
storageClass:
  provisioner: ebs.csi.aws.com
  parameters:
    type: gp3
    encrypted: "true"
    iops: "4000"  # Add custom parameter
    throughput: "250"  # Add custom parameter
```

> **Note:** The chart quotes all parameter values automatically (e.g., `3000` becomes `"3000"`), as the StorageClass API requires string values.

### 3. Install-Time Guards

The chart includes two install-time validation checks that run against the live cluster using Helm's `lookup` function. These guards prevent common misconfigurations that would leave the cluster in a broken state.

```yaml
guards:
  refuseSecondDefault: true
  requireKnownProvisioner: true
```

| Flag | Default | Description |
|------|---------|-------------|
| `guards.refuseSecondDefault` | `true` | Refuses installation when another StorageClass is already marked default; prevents silently moving where future volumes land |
| `guards.requireKnownProvisioner` | `true` | Refuses installation when the cluster has other StorageClasses but none use the configured provisioner; prevents creating a default class on a driver that doesn't run |

> **Note:** Guards do nothing under `helm template` or client-side dry runs, as `lookup` returns empty in those contexts. They only evaluate during actual installation when the BYOC agent has `get/list` permissions on StorageClasses.

**Guard behavior examples:**

**Scenario 1: Another default exists**

If the cluster already has a StorageClass marked default:

```bash
# Installation fails with:
# ERROR: StorageClass standard is already the cluster default, so a classless 
# PersistentVolumeClaim already binds and there is nothing to repair. Marking 
# "gp3" default beside it would make Kubernetes hand new claims to whichever 
# default is newest. Remove the default annotation from standard first, or set 
# guards.refuseSecondDefault=false to accept two defaults.
```

**Scenario 2: Provisioner not found**

If the cluster has StorageClasses but none use the configured provisioner:

```bash
# Installation fails with:
# ERROR: no StorageClass in this cluster uses provisioner ebs.csi.aws.com 
# (its classes use: pd.csi.storage.gke.io). A default class on a driver the 
# cluster does not run leaves every claim Pending. Set storageClass.provisioner 
# and storageClass.parameters for this cluster's CSI driver, or set 
# guards.requireKnownProvisioner=false when the driver is installed but no 
# class uses it yet.
```

**Bypass guards when necessary:**

```yaml
guards:
  refuseSecondDefault: false  # Allow multiple defaults
  requireKnownProvisioner: false  # Allow provisioner not yet in use
```

> **Warning:** Disabling guards can result in a cluster where PersistentVolumeClaims remain Pending or bind to unexpected StorageClasses. Only disable guards when you understand the implications.

## Configuration Reference

**Complete values.yaml structure:**

```yaml
# Extra labels applied to all resources
commonLabels: {}

storageClass:
  # The StorageClass name
  name: gp3
  
  # Mark as cluster default
  default: true
  
  # CSI driver provisioner
  provisioner: ebs.csi.aws.com
  
  # Extra or overriding parameters (merged with provisionerParameters)
  parameters: {}
  
  # Volume reclaim policy (Delete or Retain)
  reclaimPolicy: Delete
  
  # Volume binding mode (WaitForFirstConsumer or Immediate)
  volumeBindingMode: WaitForFirstConsumer
  
  # Allow volume expansion
  allowVolumeExpansion: true
  
  # Mount options
  mountOptions: []
  
  # Topology restrictions
  allowedTopologies: []
  
  # Additional labels
  labels: {}
  
  # Additional annotations
  annotations: {}

# Preset parameters per provisioner
provisionerParameters:
  ebs.csi.aws.com:
    type: gp3
    encrypted: "true"
  pd.csi.storage.gke.io:
    type: pd-balanced
  disk.csi.azure.com:
    skuName: StandardSSD_LRS

# Install-time validation guards
guards:
  refuseSecondDefault: true
  requireKnownProvisioner: true
```

## Migration Steps

Since this is the initial release, there is no migration from a previous version. However, operators installing this chart should follow these steps:

### 1. Verify cluster prerequisites

Ensure your cluster meets the requirements:

```bash
# Check Kubernetes version (must be 1.26.0+)
kubectl version --short

# Check for existing default StorageClasses
kubectl get storageclass -o jsonpath='{range .items[?(@.metadata.annotations.storageclass\.kubernetes\.io/is-default-class=="true")]}{.metadata.name}{"\n"}{end}'

# Check available CSI drivers
kubectl get storageclass -o jsonpath='{range .items[*]}{.provisioner}{"\n"}{end}' | sort -u
```

### 2. Determine your cloud provider configuration

Identify which CSI driver your cluster uses and configure the chart accordingly.

**For AWS EKS (default):**

No configuration changes needed; the chart defaults to EKS.

**For Google GKE:**

```yaml
storageClass:
  name: pd-balanced
  provisioner: pd.csi.storage.gke.io
```

**For Azure AKS:**

```yaml
storageClass:
  name: managed-csi
  provisioner: disk.csi.azure.com
```

**For other providers:**

```yaml
storageClass:
  name: your-class-name
  provisioner: your.csi.driver.com
  parameters:
    # Add provider-specific parameters
    key: "value"
```

### 3. Configure for production (optional)

For production clusters, set the reclaim policy to `Retain` to preserve volumes when claims are deleted:

```yaml
storageClass:
  reclaimPolicy: Retain
```

### 4. Handle existing default StorageClasses

If your cluster already has a default StorageClass and you want to replace it with this chart's class:

**Option 1: Remove the existing default annotation**

```bash
# Remove default annotation from existing class
kubectl annotate storageclass <existing-class-name> storageclass.kubernetes.io/is-default-class-
```

**Option 2: Install without marking as default**

```yaml
storageClass:
  default: false
```

Then manually manage which class is default after installation.

### 5. Create values override file

Create a `values.yaml` file with your configuration:

```yaml
# Example for production EKS cluster
storageClass:
  name: gp3
  provisioner: ebs.csi.aws.com
  reclaimPolicy: Retain
  parameters:
    type: gp3
    encrypted: "true"
    iops: "3000"
    throughput: "125"

commonLabels:
  environment: production
  managed-by: lerian
```

## Preview changes before upgrading

```bash
helm diff upgrade lerian-cluster-defaults oci://ghcr.io/lerianstudio/lerian-cluster-defaults --namespace lerian-infra --version 1.0.0 -f values.yaml
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade --install lerian-cluster-defaults oci://ghcr.io/lerianstudio/lerian-cluster-defaults --namespace lerian-infra --version 1.0.0 -f values.yaml --create-namespace
```

> **Note:** Since this is the initial release, use `helm upgrade --install` to install the chart. The `--create-namespace` flag creates the `lerian-infra` namespace if it doesn't exist.
