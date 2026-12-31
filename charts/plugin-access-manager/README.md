# Plugin Access Manager Helm Chart

## Chart Contract

- Chart type: `multi-component`
- Required secrets: `identity.secrets.LICENSE_KEY` and `auth.secrets.LICENSE_KEY` (auth and identity refuse to boot with an empty key; each is optional when `auth.licenseFile.existingSecret` / `identity.licenseFile.existingSecret` names a Secret holding a signed licence file under the key `license`, mounted as a read-only directory at `/etc/lerian/license`; file mode needs an image on lib-license-go v5), `caradhras.secrets.LICENSE_KEY`, `caradhras.useExistingSecret` or `caradhras.licenseFile.existingSecret` (a Secret holding a signed licence file under the key `license`, mounted as a read-only directory at `/etc/lerian/license` on the server and its `migrate` init container; needs an image on lib-license-go v5; Caradhras needs its own key, issued for the `caradhras` product; the chart fails to render without it unless `caradhras.image.tag` is a semver tag below 2.0.0; 2.0.0 prereleases need the key), and `auth.initUser.adminPassword` when `auth.initUser.enabled` uses a generated Secret (or select an external Secret with `auth.initUser.useExistingSecret=true` and `auth.initUser.adminPasswordSecretName`). app-lerian's client secret is `auth.secrets.AUTHORIZER_CLIENT_SECRET` when set, else the value already kept in the cluster, else, on a fresh install only, a generated one (kept across upgrades and reinstalls; an upgrade that finds neither fails the render; needs Caradhras >= 2.4.0-beta.4; applies to a new Caradhras database only: an install whose database already exists must set `auth.secrets.AUTHORIZER_CLIENT_SECRET`, or `auth.useExistingSecret`, to the secret app-lerian already holds, and to change it must rotate it with Caradhras `POST /api/regenerate-application-secret?id=admin/app-lerian`, then update the value and restart auth, identity and Caradhras in the same window; the generated one lives in Secret `<auth fullname>-app-client-secret`, e.g. `pam-auth-app-client-secret`, key `AUTHORIZER_CLIENT_SECRET` (when the value is provided, the `<release>-identity` Secret also carries it, for the console-admin-reconciler), and Console, plugin-fees and Tenant Manager must be given that same value). GitOps/ArgoCD installs, or any renderer without cluster access (`helm template`), must set `auth.secrets.AUTHORIZER_CLIENT_SECRET` or `auth.useExistingSecret`: a render that cannot read the cluster refuses to generate one, because a generated secret would change on every render; `auth.useExistingSecret` reads it from the key `AUTHORIZER_CLIENT_SECRET` of that Secret. `auth.secrets.DB_PASSWORD` is single-sourced from the `<release>-auth-database` Secret this chart keeps for the bundled database (read via `secretKeyRef`) and is only required when the database is **external** (`auth-database.external=true`/disabled) without an `auth-database.auth.existingSecret` override — in that case install fails loud if it is unset. With `identity.configmap.GOOGLE_DIRECTORY_ENABLED: "true"`, also `identity.secrets.GOOGLE_DIRECTORY_CLIENT_SECRET` and `identity.secrets.GOOGLE_DIRECTORY_ENCRYPTION_KEY` (or the same two keys in the Secret named by `identity.existingSecretName`). With `identity.extraEnvVars.BREAK_GLASS_ENABLED: "true"`, also `identity.secrets.OTP_HMAC_SECRET` (or the same key in the Secret named by `identity.existingSecretName`).
- Dependency notes: Uses local PostgreSQL/Valkey dependencies for auth services unless external services are configured.
- Production overrides: Provide authorizer and database credentials through chart secrets or existing Secrets where supported; override identity/auth/caradhras image tags, ingress, resources, and persistence. When `ENV_NAME` is not `development`, `staging` or `local`, reach Caradhras over https (`caradhras.ingress` with a public-CA certificate) and set `auth.configmap.AUTHORIZER_ADDRESS` and `identity.configmap.AUTHORIZER_ADDRESS` to that same `https` URL; the chart refuses to render the combinations it can detect (see [Production: reach Caradhras over HTTPS](#production-reach-caradhras-over-https)).
- External bootstrap Secret: needed only for an organization Caradhras has never initialized; create it before identity starts (changes or late creation require an identity rollout restart). An initialized organization needs no password.
- Initial admin: with `auth.initUser.enabled` in single-tenant mode, identity >= 3.17.0 calls Caradhras >= 2.1.0 `ensure-first-admin`. Caradhras creates the first Console admin (`admin`, in `admin-group`) only for an organization never initialized: one that did not exist when migration 000029 ran and never had a non-internal user. Deleting every user never re-seeds it. The render refuses `auth.initUser.enabled` with older tags and with digests; a prerelease tag above the threshold (for example `3.23.0-rc.6`) is accepted, while prereleases of `3.17.0` and `2.1.0` themselves stay refused. One upgrade can roll all three: identity keeps retrying, unready, until Caradhras 2.1.0 answers. Identity always authenticates as `app-lerian` (the client auth uses, with the same secret), which Caradhras trusts by default; do not change `identity.configmap.AUTHORIZER_CLIENT_ID`. The former `caradhras-user-init` post-install Job and its image, timeout and resource keys are gone; leftover keys are ignored. The `-init-user` Secret is no longer a hook, so it stays after install. Treat any account seeded by the Caradhras image as existing state: verify and rotate bootstrap credentials through the supported authenticated flow.
- Caradhras 2.x: moving to Caradhras 2.x is one-way. Its migrations move the database forward, and a 1.8.x Caradhras pod then refuses to start. Back up the Caradhras database before the upgrade: restoring that backup is the only way back to 1.x.
- Legacy upgrade: if a failed legacy install left its generated bootstrap Secret behind, inspect the namespace, release, Secret name and `helm.sh/hook` metadata to confirm it is that obsolete hook resource. Remove only that generated bootstrap Secret before upgrading, and provide the intended password or external Secret selection. Never remove an external Secret, database Secret or account data for this step.
- Source/license: Source is in `github.com/LerianStudio/helm`; license is Elastic License 2.0.

> **Uninstall keeps the identity data.** `helm uninstall` leaves the bundled database volume (`data-<release>-auth-database-0`) and its password Secret (`<release>-auth-database`), so a reinstall under the same release name opens the same users, organizations and applications with the same password. This chart, not the Bitnami subchart, owns that Secret: it takes `auth-database.auth.password` when set, else the Secret already in the namespace, else a new random password. Deleting the data is a separate, manual step: delete that PVC and that Secret together (the Valkey volume `valkey-data-<release>-valkey-primary-0`, sessions and cached tokens only, is left too). Deleting only the Secret resets nothing: a reinstall generates a new password that the kept data never learned.

### Retire the initial admin credential

1. Rotate the initial admin password through the authenticated password-change flow. Verify a new login succeeds with the replacement and a new login with the old password is refused before proceeding.
2. Set `auth.initUser.enabled: false`, clear `auth.initUser.adminPassword` from desired values, and remove all independent `ADMIN_PASSWORD`, `ADMIN_EMAIL` and `ADMIN_DISPLAY_NAME` injections, including from Secrets and ConfigMaps supplied through `envFrom`. Disabling the chart setting alone does not remove those independent injections.
3. Apply the change through the existing deployment process. A Helm upgrade removes the formerly generated Secret when it is absent from the new release manifest; a render alone does not prove live removal. With Argo CD `prune: false`, removing that generated resource requires a separately authorized, targeted prune. Never prune an external or database Secret, or delete account data.
4. Confirm the identity rollout, a new login with the replacement password, and absence of the formerly generated Secret. An externally managed bootstrap Secret remains client-owned and is never rendered or deleted by this chart.

This retires the chart's bootstrap inputs, not the account. Leaving only `ADMIN_EMAIL` or `ADMIN_DISPLAY_NAME` keeps the startup check enabled; on Caradhras >= 2.1.0 identity stays ready for an initialized organization and stays unready only for a never-initialized organization without a password; on an older Caradhras any leftover `ADMIN_*` keeps identity 3.17.0 unready (404), and the render does not check them. Helm release history and backups may retain old values; this procedure does not purge them.

This helm chart installs [Plugin Access Manager](https://docs.lerian.studio/en/platform/access-manager) for Midaz, a high-performance ledger.

---

## Access Manager 3.24.4

From Access Manager `3.24.4` on, a saved IP allowlist with at least one entry
always applies to people: password, second factor, SSO, passkey, session refresh
and `POST /v1/authorize`. An organization can no longer keep a list and leave it
off for people. Machine tokens (`api`) stay a separate choice, and an empty list
restricts nobody.

Treat it as a breaking change even though the version is a patch. An organization
that saved a list and left it off for people starts refusing everyone outside it
about a minute after the upgrade, without saving anything.

Before upgrading from an earlier version:

1. Find the organizations with a list that is off for people: on the running
   version, `GET /v1/security/ip-allowlist` answers `entries` with values and
   `scopes` without `console`. Confirm the addresses with their owner, or empty
   the list. An integration that signs in with a person's user name and password
   counts as a person.
2. Open the security page of Product Console as an ordinary user and check that
   the current address it shows is the person's real one. If it is private or a
   pod address, set the `TRUSTED_PROXIES` of the Product Console chart first.
3. Check that `auth.configmap.TRUSTED_PROXIES`,
   `identity.configmap.TRUSTED_PROXIES` and the `TRUSTED_PROXIES` of the Tenant
   Manager and of every product cover the network Product Console calls them
   from. In an organization with a list, a wrong value in `auth` or in Product
   Console refuses every sign-in and session refresh, from a listed address or
   not. A wrong value in any other service makes it answer `403` `AUT-0021` to
   the calls of Product Console.
   An empty value in `auth` or in any other service but Product Console gives no
   error: `auth` lets those calls through without checking the list. So confirm
   the value itself, not the absence of `403`.
4. Upgrade the chart. If you pin image tags, move `auth` and `identity` together.
   Do not change a list during the rollout, and reload every open security page
   after it.
5. Only then upgrade to a Product Console without the switch that turned the list
   off for people. Until that upgrade the switch does nothing: it says the list
   is off, and it comes back on.

If people are locked out, fix or empty the list with
`PUT /v1/security/ip-allowlist`. An administrator on a listed address can do it.
So can a machine credential with the `editor` role: from any address when `api` is
off, from a listed one when it is on. The break-glass account cannot: it holds no
role.

To roll back, pin the previous `auth.image.tag` and `identity.image.tag` together.
Lists not saved on `3.24.4` go back to what they did before within about a minute;
a list saved on `3.24.4` stays on for people.

---

## Caradhras 2.8.2

From Caradhras `2.8.2` on, e-mail is no longer a second factor. A person enrolls
only the authenticator app or a passkey, and `POST /api/mfa/setup/initiate` and
`POST /api/mfa/setup/enable` refuse `mfaType` `email`. Whoever holds only e-mail
codes sets up the app at the next password or SSO sign-in, right after the e-mail
code; until then a token refresh answers `invalid_grant`. Whoever holds the app
and e-mail signs in with the app code only: the e-mail code no longer works for
them. People with only the app, only a passkey or no second factor are unchanged.

Before upgrading from an earlier version:

1. Update what signs people in, first. Product Console must be `3.2.0` or later.
   Any other client that signs people in through Caradhras must answer
   `requiredMfa` with an enrollment screen, also in an organization that requires
   no second factor. A client without that screen leaves the person unable to
   sign in.
2. Tell the people whose only second factor is e-mail to install an authenticator
   app, and the people who hold both to check that their app still works. Without
   the app they need a recovery code or an administrator.
3. Keep a second administrator who can sign in: an administrator can remove
   another person's lost factor. The break-glass account is off by default
   (`BREAK_GLASS_ENABLED`).
4. Change the MFA items right before the upgrade. Read those of every
   organization, and of every person who has their own list (it replaces the
   organization's). Where `email` is `Required`, make `app` `Required` instead.
   Where a list names `email` and not `app`, add `app` with the same rule. A
   `Required` `app` takes effect at once: the earlier versions already send
   whoever lacks the app to enroll it at the next sign-in. A list left without
   `app` makes a pod of the earlier version refuse the enrollment until the
   rollout ends.
5. Upgrade the chart. If you pin image tags, move `auth` and `identity` to
   `3.24.3` or later next, and Caradhras last. Moved before step 4, they offer an
   app that the earlier Caradhras refuses.

To roll back, pin the previous `caradhras.image.tag` first and keep the lists of
step 4. Apps already enrolled keep working.

---

## Caradhras 2.7.0

Chart 11.4.1 is the first to deploy Caradhras `2.7.0`. Chart versions 11.3.3 to 11.4.0
deployed `2.6.1`, 11.3.1 and 11.3.2 deployed `2.6.0`, and 11.0.0 to 11.3.0
deployed `2.1.0`. Caradhras `2.1.0` refuses a permission declaration that
carries `scope.reach`, answering `422`. The product then boots, but its new
permissions never reach the Access Manager. Products that publish
`scope.reach`: PIX JD 1.8.0+, Bank Transfer 3.7.0+, Midaz 4.5.0+,
Reporter 4.11.0+, Flowker 1.7.0+ and Lender 4.1.0+. Caradhras `2.2.0` and later
accept it.

Since `2.6.1`, Caradhras answers unknown routes and disallowed methods with
`404` and `405` as `application/problem+json` (it was `text/plain`), so clients
that parsed the old body must read the problem+json one. It also adds
`Strict-Transport-Security` and `Permissions-Policy` response headers.

Caradhras `2.7.0` changes what clients may send and what the database may hold.
Before upgrading from `2.6.x`:

1. Resolve shared contacts. Inside one organization, an email (in any letter
   case) and a phone with its country code now belong to one user, soft-deleted
   users included. Migration `000046` adds a unique index for each, and the
   `migrate` init container refuses a database that already holds a shared
   value, logging only a count per organization. The new pod then keeps
   restarting its init container while the old one keeps serving, and the
   rollout completes once the values are unique. To list them:

   ```sql
   select owner, lower(email), count(*) from "user"
     where email <> '' group by owner, lower(email) having count(*) > 1;
   select owner, phone, coalesce(country_code, ''), count(*) from "user"
     where phone <> '' group by owner, phone, coalesce(country_code, '')
     having count(*) > 1;
   ```

   Keep each value on one user: delete the other users or change their value,
   and delete the rows of soft-deleted users that still hold one. SCIM writes
   now refuse an email or phone another user holds, and an LDAP sync skips such
   a user, so check your identity provider's provisioning for duplicates too.

   The check is a read that runs before the indexes are built, while the
   `2.6.x` pods still accept writes, and on `2.6.x` several paths write emails
   and phones without a uniqueness check. Until the rollout ends, pause SCIM,
   LDAP sync and user imports, hold admin user edits and email MFA enrolment,
   and pick a low-traffic window, since a sign-in through an identity provider
   can fill an empty email too. A duplicate written in that gap, or a lock timeout while the index builds,
   fails `000046` itself and leaves the schema chain dirty at version 46. Then
   no Caradhras pod boots, old or new, and removing the duplicate does not
   recover it: the chain has to be reset to version 45 by hand, so contact
   Lerian before retrying.
2. Move any sign-out that sends `GET /api/logout` without `id_token_hint` to a
   sign-out with the signed-in user's `id_token_hint` (a browser navigation to
   `GET /api/logout?id_token_hint=...`, with `post_logout_redirect_uri` if
   wanted). That hintless `GET` now answers `400` `CRDH-0003` and ends nothing.
   A hintless `POST /api/logout` ends the session only when it comes from
   Caradhras's configured `origin` or its own host. From another origin it ends
   nothing: an allow-listed origin gets `200` and any other origin gets `403`.
   With a hint and no redirect, `POST` now
   answers `revokedAccessTokenHashes` in `data` (it was `null`) and `GET` adds
   the same field to its body. It lists the SHA-256 (hex) of each access token
   the sign-out ended, so a client that parses that answer must accept it.
3. Send a credential with `GET /api/get-application` and
   `GET /api/get-provider` (a signed-in session, a bearer token or an
   application's client id and secret), and sign the user in before sending an
   `mfaSetup` code. Anonymous calls are refused.
4. Stop using dynamic client registration (`/api/oauth/register`), the anonymous
   sign-up (`POST /api/signup`) and the account-link mode of the provider
   login, which are removed. If registration was on, delete each self-registered
   client with `POST /api/delete-application`, naming `owner`, `name` and
   `organization`, as an administrator of the `built-in` organization.
5. Review permissions, denies in particular. Group members are read by exact
   group name, a rule applies the fields it stores without re-parsing them as
   CSV, and a role accepts group ids only as `owner/name`. Check organizations,
   groups and users whose names contain a comma, a double quote or a line feed,
   groups whose names end with a carriage return, organizations whose names
   start with white space, rules whose stored values contain quotes or commas,
   and roles that name a group without its owner. These list the candidate
   groups and users (wider than the change):

   ```sql
   select owner, name from "group" where owner ~ E'[,"\n\r]'
     or owner !~ '^[[:alnum:]]' or name ~ E'[,"\n\r]';
   select owner, name from "user" where owner ~ E'[,"\n\r]'
     or owner !~ '^[[:alnum:]]' or name ~ E'[,"\n\r]';
   ```
6. Send PEM certificates. `add-cert` and `update-cert` refuse anything that is
   not a PEM certificate, and `add-application` and `update-application` refuse
   an `admin` certificate without a private key.

The templates no longer carry a fallback Caradhras tag. An empty
`caradhras.image.tag` with no legacy `auth.backend.image.tag` now fails the
render instead of deploying the version the template held, and so does an empty
`caradhras.ui.image.tag` with the UI enabled. Leave both tags unset to take the
defaults in `values.yaml`. A `helm upgrade --reuse-values` from an earlier chart
with the UI enabled reuses values that predate `caradhras.ui.image`, so pass
`--set caradhras.ui.image.tag=1.4.0` (or use `--reset-then-reuse-values`).

Moving from `2.1.0` or older to `2.7.0` takes the steps above and these:

1. Upgrade the Console to `3.8.0` or later first.
2. Back up the Caradhras database. Its migrations cannot be rolled back.
3. Run the pre-upgrade checks in the Migration column of Caradhras
   `docs/breaking-changes.md`.
4. Users of the `built-in` organization sign in only through an identity
   provider: password, LDAP, email code and passkey are refused. Link a provider
   to them before the upgrade. Machine callers on API keys or
   `client_credentials` are unchanged.
5. After the upgrade, restart every product that publishes its permissions. A
   product publishes them only at boot, and a `422` is not retried.

---

## Startup validation

- **JWKS over HTTPS.** Outside `development`, `staging` or `local`, auth and
  identity must reach Caradhras over `https`; the chart refuses to render the
  combinations the application would refuse to boot, and names every failing
  component in one error. What is checked and what is skipped (images below
  `3.3.0`, identity loopback, auth with service discovery) is in
  [Production: reach Caradhras over HTTPS](#production-reach-caradhras-over-https).
- **MFA.** `auth.configmap.MFA_ENABLED` (or its legacy `extraEnvVars` form) requires
  `auth.secrets.MFA_SECRET` when the chart creates the Secret. With
  `auth.useExistingSecret=true`, provide `auth.existingSecretName` and ensure the
  existing Secret has a non-empty `MFA_SECRET`. Offline rendering checks the
  reference, not Secret contents. Never put `MFA_SECRET` in `extraEnvVars`, which
  writes a ConfigMap. Do not disable MFA to work around missing configuration.
- **Chart-owned keys.** Put `ENV_NAME` and `AUTHORIZER_ADDRESS` in each component's
  `configmap`, and identity's auth switch in `identity.configmap.AUTH_ENABLED`, not in
  `extraEnvVars`: they are already emitted and duplicate YAML keys are refused. Set
  `AUTH_M2M_JWKS_URL` in one place only.
- **Google Workspace directory (identity 3.12.0+).** With
  `identity.configmap.GOOGLE_DIRECTORY_ENABLED: "true"`, the chart refuses to render
  unless `GOOGLE_DIRECTORY_CLIENT_ID` and `GOOGLE_DIRECTORY_REDIRECT_URL` are set in
  `identity.configmap`, and `GOOGLE_DIRECTORY_CLIENT_SECRET` and
  `GOOGLE_DIRECTORY_ENCRYPTION_KEY` (at least 32 bytes) in `identity.secrets`. With
  `identity.useExistingSecret=true` it checks only that `identity.existingSecretName`
  is set; add the two secret keys to that Secret yourself. The two secret keys are
  refused in `identity.configmap` and `identity.extraEnvVars`; the plain keys must be
  quoted strings in `extraEnvVars`. Unset, none of the five keys is rendered.
- **Break-glass first-access codes (identity 3.21.0+).** With
  `identity.extraEnvVars.BREAK_GLASS_ENABLED: "true"`, the chart refuses to render
  unless `identity.secrets.OTP_HMAC_SECRET` is set: base64 that decodes to at least
  32 bytes, e.g. `openssl rand -base64 32`. The chart checks only that it is not
  empty, so an argocd-vault-plugin placeholder renders; identity checks the
  decoded length at boot. Changing it invalidates every first-access code already
  issued. With `identity.useExistingSecret=true` it checks only that
  `identity.existingSecretName` is set; add `OTP_HMAC_SECRET` to that Secret
  yourself. The key is refused in `identity.configmap` and `identity.extraEnvVars`.
  Unset, it is not rendered.
- These checks validate chart-visible settings only; they do not certify an
  end-to-end upgrade, TLS trust, licenses, or existing users' MFA recovery paths.
  See the [9.5.8 upgrade guide](docs/UPGRADE-9.5.8.md) before rollout.

Run the offline regression suite in `tests/` from the repository root. It needs
Helm 3 and PyYAML, no cluster:

```bash
helm dependency build charts/plugin-access-manager
python3 charts/plugin-access-manager/tests/test_startup_contract.py
```

## Install Plugin Access Manager Helm Chart:

To install Plugin Access Manager using Helm, run the following command:

```console
$ helm install plugin-access-manager oci://registry-1.docker.io/lerianstudio/plugin-access-manager --version <> -n midaz-plugins --create-namespace
```

This will create a new namespace called midaz-plugins if it doesn't already exist and deploy the Plugin Access Manager Helm chart.

After installation, you can verify that the release was successful by listing the Helm releases in the midaz-plugins namespaces:

```console
$ helm list -n midaz-plugins
```

---
## Managed Cloud (`global.cloud`)

Point this chart at a managed-cloud environment (AWS/GCP/Azure) instead of the
bundled in-cluster Postgres/Redis with one knob:

```yaml
global:
  cloud: "aws"   # aws | gcp | azure — leave unset for the bundled dev topology
  datastores:
    postgres: { host: "my-rds.example.com", user: "access_manager" }
    redis: { host: "my-elasticache.example.com", port: "6379" }
  env:
    name: "production"
  multiTenant:
    enabled: false
  observability:
    enabled: true

# Disable the bundled in-cluster datastores — otherwise they still deploy
# alongside the managed ones above (wasted resources, confusing topology).
auth-database:
  enabled: false
valkey:
  enabled: false

# ENV_NAME "production" also needs an https AUTHORIZER_ADDRESS, or the render
# fails. Caradhras serves plain http, so publish it through an internal ingress
# with a public-CA certificate and point both AUTHORIZER_ADDRESS at that URL
# (see "Production: reach Caradhras over HTTPS" below):
caradhras:
  secrets:
    LICENSE_KEY: "CHANGE_ME"
  ingress:
    enabled: true
    className: "nginx"            # use an internal-only class: this exposes the Caradhras admin panel and API
    hosts:
      - host: caradhras.example.com
        paths:
          - path: /
            pathType: Prefix
    tls:
      - secretName: caradhras-tls   # create it before the install (or let cert-manager issue it), public-CA certificate
        hosts:
          - caradhras.example.com

# auth.secrets.DB_PASSWORD is normally single-sourced from the bundled
# database's Secret. With both datastores disabled above, supply the managed
# instances' credentials explicitly (or set auth.useExistingSecret and
# identity.useExistingSecret to true and point auth.existingSecretName and
# identity.existingSecretName at pre-created Secrets with the same keys).
# LICENSE_KEY is required for auth and identity: both refuse to boot with an empty
# one. Caradhras 2.x needs its own LICENSE_KEY (above).
auth:
  configmap:
    AUTHORIZER_ADDRESS: "https://caradhras.example.com"
  secrets:
    LICENSE_KEY: "CHANGE_ME"
    DB_PASSWORD: "CHANGE_ME"
    REDIS_PASSWORD: "CHANGE_ME"
    # Set to the value app-lerian already holds; see Required secrets.
    AUTHORIZER_CLIENT_SECRET: "CHANGE_ME"
identity:
  configmap:
    AUTHORIZER_ADDRESS: "https://caradhras.example.com"
  secrets:
    LICENSE_KEY: "CHANGE_ME"
    REDIS_PASSWORD: "CHANGE_ME"
```

`global.cloud` sets the connection TOPOLOGY (TLS, SSL mode) for every mask
below; only the ENDPOINTS (host/port/user) still come from `global.datastores`
— a cloud preset can't know your RDS host. A native
`{auth,identity}.configmap.<KEY>` always overrides any mask.

Copy `values-template.yaml` as your starting point — it documents every
`global.*` mask with a working example. `values.yaml` is the full
power-user reference; `values.schema.json` validates it.

---
## Telemetry switch (`ENABLE_TELEMETRY`)

Auth and identity read `ENABLE_TELEMETRY` from `global.observability.enabled` (default `true`). **Caradhras does not: it is opt-in through its own key only, `caradhras.configmap.ENABLE_TELEMETRY`, default `"false"`, and `global.observability.enabled` is ignored for it.** With telemetry on, lib-observability copies the 4xx `problem.detail` onto the server span, and caradhras puts user identifiers in that detail (login names, and username plus display name on a refused SSO). Installs that already set `global.observability.enabled: true` must not start exporting those on upgrade, so caradhras stays off until it stops putting identifiers in 4xx details.

When switched on, logs and metrics go out over OTLP as well as traces, and sampling is 100%; set `OTEL_TRACES_SAMPLER` through `caradhras.extraEnvVars` to tune it.

The chart also renders `OTEL_RESOURCE_SERVICE_NAME` (`caradhras`), `OTEL_LIBRARY_NAME` (the binary's own default) and `OTEL_EXPORTER_OTLP_ENDPOINT` (empty; the container env wins when the collector is on), because the chart standard requires them; with telemetry off they change nothing at runtime. `OTEL_RESOURCE_DEPLOYMENT_ENVIRONMENT` is rendered only from an explicit source, in this order: `caradhras.extraEnvVars.ENV_NAME` or `ENVIRONMENT_NAME`, `caradhras.configmap.ENV_NAME`, `global.env.name` (or set the key itself in `caradhras.configmap`). With none of them set it is omitted and caradhras uses its own environment. A key already present in `caradhras.extraEnvVars` is not rendered a second time. `caradhras.configmap.ENV_NAME` only feeds that attribute; it does not become `ENV_NAME` in the pod.

---
## Plaintext OTEL to the node-local collector (`ALLOW_INSECURE_OTEL`)

With `otel-collector-lerian.enabled` on (the default), the auth, identity and caradhras containers ship telemetry to the collector on their own node at `$(HOST_IP):4317`, in plaintext. lib-observability refuses a plaintext exporter in production unless `ALLOW_INSECURE_OTEL` carries a reason, so the chart sets that variable on each of the three containers. For each component, the value resolves in this order:

1. `<component>.configmap.ALLOW_INSECURE_OTEL` (`auth`, `identity` or `caradhras`)
2. `global.observability.allowInsecureOtel`, one value for the whole environment
3. the default reason, `node-local collector on the pod's own node`

`null` counts as unset. An empty string or `"false"` is an explicit refusal, and the app then refuses the plaintext exporter in production. The component ConfigMap carries the configmap value, or else the global one, so the setting also reaches the app when the node-local collector is off and you point at an explicit plaintext endpoint.

A key in `<component>.extraEnvVars` is the legacy route, and the chart then adds no container entry of its own for that component (the key reaches the app through the ConfigMap). The chart's own Secrets render a fixed key list, so there is no Secret route. With `useExistingSecret: true` the chart cannot see the Secret, so the container entry overrides any `ALLOW_INSECURE_OTEL` held there; set `<component>.configmap.ALLOW_INSECURE_OTEL` instead. This needs `lerian-common-helm` 2.7.0 or later, which the chart depends on.

## Configuring Ingress for Different Controllers

This chart has no top-level `ingress:` block: a top-level `ingress.*` value is ignored and renders no Ingress. Each exposed component has its own block, with the same shape (`enabled`, `className`, `annotations`, `hosts`, `tls`):

| Component | Values key | Service port | Host derived from `global.ingress.domain` |
| --- | --- | --- | --- |
| Auth | `auth.ingress` | `auth.service.port` (`4000`) | none: set `hosts` |
| Identity | `identity.ingress` | `identity.service.port` (`4001`) | none: set `hosts` |
| Caradhras (API and admin panel) | `caradhras.ingress` | `8000` | `caradhras.<domain>` |
| Caradhras UI (needs `caradhras.ui.enabled`) | `caradhras.ui.ingress` | `caradhras.ui.service.port` (`8080`) | `caradhras.<domain>` |

Ingresses are off by default. `global.ingress.annotations` applies to every Ingress. `global.ingress` `className`, `tls` and `domain` apply only to `caradhras.ingress` and `caradhras.ui.ingress`. `auth.ingress` and `identity.ingress` ship their own `className`, `tls` and `hosts` defaults, and a per-component value always wins, so set those three per component. With `global.ingress.domain` set and no explicit `hosts`, the Caradhras host is `caradhras.<domain>`. The caradhras UI Ingress derives the same `caradhras.<domain>` host as `caradhras.ingress`, so give one of them explicit `hosts` when you enable both.

**Keep Caradhras internal.** `caradhras.ingress` and `caradhras.ui.ingress` must be internal only, on an internal
load balancer or a private network, never internet-facing. On AWS ALB that means `alb.ingress.kubernetes.io/scheme: internal`.
Only the Access Manager (auth and identity) and operators call Caradhras; organization admins and end users go through
the Access Manager and never reach Caradhras directly. The [https rule](#production-reach-caradhras-over-https) still
holds: a public-CA certificate does not need an internet-facing load balancer.

- **Note:** Before configuring Ingress, ensure that you have an Ingress Controller installed in your cluster. The Ingress Controller is responsible for managing external access to the services. Examples of popular Ingress Controllers include NGINX, AWS ALB, and Traefik.

The examples below configure `auth.ingress`; use the same keys under `identity.ingress`, `caradhras.ingress` or `caradhras.ui.ingress`.

### NGINX Ingress Controller
To use the **NGINX Ingress Controller**, configure the `values.yaml` as follows:

```yaml
auth:
  ingress:
    enabled: true
    className: "nginx"
    # Annotations are key-value pairs read by the controller.
    # See more https://github.com/kubernetes/ingress-nginx/blob/main/docs/user-guide/nginx-configuration/annotations.md
    annotations: {}
    hosts:
      - host: auth.example.com
        paths:
          - path: /
            pathType: Prefix
    tls:
      - secretName: auth-tls  # Ensure this secret exists or is managed by cert-manager
        hosts:
          - auth.example.com
```

---

### AWS ALB (Application Load Balancer)
For **AWS ALB Ingress Controller**, use the following configuration:

```yaml
auth:
  ingress:
    enabled: true
    className: "alb"
    annotations:
      alb.ingress.kubernetes.io/scheme: internal  # Use "internet-facing" for public ALB
      alb.ingress.kubernetes.io/target-type: ip   # Use "instance" if targeting EC2 instances
      alb.ingress.kubernetes.io/group.name: "access-manager"  # Group ALB resources under this name
      alb.ingress.kubernetes.io/healthcheck-path: "/health"  # Auth health check path
      alb.ingress.kubernetes.io/listen-ports: '[{"HTTP": 80}, {"HTTPS": 443}]'  # Listen on HTTP and HTTPS
    hosts:
      - host: auth.example.com
        paths:
          - path: /
            pathType: Prefix
    tls: []  # TLS is managed by the ALB using ACM certificates
```

---

### Traefik Ingress Controller
For **Traefik**, configure the `values.yaml` as follows:

```yaml
auth:
  ingress:
    enabled: true
    className: "traefik"
    annotations:
      traefik.ingress.kubernetes.io/router.entrypoints: "web, websecure"  # Entrypoints defined in Traefik
      traefik.ingress.kubernetes.io/router.tls: "true"  # Enable TLS for this route
    hosts:
      - host: auth.example.com
        paths:
          - path: /
            pathType: Prefix
    tls:
      - secretName: auth-tls  # Ensure this secret exists and contains the TLS certificate
        hosts:
          - auth.example.com
```

## Pod Spreading (`global.scheduling.spread`)

Every Deployment of this chart (auth, identity, caradhras, and the caradhras UI when `caradhras.ui.enabled=true`) renders
`topologySpreadConstraints` from the `lerian-common` spread preset. The default is
**soft** (`ScheduleAnyway`) across nodes, so replicas of the same
component are spread across nodes (e.g. spot nodes)
whenever possible, but a pod is never left `Pending` because of it.

Zone spreading is **off** by default (`zone: ""`). When scoring a soft spread, the
scheduler skips every node that lacks the `topology.kubernetes.io/zone` label, so on
clusters without zone labels (bare-metal, k3s) a zone constraint silently cancels the
node spread. Turn it on (`zone: ScheduleAnyway`) where every node carries zone labels
(EKS, GKE, AKS).

```yaml
global:
  scheduling:
    spread:
      enabled: true            # master switch
      hostname: ScheduleAnyway # kubernetes.io/hostname: ScheduleAnyway | DoNotSchedule | "" (off)
      zone: ""                 # topology.kubernetes.io/zone: same values (off by default)
      maxSkew: 1               # integer >= 1
      minDomains: 0            # DoNotSchedule constraints only; 0 = off
      nodeTaintsPolicy: ""     # Honor | Ignore | "" (Kubernetes default Ignore)
auth:
  spread: { hostname: DoNotSchedule }  # field-level override of the global preset
  topologySpreadConstraints: []        # raw list; non-empty replaces the preset entirely
```

On EKS + Karpenter use a hard node spread:

```yaml
global:
  scheduling:
    spread:
      hostname: DoNotSchedule
      zone: ScheduleAnyway
      maxSkew: 1
      minDomains: 2
      nodeTaintsPolicy: Honor
```

`minDomains: 2` is required with `DoNotSchedule`. Skew is measured only against nodes
that already exist, so on a single eligible node all replicas would otherwise share
it. With fewer than 2 nodes the extra replica stays `Pending` until Karpenter launches
another node. `nodeTaintsPolicy: Honor` stops tainted nodes (for example a node being
drained) from counting as domains.

Precedence: `<component>.topologySpreadConstraints` (non-empty, wins entirely) >
`<component>.spread.<field>` > `global.scheduling.spread.<field>` > off. Each
preset constraint selects only the component's own pods
(`labelSelector` = the Deployment's `spec.selector.matchLabels`) of the same
ReplicaSet (`matchLabelKeys: [pod-template-hash]`), so a rolling update is never
blocked by the old ReplicaSet's pods, even with `DoNotSchedule`. Requires
Kubernetes >= 1.27 (`matchLabelKeys`). Use `DoNotSchedule` only when the cluster
can always provide enough distinct nodes/zones for the replica count (a hard
constraint leaves extra pods `Pending` otherwise). Caradhras keeps taking `nodeSelector` / `affinity` / `tolerations` from `auth.*` (unchanged), but is spread on its own pods via `caradhras.spread` / `caradhras.topologySpreadConstraints`.

**Upgrade note:** the preset is on by default, so upgrading to the chart version
that introduces it adds `topologySpreadConstraints` to the pod template of every
Deployment and triggers **one rolling restart** of each. No values change is
required. To keep the previous pod template exactly, set
`global.scheduling.spread.enabled: false`.

## Plugin Access Manager Components:

### Identity Service

| Parameter | Description | Default |
| --- | --- | --- |
| `replicaCount` | Number of replicas for the deployment | `2` |
| `image.repository` | Repository for the container image | `ghcr.io/lerianstudio/plugin-identity` |
| `image.pullPolicy` | Image pull policy | `Always` |
| `image.tag` | Image tag used for deployment | `3.17.0` |
| `health.stack` | Health preset (lerian-common.health): probes, `HEALTH_PORT` 8099, drain and shutdown env, grace, rollout and PDB; tune only `health.drainSeconds` and `health.shutdownSeconds` | `go` |
| `imagePullSecrets` | Secrets for pulling images from a private registry | `[]` |
| `ingress.enabled` | Enable or disable ingress | `false` |
| `ingress.className` | Ingress class name | `""` |
| `ingress.annotations` | Additional ingress annotations | `{}` |
| `ingress.hosts` | Ingress host configuration | `[{"host": "", "paths": [{"path": "/", "pathType": "Prefix"}]}]` |
| `ingress.tls` | TLS configuration for ingress | `[]` |
| `service.type` | Kubernetes service type | `ClusterIP` |
| `service.port` | Service port | `4001` |
| `podSecurityContext` | Pod security context | `{}` |
| `securityContext` | Security context for the container | See `values.yaml` |
| `pdb.enabled` | Enable or disable PodDisruptionBudget | `true` |
| `pdb.annotations` | Annotations for PodDisruptionBudget | `{}` |
| `resources` | CPU and memory limits for pods | See `values.yaml` |
| `autoscaling.enabled` | Enable or disable horizontal pod autoscaling | `true` |
| `autoscaling.minReplicas` | Minimum number of replicas | `2` |
| `autoscaling.maxReplicas` | Maximum number of replicas | `3` |
| `autoscaling.targetCPUUtilizationPercentage` | Target CPU utilization percentage for autoscaling | `80` |
| `autoscaling.targetMemoryUtilizationPercentage` | Target memory utilization percentage for autoscaling | `80` |
| `spread` | Per-component override of `global.scheduling.spread` (fields: enabled, hostname, zone, maxSkew) | `{}` |
| `topologySpreadConstraints` | Raw topologySpreadConstraints; non-empty replaces the spread preset | `[]` |
| `nodeSelector` | Node selector for scheduling pods | `{}` |
| `tolerations` | Tolerations for scheduling on tainted nodes | `{}` |
| `affinity` | Affinity rules for pod scheduling | `{}` |
| `extraEnvVars` | Extra environment variables to be added to the deployment | `{}` |
| `configmap.PLUGIN_AUTH_SSO_CALLBACK_URL` | Literal callback URL for this component, overriding `common.sso.*`. Must match the auth component — see [Single sign-on](#single-sign-on-commonssobaseurl) | unset |
| `configmap.GOOGLE_DIRECTORY_ENABLED` | `"true"` turns on the Google Workspace directory connection (identity 3.12.0+). Needs the other four `GOOGLE_DIRECTORY_*` values | unset |
| `configmap.GOOGLE_DIRECTORY_CLIENT_ID` | Client id of Lerian's Google OAuth client | unset |
| `configmap.GOOGLE_DIRECTORY_REDIRECT_URL` | OAuth redirect URL registered on that client (https) | unset |
| `secrets.GOOGLE_DIRECTORY_CLIENT_SECRET` | Client secret of that Google OAuth client. Rendered only when set | `""` |
| `secrets.GOOGLE_DIRECTORY_ENCRYPTION_KEY` | Encrypts each organization's stored Google refresh token; at least 32 bytes. Changing it forces every connected organization to reconnect. Rendered only when set | `""` |
| `secrets.OTP_HMAC_SECRET` | Key for break-glass first-access codes (identity 3.21.0+): base64 that decodes to at least 32 bytes, e.g. `openssl rand -base64 32`. Required with `extraEnvVars.BREAK_GLASS_ENABLED: "true"`. Changing it invalidates every first-access code already issued. Rendered only when set | `""` |
| `useExistingSecret` | Use an existing secret instead of creating a new one | `false` |
| `existingSecretName` | The name of the existing secret to use | `""` |

### Auth Service

| Parameter | Description | Default |
| --- | --- | --- |
| `replicaCount` | Number of replicas for the deployment | `3` |
| `image.repository` | Repository for the console service container image | `ghcr.io/lerianstudio/plugin-auth` |
| `image.pullPolicy` | Image pull policy | `Always` |
| `image.tag` | Image tag used for deployment | `3.17.0` |
| `health.stack` | Health preset (lerian-common.health): probes, `HEALTH_PORT` 8099, drain and shutdown env, grace, rollout and PDB; tune only `health.drainSeconds` and `health.shutdownSeconds` | `go` |
| `imagePullSecrets` | Secrets for pulling images from a private registry | `[]` |
| `ingress.enabled` | Enable or disable ingress | `false` |
| `ingress.className` | Ingress class name | `""` |
| `ingress.annotations` | Additional ingress annotations | `{}` |
| `ingress.hosts` | Ingress host configuration | `[{"host": "", "paths": [{"path": "/", "pathType": "Prefix"}]}]` |
| `ingress.tls` | TLS configuration for ingress | `[]` |
| `service.type` | Kubernetes service type | `ClusterIP` |
| `service.port` | Service port | `4000` |
| `podSecurityContext` | Pod security context | `{}` |
| `securityContext` | Security context for every auth-side container: auth, caradhras (including its migrate init container) and its UI, and their init containers | See `values.yaml` |
| `pdb.enabled` | Enable or disable PodDisruptionBudget | `true` |
| `pdb.annotations` | Annotations for PodDisruptionBudget | `{}` |
| `resources` | CPU and memory limits for pods | See `values.yaml` |
| `autoscaling.enabled` | Enable or disable horizontal pod autoscaling | `true` |
| `autoscaling.minReplicas` | Minimum number of replicas | `3` |
| `autoscaling.maxReplicas` | Maximum number of replicas | `9` |
| `autoscaling.targetCPUUtilizationPercentage` | Target CPU utilization percentage for autoscaling | `80` |
| `autoscaling.targetMemoryUtilizationPercentage` | Target memory utilization percentage for autoscaling | `80` |
| `spread` | Per-component override of `global.scheduling.spread` (fields: enabled, hostname, zone, maxSkew) | `{}` |
| `topologySpreadConstraints` | Raw topologySpreadConstraints; non-empty replaces the spread preset | `[]` |
| `nodeSelector` | Node selector for scheduling pods | `{}` |
| `tolerations` | Tolerations for scheduling on tainted nodes | `{}` |
| `affinity` | Affinity rules for pod scheduling | `{}` |
| `extraEnvVars` | Extra environment variables to be added to the deployment | `{}` |
| `configmap.MFA_ENABLED` | Multi-factor authentication gate. Unset omits the key and leaves the application default in force | unset |
| `configmap.PLUGIN_AUTH_SSO_CALLBACK_URL` | Literal callback URL for this component, overriding `common.sso.*`. Must match the identity component — see [Single sign-on](#single-sign-on-commonssobaseurl) | unset |
| `useExistingSecret` | Use an existing secret instead of creating a new one | `false` |
| `existingSecretName` | The name of the existing secret to use | `""` |

#### Single sign-on (`common.sso.baseUrl`)

An SSO login leaves the platform for the identity provider and has to come back.
The address it comes back to has two halves, and they belong to different people:

| half | example | whose |
| --- | --- | --- |
| scheme + host (+ path prefix) | `https://console.example.com` | **yours** — you map the console on your own domain; the chart cannot know or derive it |
| callback path | `/signin/sso/callback` | **ours** — the console route the browser lands on; do not change it |

So you give the chart the first half and it composes the second:

```yaml
common:
  sso:
    baseUrl: "https://console.example.com"
    # -> https://console.example.com/signin/sso/callback
```

Serving the console under a path prefix works the same way —
`baseUrl: "https://apps.example.com/console"` yields
`https://apps.example.com/console/signin/sso/callback`.

**Why the chart composes it instead of taking the whole URL.** A mistyped path is
the most likely mistake here and by far the hardest to diagnose: Caradhras rejects
a `redirect_uri` that is not on its allow-list without saying which part was wrong,
so `/signin/sso/calback` produces a login that fails with an error naming nothing.
Composing takes that mistake off the table.

Setting this is **required to configure an SSO provider at all**. Without it,
identity refuses to save the provider and answers the request with an error; the
provider would otherwise look saved while no login through it could ever complete.

**Passing the whole URL literally.** `common.sso.callbackUrl` takes the finished
URL instead of composing one — but the host is the only part it may change: the
chart refuses a value whose path is not `/signin/sso/callback`, naming the
expected path and the one received. A near-miss (`/sso/callback`,
`/signin/callback`, `/signin/sso/calback`) otherwise renders clean and surfaces
only at the first login.

```yaml
common:
  sso:
    callbackUrl: "https://console.example.com/signin/sso/callback"
```

**The escape hatch, and it says so.** A deployment that genuinely answers SSO on
another path — a console mounted on a custom route, or a proxy that rewrites it —
lifts that check explicitly:

```yaml
common:
  sso:
    callbackUrl: "https://console.example.com/custom/sso/return"
    allowCustomCallbackPath: true   # leaving the supported path, on purpose
```

Off this path the chart can no longer tell you whether the URL is right; it must
match whatever actually serves the console callback, and a mismatch shows up only
as a failed login. The absolute-`http(s)`-with-a-path requirement still applies —
that one is the binary's, not the chart's.

`baseUrl` and `callbackUrl` are alternatives, not layers — one asks the chart to
append the route, the other supplies the finished URL — and the chart refuses to
render when both are set. It also refuses a `baseUrl` that already ends in
`/signin/sso/callback`, which is what a full URL pasted into the wrong field looks
like and would otherwise double the path.

**What the chart validates before you deploy.** The resolved URL must be an
absolute `http(s)` URL carrying a concrete path — the same rule the binary applies
(`isAbsoluteCallbackURL`). A host with no path is refused on purpose: Casdoor
treats an allow-list entry without a path as a wildcard over every path on that
host *and its subdomains*, so a half-formed value would widen the allow-list
instead of authorising one endpoint. On top of that the chart checks the path is
the console route, unless `allowCustomCallbackPath` says otherwise. Failing at
`helm template` names the values field; failing at runtime is a provider that
saves and never completes a login.

**One value, both components, and the chart enforces it.** identity writes the URL
into the Caradhras provider's redirect allow-list; auth then sends the same URL as
the `redirect_uri` of the code relay, and Caradhras rejects any `redirect_uri` the
allow-list does not carry. Two different values therefore deploy cleanly and break
at the first login, with an error that names neither component. The shared
`common.sso.*` fields give that for free; the per-component
`{identity,auth}.configmap.PLUGIN_AUTH_SSO_CALLBACK_URL` overrides exist for
migration, and the chart **refuses to render** whenever the two resolve differently.

The value is never derived from `PLUGIN_AUTH_ADDRESS`. That address is how the
components reach each other inside the cluster; this one has to be reachable by
the end user's browser, and they are not the same host.

#### Multi-factor authentication (`auth.configmap.MFA_ENABLED`)

`MFA_ENABLED` gates multi-factor authentication on the auth component. It is unset
by default: the key is then absent from the ConfigMap and the application's own
default stays in force. Set `auth.configmap.MFA_ENABLED: "true"` to turn it on.
The `MFA_SESSION_TTL_SEC` / `MFA_REMEMBER_TTL_SEC` / `MFA_MAX_ATTEMPTS` /
`MFA_MAX_RESEND_ATTEMPTS` keys tune it and already have chart defaults.

#### Moving these keys off `extraEnvVars`

Both keys were previously deliverable only through `extraEnvVars`. That still
works and nothing breaks on upgrade. But setting a key through **both** channels
is refused: the named key and `extraEnvVars` render into the same ConfigMap `data`
map, so the key would be emitted twice and the surviving value is whatever the
YAML parser keeps — the chart refuses rather than shipping an install whose
effective configuration nobody can read off the values file. When migrating,
delete the `extraEnvVars` entry in the same change that adds the named key.

```yaml
# before
auth:
  extraEnvVars:
    PLUGIN_AUTH_SSO_CALLBACK_URL: "https://console.example.com/signin/sso/callback"
    MFA_ENABLED: "true"
identity:
  extraEnvVars:
    PLUGIN_AUTH_SSO_CALLBACK_URL: "https://console.example.com/signin/sso/callback"

# after
common:
  sso:
    baseUrl: "https://console.example.com"
auth:
  configmap:
    MFA_ENABLED: "true"
```

### Caradhras Service (auth backend)

Caradhras is a top-level component, sibling to `identity`/`auth` (formerly the
nested `auth.backend`, which ran the legacy Casdoor image). A legacy
`auth.backend.*` override in your OWN values file is still honored as a
fallback for `name`, `service.port`, `replicaCount`, `migrations.image.*`, the
probe `timeoutSeconds` and `image.*` when the matching `caradhras.image.*` field
is set empty (see `docs/UPGRADE-8.6-to-9.2.md`).

| Parameter | Description | Default |
| --- | --- | --- |
| `caradhras.replicaCount` | Number of replicas | `1` |
| `caradhras.name` | Name of the caradhras component | `<release>-caradhras` |
| `caradhras.image.repository` | Repository for the caradhras container image | `ghcr.io/lerianstudio/caradhras` |
| `caradhras.image.tag` | Image tag used for deployment. Empty falls back to the legacy `auth.backend.image.tag`; with neither set, the chart fails to render | `2.7.0` |
| `caradhras.service.port` | Service port | `8000` |
| `caradhras.ingress.enabled` | Expose Caradhras itself (API and admin panel, port 8000) through an Ingress; `className`/`annotations`/`hosts`/`tls` take the same shape as `auth.ingress`. The way to reach it over https in production — see below | `false` |
| `caradhras.autoscaling` | Autoscaling configuration | See `values.yaml` |
| `caradhras.spread` | Per-component override of `global.scheduling.spread` (fields: enabled, hostname, zone, maxSkew). `nodeSelector` / `affinity` / `tolerations` for caradhras still come from `auth.*` | `{}` |
| `caradhras.topologySpreadConstraints` | Raw topologySpreadConstraints; non-empty replaces the spread preset | `[]` |
| `caradhras.migrations.image.repository` | Repository for the caradhras-migrations container image | `ghcr.io/lerianstudio/caradhras-migrations` |
| `caradhras.migrations.image.tag` | Image tag; defaults to the server tag (`caradhras.image.tag`). `auth.initUser` needs both Caradhras tags >= 2.1.0 (prerelease tags above it are accepted; those of 2.1.0 itself are not) | `""` (the server tag) |
| `caradhras.migrations.skipRBACChain` | Render `MIGRATIONS_SKIP_RBAC_CHAIN=true` on the migrate init container and on the caradhras container: the migrate applies the schema chain and skips the `migrations-rbac` chain (Lerian product permissions/roles/groups under owner `lerian`), and the caradhras boot schema check skips the same chain. For installs whose permissions arrive only via RI manifests. Needs caradhras and caradhras-migrations images that understand the variable; `false` renders nothing | `false` |
| `caradhras.migrations.extraEnvVars` | Extra `NAME: value` env vars for the migrate init container only, rendered as name/value pairs. Chart-owned names (`POSTGRES_HOST`, `POSTGRES_PORT`, `POSTGRES_DB`, `POSTGRES_USER`, `POSTGRES_PASSWORD`, `POSTGRES_SSLMODE`, `MIGRATIONS_SKIP_RBAC_CHAIN`, `accessIsolatedMigration`) are refused; names must be valid env var names (`[-._a-zA-Z][-._a-zA-Z0-9]*`); not for secrets | `{}` |
| `caradhras.access.allowlist`, `.railguard` | Access lock switches. Each renders `"true"` in the Caradhras ConfigMap only when `true`; empty or `false` renders nothing. The lock itself and the security-key-only sign-in are not values: the organization's first seal turns both on, and a leftover `lock` or `keyOnly` set to `true` is refused | `false` |
| `caradhras.access.mode` | `homologation` or `production`; passed verbatim, Caradhras refuses an unknown mode or a switch on without one | `""` |
| `caradhras.access.bootstrapKeys` | `[]` or exactly two `{credentialId, publicKey, backupEligible, aaguid}` entries, rendered as JSON; Caradhras validates them | `[]` |
| `caradhras.access.isolatedMigration` | Renders `accessIsolatedMigration: "true"` on the Caradhras ConfigMap and on the migrate init container, with one value. Refused in `caradhras.extraEnvVars` and `caradhras.migrations.extraEnvVars` | `false` |
| `caradhras.access.mds` | Filtered FIDO MDS3 payload, produced by the Caradhras `cmd/mds-filter`: public data, filtered to the listed authenticator models. Mounted verbatim and read-only at `/etc/lerian/attestation/mds.json` from the `<caradhras fullname>-attestation` ConfigMap, on the server only; also renders `accessMdsFile`. Read from Caradhras `2.9.0-beta.10` (the render refuses an older server image). A change restarts the pod | `""` |
| `caradhras.ui.enabled` | Enable the Caradhras UI (SPA console) sub-resource | `false` |
| `caradhras.ui.image.repository` | Repository for the caradhras-ui container image | `ghcr.io/lerianstudio/caradhras-ui` |
| `caradhras.ui.image.tag` | Image tag used for deployment. Own version line, not bumped with Caradhras; required when `caradhras.ui.enabled` (a full image string in `caradhras.ui.image` needs no tag) | `1.4.0` |
| `caradhras.ui.service.port` | Service port | `8080` |
| `caradhras.ui.ingress.enabled` | Enable ingress for the UI | `false` |
| `caradhras.ui.spread` | Per-component override of `global.scheduling.spread` (fields: enabled, hostname, zone, maxSkew) | unset (`{}`) |
| `caradhras.ui.topologySpreadConstraints` | Raw topologySpreadConstraints; non-empty replaces the spread preset | unset (`[]`) |
| `caradhras.configmap.redisEndpoint` | Shared session store for a Redis **without AUTH**, `host:port` with no space. Empty keeps sessions in a file on each pod's own filesystem. **Required above one replica** — see below. Refused when it carries a password | `""` |
| `caradhras.secrets.redisEndpoint` | Shared session store for a Redis **with AUTH**: the full beego connection string `host:port,poolsize,password[,dbnum]`. Delivered by Secret, never by ConfigMap | `""` |
| `caradhras.secrets.LICENSE_KEY` | Caradhras license key (env `LICENSE_KEY`, by Secret). Required: the chart fails to render without it (or `caradhras.useExistingSecret`) unless `caradhras.image.tag` is a semver tag below 2.0.0 (2.0.0 prereleases need the key). Issued for product `caradhras`, not the auth/identity key | `""` |
| `caradhras.useExistingSecret` | Manage the caradhras Secret yourself; the chart creates none | `false` |
| `caradhras.existingSecretName` | Name of that Secret. Carries `LICENSE_KEY`, plus `redisEndpoint` unless `caradhras.configmap.redisEndpoint` is set | `""` |
| `caradhras.redisPassword.enabled` | Inject the Redis AUTH password as the `redisPassword` config key, by `secretKeyRef`. Lets the endpoint stay a bare `host:port` | `false` |
| `caradhras.redisPassword.secretName` | Secret holding that password. Empty uses the auth Secret | `""` |
| `caradhras.redisPassword.secretKey` | Key inside that Secret | `REDIS_PASSWORD` |
| `caradhras.builtInAdminPassword.enabled` | Inject the `built-in/admin` password as the `builtInAdminPassword` config key, by `secretKeyRef`. Read only when the built-in organization is first created (fresh database); it never changes an existing admin. Unset, a new admin gets the public default `123` and Caradhras warns every hour; over 72 bytes fails the boot before seeding. Needs Caradhras >= 1.9.0-beta.25: the render fails unless `caradhras.image.tag` is a semver tag >= 1.9.0-beta.25, with or without an `@sha256:` digest | `false` |
| `caradhras.builtInAdminPassword.secretName` | Secret holding that password. Required when enabled | `""` |
| `caradhras.builtInAdminPassword.secretKey` | Key inside that Secret | `builtInAdminPassword` |
| `caradhras.configmap.redisTls` | Reach the session store over TLS (`"true"`/`"false"`). Only emitted when an endpoint is configured; also settable once for every component via `global.datastores.redis.tls` | `""` (resolves to `false`) |

### Access lock

`caradhras.access` carries the access lock configuration to Caradhras and needs Caradhras server and migrations images >= 2.9.0-beta.7 (the isolated seed and the env-only isolated switch ship there; 2.8.x and earlier ignore every field, so the render refuses any non-empty field on an older tag). With every field empty or `false` the render is identical to a chart without it.

1. WebAuthn relying party: set `caradhras.extraEnvVars.webauthnRpId` and `caradhras.extraEnvVars.webauthnRpOrigins`. `webauthnRpOrigins` must list every UI that runs the ceremony, the console origin included, for example `webauthnRpId: example.test` and `webauthnRpOrigins: https://console.example.test`.
2. New isolated-installation stack: `caradhras.migrations.skipRBACChain=true`, `caradhras.initDataFile=/isolated/init_data.json` (the minimal seed), `caradhras.access.isolatedMigration=true`, and `auth.initUser` enabled only until the first admin exists, and off before the first seal.
3. The lock and the security-key-only sign-in are not values: the organization's first seal turns both on, and two masters can turn the lock off.
   - `v2.9.0-beta.43` is the first Caradhras tag that locks at the seal. `v2.9.0-rc.1` and `v2.9.0-rc.2` lack it although they sort above it, and with this chart they refuse the seal of the installation's own organization. On them, an installation whose values had `lock` or `keyOnly` on also refuses to start without those values, so move the images in the same change.
   - Set `caradhras.access.mode`, `.bootstrapKeys` and `.mds` before the first bootstrap, which also needs the shared session store (below). Keep `.mds` set after the seal: Caradhras refuses to start without it.
   - The only switches the values turn on are `caradhras.access.allowlist` and `.railguard`. On a sealed organization, on a release that locks at the seal, two masters turn a switch off by request first. Turning it off only in the values makes Caradhras refuse to start.
   - On a release without it, this chart leaves no way to turn these switches off by request, and turning one off in the values stops the start even before a seal. Keep both off outside a test rig. If one is already on in an organization never sealed, keep the value, move the images, let Caradhras start once, then remove the value.
   - A sealed organization also refuses to start with a different `caradhras.access.mode`.
   - To go back to `v2.9.0-rc.1` or `v2.9.0-rc.2` with the lock on, follow the rollback steps in the Caradhras `migrations/README.md` at `v2.9.0-beta.43`, and use chart `11.5.7`, which still renders `caradhras.access.lock` and `.keyOnly`, with the values those steps give.
4. Keep the Caradhras `LOG_LEVEL` at `info` or below: a higher level drops the `access_chain_anchor` log line, and the render refuses one set in `caradhras.extraEnvVars` whenever `caradhras.access.mode` or `.mds` is set. The render also refuses `auth.initUser.enabled` while `allowlist` or `railguard` is on.

#### Production: reach Caradhras over HTTPS

Since application `3.3.0`, auth and identity fetch the Caradhras JWKS over
`https` only, unless `ENV_NAME` is `development`, `staging` or `local`; no
setting relaxes this. Precisely: identity also accepts http to a loopback host
and fetches no JWKS when `PLUGIN_AUTH_ENABLED` is false, auth has no loopback
exemption, and images below `3.3.0` are unaffected. Caradhras serves plain
http, and the default
`AUTHORIZER_ADDRESS` is its in-cluster Service, so a production install has to
put TLS in front of it with `caradhras.ingress`, using a certificate from a
public CA, and set `auth.configmap.AUTHORIZER_ADDRESS` and
`identity.configmap.AUTHORIZER_ADDRESS` to the **same** `https` URL (identity
also pins that address as the M2M token issuer). Keep that ingress internal:
it exposes the Caradhras admin panel and API.

The chart **refuses to render** an `ENV_NAME` outside that list together with a
JWKS URL the application would reject, because the pods would otherwise
crash-loop before logging anything to your collector. With service discovery
on (`SD_ENABLED=true`) the chart cannot see the address auth resolves, so it
does not check auth; discovery must still resolve Caradhras to `https`. Worked
example, pre-upgrade check and caveats: `docs/UPGRADE-9.5.8.md`.

#### Session store (required above one replica)

Caradhras is beego, and beego writes a login session to a file under the pod's
own working directory unless `redisEndpoint` names a Redis. With one pod that
works. With two, a login that starts on one pod and finishes on another does not
find its session and fails with `unknown authentication type`. The failure is
intermittent by nature: it depends on which pod the load balancer picks.

A session store is therefore mandatory whenever caradhras is pinned above one
replica (`replicaCount > 1` with autoscaling off, or `autoscaling.minReplicas >
1`). The chart **refuses to render** in that state rather than deploying a login
that fails intermittently. When autoscaling can merely reach more than one pod
(`autoscaling.maxReplicas > 1`, the chart default), the install notes carry a
warning instead — failing there would break every default install.

**Two channels, and they are mutually exclusive.** Beego's endpoint is
positional — `host:port,poolsize,password,dbnum` — so the password, when there
is one, is part of the same string the chart has to deliver:

| The Redis | Set | Delivered as |
|---|---|---|
| needs no AUTH | `caradhras.configmap.redisEndpoint: "valkey:6379"` | ConfigMap key, via `envFrom` |
| requires AUTH | `caradhras.secrets.redisEndpoint: "valkey:6379,100,<password>"` | Secret key, via `secretKeyRef` |
| requires AUTH, password already in a Secret | `caradhras.configmap.redisEndpoint: "valkey:6379"` plus `caradhras.redisPassword.enabled: true` | endpoint in the ConfigMap, password as env `redisPassword`, via `secretKeyRef` |

The ConfigMap channel **refuses a value with a third field**: a ConfigMap gives
no Secret-equivalent protection, so any principal that can read it would recover
the Redis password. Setting both channels is also refused — caradhras reads a
single env named `redisEndpoint`, and defining it twice is undefined behavior.

**The third row is the one to prefer when the password already lives in a
Secret.** Caradhras reads `redisPassword` as its own config key and resolves the
session store and the rate limiter from that one reading, so the credential never
has to be spliced into a connection string — and the endpoint, carrying no
password, can ride the ConfigMap. The password defaults to the auth Secret's
`REDIS_PASSWORD` key; point `caradhras.redisPassword.secretName`/`.secretKey` elsewhere for a
different topology.

That channel requires the endpoint to be a **bare `host:port`**, and the chart
refuses to render otherwise. Caradhras compares the endpoint's own password field
with `redisPassword` and refuses to boot when they differ — and an endpoint that
carries fields with an *empty* password field differs from any password, so
`valkey:6379,100` plus `redisPassword` crashloops even though neither value looks
wrong on its own. Set one or the other, never a mix.

To keep the password out of your values file entirely, set
`caradhras.useExistingSecret=true` and point `caradhras.existingSecretName` at a
Secret you manage (external-secrets, sealed-secrets, or `kubectl create secret`)
carrying the keys `redisEndpoint` and `LICENSE_KEY`. The chart then creates no Secret of its own.
With a bare `host:port` in `caradhras.configmap.redisEndpoint`, that Secret needs only `LICENSE_KEY`.

The config keys are the beego literals in camelCase on purpose: caradhras
resolves them with `conf.GetConfigString`, which looks the exact key up in the
environment. `REDIS_HOST` / `REDIS_TLS` are the `auth`/`identity` names, read by
lib-commons, and are silently ignored by caradhras.

The endpoint is never derived from `global.datastores.redis.*`: the mask knows
only host and port, so a derived value would be silently unauthenticated against
any Redis that requires AUTH. Set it explicitly. `redisTls` does come from the
mask, so a managed-cloud profile that sets `redis.tls` once covers auth and
caradhras both.

### Auth Database (PostgreSQL)

| Parameter | Description | Default |
| --- | --- | --- |
| `auth-database.enabled` | Enable the database dependency | `true` |
| `auth-database.auth.enabled` | Enable authentication for the database | `true` |
| `auth-database.auth.enablePostgresUser` | Enable the default postgres user | `false` |
| `auth-database.auth.username` | Username for the database | `auth` |
| `auth-database.auth.password` | Password for the database (generated by this chart when left empty, and kept across uninstall) | `""` |
| `auth-database.auth.existingSecret` | Your own Secret with the database password (key `password`), replacing the one this chart keeps. LDAP and custom `secretKeys` need it | the chart's `<release>-auth-database` |
| `auth-database.auth.database` | Name of the database | `casdoor` |
| `auth-database.primary.persistence.size` | Persistence size for the primary node | `8Gi` |
| `auth-database.primary.resourcesPreset` | Resource preset for the primary node | `large` |
| `auth-database.primary.extendedConfiguration` | Extended PostgreSQL configuration | See `values.yaml` |
| `auth-database.primary.extraEnvVars` | Extra environment variables for the database | See `values.yaml` |

### Valkey (Redis)

| Parameter | Description | Default |
| --- | --- | --- |
| `valkey.enabled` | Enable the Valkey (Redis) dependency | `true` |
| `valkey.architecture` | Architecture for Valkey deployment | `standalone` |
| `valkey.auth.enabled` | Enable authentication for Valkey | `false` |

### OTEL Collector

| Parameter | Description | Default |
| --- | --- | --- |
| `otel-collector-lerian.enabled` | Inject `HOST_IP` (node IP) and `OTEL_EXPORTER_OTLP_ENDPOINT=$(HOST_IP):4317` into the auth, identity and caradhras containers, so telemetry goes to a node-local OTLP collector. This chart declares no collector dependency and deploys none: install `otel-collector-lerian` (or any collector listening on the node IP, port 4317) separately. Set `false` to omit the two variables. Also sets `ALLOW_INSECURE_OTEL` on the plaintext hop (see "Plaintext OTEL to the node-local collector") | `true` |

| `auth.pdb.enabled`                            | Specifies whether PodDisruptionBudget is enabled.                                         | `true`                                         |
| `auth.pdb.annotations`                        | Annotations for the PodDisruptionBudget.                                                 | `{}`                                           |
| `auth.resources.limits.cpu`                   | CPU limit allocated for the pods.                                                        | `1`                                            |
| `auth.resources.limits.memory`                | Memory limit allocated for the pods.                                                     | `"756Mi"`                                      |
| `auth.resources.requests.cpu`                 | Minimum CPU request for the pods.                                                        | `"500m"`                                       |
| `auth.resources.requests.memory`              | Minimum memory request for the pods.                                                     | `"256Mi"`                                      |
| `auth.autoscaling.enabled`                    | Specifies whether autoscaling is enabled.                                                | `true`                                         |
| `auth.autoscaling.minReplicas`                | Minimum number of replicas for autoscaling.                                              | `3`                                            |
| `auth.autoscaling.maxReplicas`                | Maximum number of replicas for autoscaling.                                              | `9`                                            |
| `auth.autoscaling.targetCPUUtilizationPercentage` | Target CPU utilization percentage for autoscaling.                                       | `80`                                           |
| `auth.autoscaling.targetMemoryUtilizationPercentage` | Target memory utilization percentage for autoscaling.                                    | `80`                                           |
| `auth.spread` | Per-component override of `global.scheduling.spread` (fields: enabled, hostname, zone, maxSkew). | `{}` |
| `auth.topologySpreadConstraints` | Raw topologySpreadConstraints; non-empty replaces the spread preset. | `[]` |
| `auth.nodeSelector`                           | Node selectors for pod scheduling.                                                       | `{}`                                           |
| `auth.tolerations`                            | Tolerations for pod scheduling.                                                          | `{}`                                           |
| `auth.affinity`                               | Affinity rules for pod scheduling.                                                       | `{}`                                           |
| `auth.configmap`                              | Additional configurations in ConfigMap.                                                  | See default values in the configuration.       |
| `auth.secrets`                                | Additional secrets for the service.                                                      | See default values in the configuration.       |

## Dependencies: 

### PostgreSQL

- **Version:** 16.3.5
- **Repository:** https://charts.bitnami.com/bitnami
- **How to disable:** Set `auth-database.enabled` to `false` in the values file.
- **Note:** If you have an existing PostgreSQL instance, you can disable this dependency and configure Midaz Components to use your external PostgreSQL, like this:

  ```yaml
  auth:
    configmap:
      DB_HOST: { your-host }
      DB_USER: { your-host-user }
      DB_PORT: { your-host-port }
    
    secrets:
      DB_PASSWORD: { your-host-pass }

  ```

### Valkey

- **Version:** 2.4.6
- **Repository:** oci://registry-1.docker.io/bitnamicharts
- **How to disable:** Set `valkey.enabled` to `false` in the values file.
- **Note:** If you have an existing Valkey or Redis instance, you can disable this dependency and configure Midaz Components to use your external instance, like this:

  ```yaml
  auth:
    configmap:
      REDIS_HOST: { your-host }
      REDIS_PORT: { your-host-port }
      REDIS_USER: { your-host-user }

    secrets:
      REDIS_PASSWORD: { your-host-pass }

  identity:
    configmap:
      REDIS_HOST: { your-host }
      REDIS_PORT: { your-host-port }
      REDIS_USER: { your-host-user }

    secrets:
      REDIS_PASSWORD: { your-host-pass }
  ```
