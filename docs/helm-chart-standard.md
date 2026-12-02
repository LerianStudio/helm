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

The generator lives in this repository (`.github/scripts/generate-values-schemas`):

Every application chart ships a `values.schema.json` so operator typos at the top level fail Helm's schema validation at render time. The generator below writes the base schema. Many charts add hand-written rules on top of it, such as descriptions, enums and patterns, and `alloy-lerian` keeps its rules in `values.schema.overlay.json`. The generator rewrites every chart's schema and keeps none of these rules, so restore them before you commit. It also writes a schema for the `lerian-common` library chart, which ships none, so delete that file. Regenerate after any change to a chart's top-level `values.yaml` keys or its `Chart.yaml` dependencies:

```sh
cd .github/scripts
go run ./generate-values-schemas --root ../..
```

Policy enforced by the generator:

- The **root** schema is a closed object: `additionalProperties: false` over the chart's actual top-level `values.yaml` keys plus `global` (which Helm always injects). A top-level key the chart does not define fails validation.
- **Third-party subchart blocks** (any `Chart.yaml` dependency name/alias, plus a known set such as `postgresql`/`mongodb`/`valkey`/`rabbitmq`/`auth-database`/`otel-collector-lerian`) are left **opaque**: `type: object, additionalProperties: true`. Their value surface belongs to the dependency, so the chart does not constrain it.
- App component / app config blocks are `type: object, additionalProperties: true` (nested structure is not over-constrained); `secrets`/`configmap` sub-keys are declared as objects when present.
- Top-level scalars are type-checked (string/boolean/integer/number) against their `values.yaml` default. The generator declares no `required` keys.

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
- Running the standard locally against this repository (the validator is the shared composite's Go module):

  ```sh
  HELM="$PWD"   # run from this repository's root
  SWP="$(mktemp -d)"   # a fresh checkout every run, never a stale one
  git clone --depth 1 https://github.com/LerianStudio/shared-workflows-public "$SWP"
  cd "$SWP/src/lint/helm-chart-standard"
  go run ./validate-helm-charts --root "$HELM" --strict \
    --baseline "$HELM/.github/configs/helm-chart-standard-baseline.yaml" --config "$HELM/.github/configs/helm-chart-standard.yml"
  go run ./validate-helm-charts --root "$HELM" --render-gate --charts <chart> \
    --sample-values-dir "$HELM/.github/configs/helm-render-values" --config "$HELM/.github/configs/helm-chart-standard.yml"
  ```
