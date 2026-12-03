# Authorization Server Helm Chart

Deploys the Skilja Authorization Server (image `skilja/authorizationserver`, version 4.1). It is the first component of every installation: the other applications register their clients here.

## Minimal configuration

```yaml
acceptEula: "y"
auth:
  databaseProvider: postgresql
  existingDatabaseConnectionStringSecret: auth-db      # Secret with key AS_ConnectionStrings__postgresql
  pathBase: /auth
ingress:
  hosts:
    - host: auth.example.com
      paths: [{ path: /auth, pathType: Prefix }]
```

After `helm install`, the NOTES show the URL, how to read the admin client secret and the certificate master password.

## Paths, Ingress and Gateway API

The server serves `auth.pathBase` itself (`AS_Service__PathBase`), so neither the ingress nor the route rewrites paths, and no controller specific annotations are needed (ALB, Traefik, Cilium, nginx, ...). Every path in `ingress.hosts` must equal `auth.pathBase`; rendering fails otherwise. For the root of a host set `auth.pathBase: ""` and the path to `/`.

Set `gateway.enabled: true` (and `ingress.enabled: false`) to create Gateway API `HTTPRoute` objects instead. The Gateway with its listener and TLS certificate is provided by the cluster (`gateway.parentRefs`). Hosts and paths are taken from `ingress.hosts`.

## Secrets

| Value | Existing Secret alternative | Key in the existing Secret |
|---|---|---|
| `auth.databaseConnectionString<Provider>` | `auth.existingDatabaseConnectionStringSecret` | `AS_ConnectionStrings__<provider>` |
| `auth.certificateMasterPassword` | `auth.existingCertificateMasterPasswordSecret` | `AS_Service__CertificateMasterPassword` |
| `auth.adminClient` / `auth.adminSecret` | `auth.existingAdminClientSecret` | `AS_Service__CreateAdminClientID`, `AS_Service__CreateAdminClientSecret` |
| `auth.externalIdpConfigFile` | `auth.externalIdpConfigSecret` | `external-idp-config.json` |

Generated values (admin client secret, certificate master password) are created on the first install and reused on upgrades. Back up the certificate master password: without it the certificates stored in the database cannot be decrypted.

The admin client is only created on the first start with an empty database. Changing `auth.adminSecret` later does not change the client.

## Setup user and external identity provider

- Leave `auth.containerStartupPassword` empty (recommended). The temporary setup user then only works as long as no external identity provider is configured.
- Any other value keeps the username/password sign-in enabled permanently, even with an external identity provider. NOTES warn about it.
- An IdP configuration file (`externalIdpConfigFile` / `externalIdpConfigSecret`) is loaded on **every** start and overwrites the configuration in the database. Changes made in the UI are lost on the next restart while the file is configured.
- After the first sign-in with the external IdP, the username/password option is no longer offered.

### Where to maintain the IdP configuration

Decide where the IdP configuration is maintained. Both ways are supported:

| | Keep the file (declarative) | Remove the file after the first start |
|---|---|---|
| Source of truth | JSON in a Secret (`externalIdpConfigSecret`) | Database, maintained in the UI |
| Changes (role mapping, rotated client secret) | Update the Secret, restart the pod | In the UI, effective immediately |
| Rebuild / new cluster | Configuration is applied automatically | Needs a database backup or manual setup |
| IdP client secret stored in | Kubernetes Secret | Database only |

Recommended for Kubernetes / GitOps: keep the file in a Secret (ideally synced from a vault, e.g. with the External Secrets Operator) and do not edit the IdP in the UI.
To switch to UI maintenance: set `externalIdpConfigSecret` to `""`, run `helm upgrade`, verify the sign-in, then delete the Secret.

Never commit the IdP JSON: it contains the client secret of the IdP application.

## Reverse proxy

`forwardedHeaders` maps to `AS_Service__Proxy__*`. The container default accepts forwarded headers from all networks. For production set `acceptFromAll: false` with `knownNetworks` / `knownProxies` (e.g. the pod network of the ingress / gateway) and `allowedForwardedHosts`. The proxy must send `X-Forwarded-Proto` and `X-Forwarded-Host`.

## Own CA / self-signed certificates

Mount the PEM file with `volumes` / `volumeMounts` and point OpenSSL to it with `env` (applied to the deployment and the init jobs):

```yaml
volumes:
  - name: ca
    configMap: { name: my-ca }
volumeMounts:
  - name: ca
    mountPath: /certs
    readOnly: true
env:
  - name: SSL_CERT_DIR
    value: /certs
```

## Database and certificates

- Providers: `postgresql`, `mssql`, `sqlite` (local tests only, single pod). Oracle is not supported since 4.1.
- The pre-install jobs run `--initializeDbAndStop` and `--initializeCertificatesAndStop` before the server starts.
- Certificates and data protection keys are stored in the database (`auth.useDatabaseAsCertificateStore: true`), so several replicas work without sticky sessions (tested with 2 replicas behind the Cilium Gateway: sign-in, sign-out and admin UI across both pods).

## Logging and metrics

`auth.logLevel`, `auth.logging.*` (console / file, compact JSON, query strings, PII) and `auth.metrics.otlpEndpoint` (ASP.NET Core metrics to an OpenTelemetry collector).

## Image

`image.registry`, `image.repository`, `image.tag` (default `4.1`) and an optional `image.digest` (rendered as `repository:tag@digest`).

## Upgrade from chart 0.9.x

Chart 0.9.x created the env Secret `<release>-authorizationserver-envvars` from plain values (connection string, certificate master password, admin client) and `<release>-authorizationserver-external-idp-config` from `files/`. To move these values into existing Secrets, copy them **before** `helm upgrade`. Both Secrets belong to the release: the upgrade rewrites the first one and deletes the second one, so do not reference them as existing Secrets.

```powershell
$d = (kubectl get secret <release>-authorizationserver-envvars -n <namespace> -o json | ConvertFrom-Json).data
$i = (kubectl get secret <release>-authorizationserver-external-idp-config -n <namespace> -o json | ConvertFrom-Json).data
function dec($b) { [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($b)) }

kubectl create secret generic auth-db -n <namespace> --from-literal="AS_ConnectionStrings__postgresql=$(dec $d.AS_ConnectionStrings__postgresql)"
kubectl create secret generic auth-cert-master -n <namespace> --from-literal="AS_Service__CertificateMasterPassword=$(dec $d.AS_Service__CertificateMasterPassword)"
kubectl create secret generic auth-admin-client -n <namespace> --from-literal="AS_Service__CreateAdminClientID=$(dec $d.AS_Service__CreateAdminClientID)" --from-literal="AS_Service__CreateAdminClientSecret=$(dec $d.AS_Service__CreateAdminClientSecret)"
$tmp = New-TemporaryFile
[IO.File]::WriteAllBytes($tmp, [Convert]::FromBase64String($i.'external-idp-config.json'))
kubectl create secret generic auth-idp-config -n <namespace> --from-file="external-idp-config.json=$tmp"
Remove-Item $tmp; Remove-Variable d, i
```

Compare the key sizes of old and new Secrets (`kubectl describe secret ...`), then set `auth.existingDatabaseConnectionStringSecret`, `auth.existingCertificateMasterPasswordSecret`, `auth.existingAdminClientSecret` and `auth.externalIdpConfigSecret` and run `helm upgrade`. The resource names stay the same (chart name `authorizationserver`).

Chart 0.9.x and 0.10.0 wrote the env Secret with `stringData`. Kubernetes stores it as `data`, so keys that are no longer rendered stay in the Secret after the upgrade (the server reads the existing Secrets anyway, they come later in `envFrom`). Remove the leftovers once:

```powershell
kubectl patch secret <release>-authorizationserver-envvars -n <namespace> --type=json -p '[{"op":"remove","path":"/data"}]'
kubectl rollout restart deployment/<release>-authorizationserver -n <namespace>
```

Since 0.10.1 the chart writes `data`, and Helm removes keys that are no longer rendered.

Old release revisions (`sh.helm.release.v1.<release>.v*`) contain the old chart including `files/`. If an IdP configuration file with a client secret was part of the chart folder, delete the old revisions after a successful upgrade.

## Chart 0.10.1

- The env Secret uses `data` instead of `stringData`, so keys that are no longer rendered are removed on upgrade (e.g. after switching to existing Secrets).
- PodSecurity `restricted` by default: `podSecurityContext` (`runAsNonRoot`, seccomp `RuntimeDefault`) and `securityContext` (`allowPrivilegeEscalation: false`, drop all capabilities) for the server and the init jobs (`cert-init`, `db-init`); `serviceAccount.automount: false`.
- Neutral example values, readme: "Where to maintain the IdP configuration", upgrade from 0.9.x.
