# container-scripts

Helm charts and umbrella charts for running Skilja products on Kubernetes.

> **Currently published:** Authorization Server, Vinna platform, VIA (Batch Review, Field Review,
> Validation Service, Lookup Service) and LAERA (AI Server, Classification / Extraction Designer and Monitor).

## Structure

```
container-scripts/
├── charts/       # individual subcharts (can be installed standalone)
└── umbrellas/    # umbrella charts bundling several subcharts
```

### Charts (`charts/`)

| Chart | Description |
|---|---|
| `auth-chart` | Authorization Server (OpenID Connect), chart name `authorizationserver`. Install first, all other products use it |
| `vinna` | Vinna platform: designtime, runtime, system monitor, web apps (Process Editor / Monitor, System Monitor) and activity servers |
| `batchreview` | Batch Review web frontend (nginx) |
| `fieldreview` | Field Review web frontend (nginx), requires `validationservice` |
| `validationservice` | Validation Service |
| `lookupservice` | Lookup Service |
| `aiserver` | AI Server (LAERA), optional GPU |
| `clsdesigner` | Classification Designer (LAERA), chart name `classification-designer` |
| `clsmonitor` | Classification Monitor / Online Learning (LAERA), chart name `classification-monitor` |
| `iedesigner` | Extraction Designer (LAERA), chart name `extraction-designer` |
| `iemonitor` | Extraction Monitor / Online Learning (LAERA), chart name `extraction-monitor` |
| `sitemanagement` | Site Management Tool (LAERA): Secret for the interactive admin CLI, no workload |

Each chart has its own `prerequisites.md` (VIA, LAERA) or `readme.md` (Authorization Server, Vinna) describing required secrets, dependencies and installation notes.

### Deployment order

1. Database (not part of this repository)
2. Authorization Server (`auth-chart`)
3. Vinna platform (`vinna`)
4. VIA (`umbrella-via`) and / or LAERA (`umbrella-laera`)

### Umbrellas (`umbrellas/`)

| Umbrella | Contents |
|---|---|
| `umbrella-laera` | AI Server, Classification / Extraction Designer and Monitor, Site Management Tool (requires an existing Auth Server) |
| `umbrella-via` | Batch Review, Field Review, Validation Service and Lookup Service (requires an existing Vinna platform and Auth Server) |

## Prerequisites

- Kubernetes cluster and `kubectl`
- [Helm](https://helm.sh/) 3.x or 4.x (OCI support is built in)
- Database server: PostgreSQL (recommended) or Microsoft SQL Server, not part of this repository
- Ingress controller **or** a Gateway API implementation with an existing Gateway (see `umbrellas/README.md` and the chart readmes)
- Access to the container registry
- Required secrets (see the `prerequisites.md` or `readme.md` of the respective chart)

## Installation

Every chart and umbrella is published as an OCI artifact to the GitHub Container Registry when a new
`version` is merged to `main`, so no clone is needed: `oci://ghcr.io/skiljagmbh/charts/<chart name>`
(the chart name from `Chart.yaml`, see the tables above). The available versions are listed under
**Packages** of this repository.

```bash
helm show chart oci://ghcr.io/skiljagmbh/charts/vinna --version <version>      # check a version
helm show values oci://ghcr.io/skiljagmbh/charts/vinna --version <version>     # default values

helm upgrade --install auth  oci://ghcr.io/skiljagmbh/charts/authorizationserver --version <version> -n <namespace> -f <values.yaml>
helm upgrade --install vinna oci://ghcr.io/skiljagmbh/charts/vinna               --version <version> -n <namespace> -f <values.yaml>
helm upgrade --install via   oci://ghcr.io/skiljagmbh/charts/umbrella-via        --version <version> -n <namespace> -f <values.yaml>
helm upgrade --install laera oci://ghcr.io/skiljagmbh/charts/umbrella-laera      --version <version> -n <namespace> -f <values.yaml>
```

Always pin `--version`. Keep your own values files (without secrets) in your deployment repository.

**Upgrades:** read the upgrade sections in the chart's `readme.md` / `prerequisites.md` before moving to a new
chart version, some versions need manual steps (e.g. Vinna "Upgrade from chart 0.1.x", Authorization
Server "Upgrade from chart 0.9.x").

### From a local clone

Charts without dependencies (e.g. `auth-chart`, `vinna`) are installed directly from their folder:

```bash
helm upgrade --install vinna charts/vinna -n <namespace> -f <values.yaml>
```

Umbrellas:

1. Read the `prerequisites.md` of the umbrella or chart and create the required secrets.
2. Resolve dependencies:

   ```bash
   cd umbrellas/umbrella-via        # or umbrellas/umbrella-laera
   helm dependency update
   ```

3. Install or upgrade:

   ```bash
   helm upgrade --install via . -n <namespace> -f values.yaml -f <values-prod.yaml> --wait --timeout 10m
   ```

Individual components can be toggled in the umbrella via `<chart-name>.enabled`.

## Development

- New subcharts live in `charts/<name>` and are referenced in the umbrella as `file://../../charts/<name>`.
- Bump the `version` in a chart's `Chart.yaml` whenever you change it.
- After changing dependencies, run `helm dependency update` and commit the updated `Chart.lock`. The `.tgz` archives in the umbrella's `charts/` folder are not versioned.
- Before committing, run `helm lint .` and `helm template .`

## Conventions

- Secrets never belong in the repo. Values files only reference secret names and keys.
- Branch naming: `users/<Name>/<topic>`

## License

The Helm charts, scripts and documentation in this repository are licensed under the
[MIT License](LICENSE). The Skilja container images referenced by these charts are proprietary
software and are subject to Skilja's own license terms.
