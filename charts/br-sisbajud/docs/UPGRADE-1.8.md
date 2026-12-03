# Helm Upgrade from v1.7.0 to v1.8.0

- New optional block `aws.rolesAnywhere` (off by default): the IAM Roles Anywhere credential-helper sidecar, for multi-tenant installs outside AWS that read customer credentials from Secrets Manager. When `aws.rolesAnywhere.enabled` is `true` the render also needs `trustAnchorArn`, `profileArn` and `roleArn`, and a Secret named by `certificateSecretName` (default `br-sisbajud-iam-tls`) with `tls.crt` and `tls.key`.
- Nothing to change when you leave it off: the render differs only in the chart version label and the checksum annotations, so the pod restarts once on upgrade.
