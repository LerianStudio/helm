# Helm Chart Standard

The Helm chart standard moved to LerianStudio/shared-workflows-public, where the validator that enforces it lives too:
**[LerianStudio/shared-workflows-public · docs/helm-chart-standard.md](https://github.com/LerianStudio/shared-workflows-public/blob/main/docs/helm-chart-standard.md)**.

This page stays so the references in this repository's charts and comments keep resolving. Each section below is a link to the same section there.

## Chart Types

See [Chart Types](https://github.com/LerianStudio/shared-workflows-public/blob/main/docs/helm-chart-standard.md#chart-types).

## Single-Service Tree

See [Single-Service Tree](https://github.com/LerianStudio/shared-workflows-public/blob/main/docs/helm-chart-standard.md#single-service-tree).

## Multi-Component Tree

See [Multi-Component Tree](https://github.com/LerianStudio/shared-workflows-public/blob/main/docs/helm-chart-standard.md#multi-component-tree).

## Naming Rules

See [Naming Rules](https://github.com/LerianStudio/shared-workflows-public/blob/main/docs/helm-chart-standard.md#naming-rules).

## Values Contract

See [Values Contract](https://github.com/LerianStudio/shared-workflows-public/blob/main/docs/helm-chart-standard.md#values-contract).

## Secret Policy

See [Secret Policy](https://github.com/LerianStudio/shared-workflows-public/blob/main/docs/helm-chart-standard.md#secret-policy).

## Single-Source Infra Secrets

See [Single-Source Infra Secrets](https://github.com/LerianStudio/shared-workflows-public/blob/main/docs/helm-chart-standard.md#single-source-infra-secrets).

## Security Defaults

See [Security Defaults](https://github.com/LerianStudio/shared-workflows-public/blob/main/docs/helm-chart-standard.md#security-defaults).

## values.schema.json

See [values.schema.json](https://github.com/LerianStudio/shared-workflows-public/blob/main/docs/helm-chart-standard.md#valuesschemajson).

## README Contract

See [README Contract](https://github.com/LerianStudio/shared-workflows-public/blob/main/docs/helm-chart-standard.md#readme-contract).

## Chart Contract

See [Chart Contract](https://github.com/LerianStudio/shared-workflows-public/blob/main/docs/helm-chart-standard.md#chart-contract).

## Validation

See [Validation](https://github.com/LerianStudio/shared-workflows-public/blob/main/docs/helm-chart-standard.md#validation).

## KEDA Autoscaling

See [KEDA Autoscaling](https://github.com/LerianStudio/shared-workflows-public/blob/main/docs/helm-chart-standard.md#keda-autoscaling).

## This repository

- Exceptions to the standard: [`.github/configs/helm-chart-standard.yml`](../.github/configs/helm-chart-standard.yml), one entry per waiver with its reason.
- Static baseline: [`.github/configs/helm-chart-standard-baseline.yaml`](../.github/configs/helm-chart-standard-baseline.yaml).
- Sample render values: [`.github/configs/helm-render-values/`](../.github/configs/helm-render-values/).
- A chart's own render contract: helm-unittest suites under `charts/<chart>/tests/`.
