{{/*
Chart name and version as used by the chart label.
*/}}
{{- define "lerian-cluster-defaults.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Common labels.
*/}}
{{- define "lerian-cluster-defaults.labels" -}}
helm.sh/chart: {{ include "lerian-cluster-defaults.chart" . }}
app.kubernetes.io/name: {{ .Chart.Name }}
app.kubernetes.io/instance: {{ .Release.Name }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
app.kubernetes.io/part-of: lerian
{{- with .Values.commonLabels }}
{{ toYaml . }}
{{- end }}
{{- end }}

{{/*
The StorageClass name, refused when empty.
*/}}
{{- define "lerian-cluster-defaults.storageClassName" -}}
{{- required "\n\nERROR: storageClass.name is required: it is the class every classless PersistentVolumeClaim will bind to." .Values.storageClass.name -}}
{{- end }}

{{/*
isDefault: whether a StorageClass object is marked default, under either
spelling of the annotation. The same test the BYOC agent's default_storage_class
preflight check applies.
*/}}
{{- define "lerian-cluster-defaults.isDefault" -}}
{{- $a := default dict .metadata.annotations -}}
{{- if or (eq (toString (index $a "storageclass.kubernetes.io/is-default-class")) "true") (eq (toString (index $a "storageclass.beta.kubernetes.io/is-default-class")) "true") -}}
true
{{- end -}}
{{- end }}

{{/*
provisionerAliases: the configured provisioner plus the in-tree name the
cluster's own classes may still carry for the same driver (CSI migration keeps
the old provisioner string on classes created before the driver).
*/}}
{{- define "lerian-cluster-defaults.provisionerAliases" -}}
{{- $p := .Values.storageClass.provisioner -}}
{{- $inTree := dict
      "ebs.csi.aws.com" "kubernetes.io/aws-ebs"
      "pd.csi.storage.gke.io" "kubernetes.io/gce-pd"
      "disk.csi.azure.com" "kubernetes.io/azure-disk"
      "cinder.csi.openstack.org" "kubernetes.io/cinder"
      "csi.vsphere.vmware.com" "kubernetes.io/vsphere-volume" -}}
{{- $aliases := list $p -}}
{{- with get $inTree $p }}{{ $aliases = append $aliases . }}{{ end -}}
{{- toJson $aliases -}}
{{- end }}

{{/*
guards: the install-time checks against the live cluster. lookup answers empty
under `helm template` and every client-side dry run, so nothing here can refuse
a render; on a real install the BYOC agent holds get/list on storageclasses,
which is all lookup needs.
*/}}
{{- define "lerian-cluster-defaults.guards" -}}
{{- $name := include "lerian-cluster-defaults.storageClassName" . -}}
{{- $existing := lookup "storage.k8s.io/v1" "StorageClass" "" "" -}}
{{- $items := list -}}
{{- if $existing }}{{ $items = default list $existing.items }}{{ end -}}
{{- $others := list -}}
{{- $otherDefaults := list -}}
{{- $provisioners := list -}}
{{- /* The release's own class counts as evidence that its driver runs (an
upgrade where it is the only class on that driver must pass), but never as
another default. */ -}}
{{- range $items -}}
{{-   $provisioners = append $provisioners .provisioner -}}
{{-   if ne .metadata.name $name -}}
{{-     $others = append $others .metadata.name -}}
{{-     if include "lerian-cluster-defaults.isDefault" . -}}
{{-       $otherDefaults = append $otherDefaults .metadata.name -}}
{{-     end -}}
{{-   end -}}
{{- end -}}
{{- if and .Values.storageClass.default .Values.guards.refuseSecondDefault $otherDefaults -}}
{{-   fail (printf "\n\nERROR: StorageClass %s is already the cluster default, so a classless PersistentVolumeClaim already binds and there is nothing to repair. Marking %q default beside it would make Kubernetes hand new claims to whichever default is newest. Remove the default annotation from %s first, or set guards.refuseSecondDefault=false to accept two defaults." (join ", " $otherDefaults) $name (join ", " $otherDefaults)) -}}
{{- end -}}
{{- if and .Values.guards.requireKnownProvisioner $others -}}
{{-   $aliases := include "lerian-cluster-defaults.provisionerAliases" . | fromJsonArray -}}
{{-   $served := false -}}
{{-   range $provisioners -}}
{{-     if has . $aliases }}{{ $served = true }}{{ end -}}
{{-   end -}}
{{-   if not $served -}}
{{-     fail (printf "\n\nERROR: no StorageClass in this cluster uses provisioner %s (its classes use: %s). A default class on a driver the cluster does not run leaves every claim Pending. Set storageClass.provisioner and storageClass.parameters for this cluster's CSI driver (see the chart README, \"Other clouds\"), or set guards.requireKnownProvisioner=false when the driver is installed but no class uses it yet." .Values.storageClass.provisioner (join ", " (uniq $provisioners))) -}}
{{-   end -}}
{{- end -}}
{{- end }}
