# helm-install-values

Per-chart values for `helm-install-test.yml`, layered **on top of**
`../helm-render-values/<chart>.yaml` — never instead of it. A chart that already
has render values does not repeat them here; only the delta belongs in this file.

Verified layering, for the record: given a render file setting `MIDAZ_BASE_URL` and
an install file setting `resources.requests`, the install produces the reduced
requests *and* keeps the configmap value from the render file.

## These are written as charts break, not up front

Nobody can reliably guess what a service needs to reach Ready — that lives in the
application, not in the chart. So this directory starts empty and fills in as the
gate finds real failures:

1. A chart fails the install test.
2. The run prints `kubectl describe` and container logs for every pod that did not
   start, plus a pointer back here.
3. Derive the fix from that output and add `<chart>.yaml`.

Do **not** pre-populate this directory by guessing. A file that looks plausible and
is wrong costs more than no file, because the next failure gets read as "the fixture
is already there, so it must be a chart defect".

One file here did not come from a failing run: `product-console.yaml`, which points
the chart's pinned `namespaceOverride` at the gate's own release namespace. A green
run was the problem. The chart deliberately leaves the MongoDB password unwired when
the console and the bundled database land in different namespaces, which is what
`-n it-<chart>` produced, so the gate installed an arm no default install takes and a
renamed Secret key would have reached an operator with every check green. Choosing
which SUPPORTED topology the gate installs is allowed, and belongs here with the
reason written in the file.

## What belongs here

- env the workload reads at boot but the template does not require
- credentials for a bundled subchart, when the app needs them to connect
- `resources.requests` trimmed to fit a single-node cluster
- `replicaCount: 1`
- optional components switched off — nothing that has no business starting in CI
- the supported topology an operator installs, when the gate's `-n it-<chart>` would
  otherwise install a different one and the difference skips a code path

## Mode variants

A chart that supports more than one topology (single-tenant and multi-tenant, say)
can have one extra file per additional mode: `<chart>.<mode>.yaml`. Its presence is
the declaration; there is no other switch.

- The gate installs the chart once with `<chart>.yaml` (the default install), then
  once more per mode file, each with its own release and namespace. It runs the same
  sequence each time: install, Ready, PR-to-PR upgrade.
- The release is `<chart>-<mode>` and the namespace is `it-<chart>-<mode>`. A mode
  file that pins the namespace points `namespaceOverride` at that name. The mode name
  is a DNS label: lowercase letters, digits and `-`.
- A mode file is layered on top of `../helm-render-values/<chart>.yaml` in place of
  `<chart>.yaml`; `<chart>.yaml` is not part of a mode install. So the mode file
  holds everything the mode needs beyond the render values, and repeats what it uses
  from `<chart>.yaml`: the license placeholder, and the namespace pin aimed at its
  own namespace (`it-<chart>-<mode>`).
- The `origin/main` to PR upgrade runs for a mode only when that mode's file already
  exists on `origin/main`. A mode that is new in the PR has no baseline.
- A change to a mode file puts its chart in scope, like a change to `<chart>.yaml`.
- Any variant failing fails the chart. The allow-list names a variant as
  `<chart>.<mode>`; a line `<chart>` covers the default install only. Placeholders
  and the CI license (next section) work the same in a mode file.

## License-gated charts

A product that refuses to boot without a Lerian license gets the placeholder
`"IT_LICENSE_KEY"` (quoted, as a value) where its chart takes the license key, plus
`ORGANIZATION_IDS: "global"` where the app needs one. Each key comes from the
repository secret `HELM_CI_LICENSE_KEY_<CHART>` (chart name upper-cased, `-` as `_`;
one key per app, production gateway). A new license-gated chart needs both the
secret and its `"<chart dir>": toJSON(secrets.HELM_CI_LICENSE_KEY_<CHART>)` entry in
the `CHART_LICENSE_KEYS` map that `helm-install-test.yml` passes to the shared
workflow, whose `install-test.sh` writes it over the placeholder. Without the key,
the placeholder itself reaches the gateway and is refused, so the chart keeps its
allow-list line until a run with its key reaches Ready. A fork pull request does
not run the install test at all: the job is skipped.

A chart that bundles a second licensed product takes a second placeholder, e.g.
`"IT_LICENSE_KEY_CARADHRAS"` in `plugin-access-manager`, filled from the repository
secret `HELM_CI_LICENSE_KEY_CARADHRAS` (one key issued for that product).

## What does not

Do not use these files to paper over a chart defect. If a chart cannot install
because the chart itself is wrong, that is the finding: fix the chart, or record it
in `../helm-install-test-allow-failure.txt` with a one-line reason and leave the
gate reporting it as a known failure.

A chart with no file here is installed with its render values alone, or with chart
defaults when it has none.
