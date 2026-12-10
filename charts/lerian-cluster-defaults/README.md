# lerian-cluster-defaults

## Chart Contract

- Chart type: `single-service`
- Required secrets: None for default render. The chart takes no credential.
- Dependency notes: Not used. No subchart and no library chart; the chart renders one StorageClass and nothing else.
- Production overrides: `storageClass.reclaimPolicy: Retain`; `storageClass.provisioner` (and, if needed, `storageClass.parameters`) on any cluster that is not EKS with the EBS CSI driver; `storageClass.name` when a class called `gp3` already exists.
- Source/license: The chart is in `github.com/LerianStudio/helm` (Elastic License 2.0).

Marks one default StorageClass for the volume provisioner the cluster runs.
Without a default, a PersistentVolumeClaim that names no class, which is how
every Lerian product chart writes its claims, stays `Pending` forever.

This is the infra component the Lerian control plane offers when the BYOC
agent's preflight fails `default_storage_class`. Accepting the offer
(`POST /api/stacks/<id>/preflight/repair`) has the agent install this chart,
pinned to a digest, as release `lerian-cluster-defaults` in namespace
`lerian-infra`. It can also be installed by hand or by GitOps like any chart.

## What it renders

One cluster-scoped `storage.k8s.io/v1` StorageClass. No workload, no image, no
CRD, no webhook, no ServiceAccount, Role or ClusterRole. That keeps it inside
the agent's grant: StorageClasses are the one cluster-scoped kind the agent may
write besides namespaces (`charts/agent/templates/rbac.yaml`), and the control
plane's chart scanner flags any other cluster-scoped kind as one the agent
cannot create.

With the defaults it renders the class the EKS foundation documents:

```yaml
apiVersion: storage.k8s.io/v1
kind: StorageClass
metadata:
  name: gp3
  annotations:
    storageclass.kubernetes.io/is-default-class: "true"
provisioner: ebs.csi.aws.com
parameters:
  type: gp3
  encrypted: "true"
reclaimPolicy: Delete
volumeBindingMode: WaitForFirstConsumer
allowVolumeExpansion: true
```

`encrypted: "true"` is stated rather than left to the account's "EBS
encryption by default" setting. `WaitForFirstConsumer` creates each volume in
the zone of the node its pod is scheduled on, so a pod is never stuck on a
volume in another zone.

## Values

| Key | Default | Meaning |
|---|---|---|
| `storageClass.name` | `gp3` | Class name. Fixed, not derived from the release name: a cluster has one default. |
| `storageClass.default` | `true` | Mark the class default. `false` renders a plain class and repairs nothing. |
| `storageClass.provisioner` | `ebs.csi.aws.com` | The CSI driver that creates the volumes. |
| `storageClass.parameters` | `{}` | Laid over `provisionerParameters` for this provisioner. A key here wins; `null` drops a preset key. Values are written as strings. |
| `provisionerParameters` | EBS, GCE PD and Azure Disk presets | Default parameters per provisioner. Only the entry for `storageClass.provisioner` is used. |
| `storageClass.reclaimPolicy` | `Delete` | `Delete` or `Retain`. |
| `storageClass.volumeBindingMode` | `WaitForFirstConsumer` | `WaitForFirstConsumer` or `Immediate`. |
| `storageClass.allowVolumeExpansion` | `true` | Allow growing a claim in place. |
| `storageClass.mountOptions` | `[]` | Passed through. |
| `storageClass.allowedTopologies` | `[]` | Passed through. |
| `storageClass.labels`, `storageClass.annotations`, `commonLabels` | `{}` | Extra metadata. |
| `guards.refuseSecondDefault` | `true` | See [Install-time guards](#install-time-guards). |
| `guards.requireKnownProvisioner` | `true` | See [Install-time guards](#install-time-guards). |

### Production

`reclaimPolicy: Delete` discards the volume with its claim, which suits an
evaluation environment. Production sets `Retain`, so deleting a release does
not take its data with it; a released volume then stays in the cloud account,
billed, until someone deletes it.

```yaml
storageClass:
  reclaimPolicy: Retain
```

### Other clouds

Switching clouds is one value: the provisioner picks its own parameters from
`provisionerParameters`, and no EBS parameter reaches another cloud's class.

| Cloud | `storageClass.provisioner` | Parameters it gets |
|---|---|---|
| EKS | `ebs.csi.aws.com` | `type: gp3`, `encrypted: "true"` |
| GKE | `pd.csi.storage.gke.io` | `type: pd-balanced` |
| AKS | `disk.csi.azure.com` | `skuName: StandardSSD_LRS` |

```yaml
# GKE
storageClass:
  name: lerian-pd-balanced
  provisioner: pd.csi.storage.gke.io
```

GKE (`standard-rwo`) and AKS (`managed-csi`) normally ship a default class
already, so their preflight passes and the repair is not offered there.
Another driver takes its parameters from `storageClass.parameters`. EKS Auto
Mode runs its own driver, `ebs.csi.eks.amazonaws.com`, with no preset here.

## Install-time guards

Both guards read the cluster's StorageClasses with Helm's `lookup`, which the
agent can do because it holds `get` and `list` on them. Under `helm template`,
a client-side dry run, the control plane's chart scanner or a GitOps tool that
only renders, `lookup` answers empty and neither guard can refuse anything.

**`guards.refuseSecondDefault`** fails the install when another class is
already marked default (either spelling of the annotation). With two defaults,
Kubernetes 1.26 and later give a classless claim the most recently created
one, so a second default silently moves where future volumes land. Its own
class is not counted, so an upgrade passes.

**`guards.requireKnownProvisioner`** fails the install when the cluster has
other classes and none of them uses `storageClass.provisioner` or its in-tree
name (`kubernetes.io/aws-ebs` for `ebs.csi.aws.com`, `kubernetes.io/gce-pd`
for `pd.csi.storage.gke.io`, `kubernetes.io/azure-disk` for
`disk.csi.azure.com`). Otherwise an EBS default on a GKE cluster would turn
the red preflight green while every claim still hangs on a driver that is not
there. A cluster with no class at all gives nothing to compare, and the install
proceeds. The guard cannot see whether the CSI driver itself is installed: the
agent holds no read on `csidrivers`.

## A default that is already there

The preflight check passes when **any** class carries
`storageclass.kubernetes.io/is-default-class: "true"` (or the beta spelling),
so the control plane offers this chart only to a cluster with no default at
all. A cluster that already has one, such as `gp2` on an EKS cluster created
before 1.30 and upgraded in place, passes the check and is never offered the
repair. Nothing then needs to change.

To move such a cluster to this class anyway, an operator removes the
annotation from the old default first and then installs this chart:

```bash
kubectl annotate storageclass gp2 storageclass.kubernetes.io/is-default-class-
```

The chart does not do that itself. The agent's grant would allow patching an
existing class, but Helm only changes objects its release owns, and taking
over a class another tool created would make uninstalling this chart delete
it. Installing beside it is what `guards.refuseSecondDefault` refuses.

## Changing a class after install

`provisioner`, `parameters`, `reclaimPolicy` and `volumeBindingMode` are
immutable on a StorageClass, and a `helm upgrade` that changes one of them
fails. Labels, annotations (including the default flag), `mountOptions`,
`allowVolumeExpansion` and `allowedTopologies` upgrade in place. To change an
immutable field, uninstall and install again: volumes already provisioned keep
their own reclaim policy and are not touched.

Uninstalling removes the class, and with it the cluster's default: new
classless claims go `Pending` again until another default exists.

## Install by hand

```bash
helm install lerian-cluster-defaults oci://ghcr.io/lerianstudio/lerian-cluster-defaults \
  --namespace lerian-infra --create-namespace
```

The release namespace only holds Helm's release record; the StorageClass is
cluster-scoped.
