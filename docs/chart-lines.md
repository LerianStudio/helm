# Chart lines (maintenance branches)

A **chart line** is a long-lived branch that publishes patches of a chart for an
app version line that the mainline chart has moved past — the chart-side
counterpart of an app repo's `maintenance/vX.Y.x` branch.

Releases from a chart line are cut by [`release.yml`](../.github/workflows/release.yml),
which recognises `maintenance/<chart>-<major>.<minor>.x` and registers it with
semantic-release as a maintenance branch (range and channel `<major>.<minor>.x`).
Patches arrive automatically: an app release flagged as a legacy patch is routed
here by [`app-sync.yml`](../.github/workflows/app-sync.yml) instead of overwriting
the mainline chart.

Use [Create Chart Line](../.github/workflows/create-chart-line.yml) to create one. It is a
caller of the shared [`helm-chart-line`](https://github.com/LerianStudio/shared-workflows-public/blob/main/docs/helm-chart-line.md)
workflow, which holds the logic.
The rest of this document explains what that automation does and why each step
exists, so a manual intervention can follow the same rules.

## The binding is `appVersion`, not the branch number

`helm-update-chart` resolves which chart line serves an app line by scanning
stable chart tags and reading their `appVersion`. The chart's own version is
whatever the chart line happens to be — the two numbers do **not** have to match,
and usually do not:

| App line | Chart line | Why |
|---|---|---|
| `1.7.x` (pix-indirect-btg) | `3.4.x` | chart tracked the app, so `3.4.0` already carried `appVersion 1.7.6` |
| `1.10.x` (pix-direct-jd) | `1.2.x` | chart was frozen at `1.2.1-beta.11`, eight app minors behind |

So the question "which chart line serves app `X.Y`?" is answered by looking for a
stable chart tag whose `appVersion` is in `X.Y`, never by matching version numbers.

## Rules a chart line must satisfy

Each of these was learned by breaking it.

### 1. Branch name must carry the chart **directory** name

`release.yml` parses `<chart>` out of the branch name and restricts the release
matrix to it. A branch named after the product instead of the directory resolves
to a chart that does not exist, the matrix comes out empty and nothing is ever
released.

`hotfix/pix-btg-3.4.x` has this defect: it resolves to `pix-btg`, while the chart
directory is `plugin-br-pix-indirect-btg`. It released once, in July 2026, before
the parser existed.

### 2. The branch must be cut from a **tag inside its own range**

semantic-release refuses a maintenance branch whose reachable release falls
outside the branch range:

```
EINVALIDMAINTENANCEMERGE The release `3.0.0` on branch
`hotfix/plugin-br-pix-direct-jd-1.10.x` cannot be published as it is out of range.
Only releases within the range >=1.10.0 <1.11.0 can be merged into the maintenance branch
```

That is what makes a "1.10.x chart line" impossible when no `1.10.x` chart release
exists: cutting from `main` brings `main`'s release with it. Cut from the highest
stable tag of the target chart line instead.

### 3. The chart line must differ from the mainline chart line

If the resolved chart line equals the line of the chart on `base_branch`,
`helm-update-chart` treats the payload as a regular mainline update and writes to
`main` — the very thing the routing exists to prevent. A line can only be
"legacy" relative to a mainline that has moved on.

### 4. `.github/` must come from `main`

The pipeline is whatever is committed **on the branch**: the release that fires on
a chart line branch is that branch's `release.yml`, and the checks that run on a PR
targeting it are that branch's workflows. A tree from an old tag predates chart
lines entirely — its release only triggered on `main`/`develop`, so a push would
publish nothing.

Two of the workflows trigger on chart **tag** pushes, so a missing file costs
behaviour silently rather than loudly: `helm-upgrade-doc` and `gptchangelog`.

### 5. `Chart.lock` must be committable

The root `.gitignore` ignores `Chart.lock` and re-includes it with
`!charts/*/Chart.lock`. An old tree may carry only the ignore line, in which case
`helm dependency update` generates the lock and git quietly refuses to add it,
leaving the `dependency-lock` violation in place.

### 6. The chart standard gate applies to the whole tree

`helm-chart-standard` validates every chart with `--strict`, and `--strict` fails on
any violation **and** on any baseline entry — the baseline on `main` is `violations: []`,
so there is no dispensation to grant. A tree from an old tag carries every other
chart frozen too, and today's standard is charged against all of them: seeding the
`1.2.x` line reported **251 violations across 7 charts** on a PR that moved two lines.

Until the gate is scoped to the charts a PR touches, a chart line has to be pruned
to its own chart — which is what `scope_to_chart` does. With the gate scoped, the
flag can be turned off and lines can keep the full snapshot, matching
`hotfix/pix-btg-3.4.x`.

Pruning has a consequence worth stating: **a pruned chart line must never be merged
into `main`**, or it deletes every other chart. Chart lines are not merged back;
releases are cut from them.

### 7. The chart's own violations still have to be fixed

Pruning removes other charts' debt, not the line's own. Seeding `1.2.x` left 19
violations in `plugin-br-pix-direct-jd` — standards introduced after the chart was
frozen. Fixing them changed deploy behaviour: placeholder credentials
(`template-default-secret`, `default-credential`) had been making a default install
work by accident, and removing them means both sides of the database credential must
now be set explicitly. Whoever seeds a line owns that call and should document it in
the chart README, as that line does.

## Root metadata

The root `README.md` carries the version matrix of every product. On a chart line
the other entries are frozen and therefore wrong, so they are removed and only the
line's own section is kept. Keep the `### <Chart Name>` heading intact:
`update-chart-version-readme` finds the section by the chart name normalised to
spaces (`plugin-br-pix-direct-jd` → `plugin br pix direct jd`) and the release
commits `README.md` as a semantic-release asset.

The root `CHANGELOG.md` is left alone. Nothing on the line updates it — the release
config has no changelog plugin — so it is frozen history rather than a stale fact.
