# Vinna Helm Chart Documentation

This document provides an overview of the configurable settings for the Vinna Helm chart.
Each section corresponds to a top-level key in the `values.yml` file, detailing the available configuration options.
The settings are organized into tables with the following columns:

- **Key**: The configuration key.
- **Type**: The data type of the configuration value (e.g., string, boolean, array).
- **Default**: The default value for the configuration key.
- **Description**: A brief description of what the configuration key does.

A Kubernetes installation has only a few minimal requirements:

- A database server that is reachable from all backend services.
  We recommend PostgreSQL.
- An Authorization Server that is reachable by all backend services and by frontend applications like websites and rich clients.
  It's URL is configured as the `authority`.
- Ingress or Gateway API routes to the frontend and backend services (`ingress` / `gateway` sections, paths per component).
- Ingress already being configured with a TLS certificate, as the authority must be on https.

If the configured database user has sufficient permissions, and an administrative client ID + secret are configured,
the installation handles the bootstrapping itself.

A typical Vinna installation consists of

- a designtime backend service with the Process Editor frontend, reachable as 2 services.
- a runtime backend for configuration, process and document service.
  It's frontend is the Process Monitor.
  The runtime and Process Monitor are made up of 2 services.
- one or more Activity Servers, each a StatefulSet with a headless service and one service per pod (`<name>-<n>`), because the runtime calls the pods by their name.
- the System Monitor (sysmon) backend service, with the System Monitor frontend.
  The System Monitor can be individually disabled, and requires the runtime to be enabled.
  The backend and frontend make up 2 services.

## Deployment order and related charts

A complete installation consists of separate deployments, installed in this order:

All charts are published in [SkiljaGmbH/container-scripts](https://github.com/SkiljaGmbH/container-scripts) once they are ready.

| # | Deployment | Chart |
|---|---|---|
| 0 | Databases (PostgreSQL / SQL Server) | prerequisite, not part of these charts |
| 1 | Authorization Server | auth chart; always first, all other components register their clients there |
| 2 | Vinna platform | this chart |
| 3 | VIA (Field Review, Batch Review, Validation Service, Lookup Service) | VIA charts |
| 4 | LAERA, including the AI Server | LAERA charts |

### LAERA activity server vs. AI Server

- **LAERA activity server** (this chart): an additional `activityServer` entry with a LAERA launcher image (e.g. `vinna_activitylauncher:4.2-laera8.0-llm`, CUDA variants available). It runs the Information Extraction, Lesa and Classification activities inside the Vinna platform. For GPU images see "Activity servers on special hardware".
- **AI Server** (LAERA deployment, not this chart): handles generative AI, e.g. LLM prompt extraction. These requests always go through the AI Server, which is deployed with the LAERA charts.

## Global settings

Global settings influence the entire installation.
The EULA must be accepted (`acceptEula`) before anything works.
You can trust all self signed SSL certificates, or define specific certificates to be trusted by thumbprint.
The `authority` is the Authorization Server URL that is used by all parts of the installation.
The `publicHost` (default: the first host of `gateway.hostnames` or `ingress.hosts`) and `externalPort` build all external URLs. The port is usually `443` and is then omitted.
They allow to configure how to bootstrap the application (`setup.*`), the default logging approach (`logging.*`).

| Key                     | Type    | Default                     | Description                                                                                     |
|-------------------------|---------|-----------------------------|-------------------------------------------------------------------------------------------------|
| `acceptEula`              | string  | "n"                         | Accept the End User License Agreement (EULA). Must be set to "y" to use the application.        |
| `trustSslCertificates`    | boolean | false                       | Trust all SSL certificates. **Lab use only**, see the warning below.            |
| `trustedCertHashes`       | array   | []                          | List of hashes for trusted certificates that are not otherwise trusted.                        |
| `authority`               | string  | "<https://k8s.local/auth>" | URL of the Authorization Server. Use the public (ingress) URL.                                 |
| `publicHost`              | string  | ""                         | Host name for all external URLs (redirect URIs, service endpoints). Empty: first host of `gateway.hostnames` / `ingress.hosts`. Required without Ingress and Gateway. |
| `externalPort`            | int     | 443                        | External port, used for the external URLs (443 is omitted).                                     |
| `image.registry`          | string  | "docker.io"                 | Image registry to use.                                                                         |
| `image.pullPolicy`        | string  | "IfNotPresent"              | Global default pull policy for images.                                                         |
| `image.tag`               | string  | "4.2"                  | Overrides the image tag. Defaults to the chart appVersion.                                      |
| `logging.loglevel`        | string  | "Information"               | Default log level for the application.                                                         |
| `logging.writejson`       | boolean | false                       | Write logs in JSON format if true. Useful for log aggregation tools.                           |
| `logging.httpRequestLoggingIncludesQuery` | boolean | false         | Include query strings in HTTP request logs. Can expose confidential data, enable only for troubleshooting. |
| `setup.auth_admin_client_id` | string | ""                         | Client ID for the admin client used to register services with the authorization server.         |
| `setup.auth_admin_client_secret` | string | ""                     | Client secret for the admin client used to register services with the authorization server.     |
| `setup.keepJobs`          | boolean | false                       | Keep setup jobs for debugging installation issues.                                              |
| `setup.existingSecret`    | string  | ""                          | Existing Secret with the admin client id / secret, replaces the two values above. |
| `setup.existingSecretIdKey` / `existingSecretSecretKey` | string | "AuthAdminClientId" / "AuthAdminClientSecret" | Keys inside `setup.existingSecret`. |

> **Warning:** `trustSslCertificates: true` makes all services and setup jobs accept any TLS certificate when they call the Authorization Server (OIDC discovery, admin login, tokens, introspection). A man-in-the-middle on that path can read client secrets and tokens, and the job logs show `Trusting all SSL certificates`. Use it only for lab setups with self-signed certificates. For production set `trustSslCertificates: false`; with a public certificate on the ingress/gateway nothing else is needed, with an own CA or a self-signed certificate add its thumbprint to `trustedCertHashes`.

## Designtime Configuration

The designtime backend service is the heart of the application, responsible for critical operations during the application's design phase.
Only a single instance of this service is deployed, emphasizing its central role in the system.

For a simple setup, you just need to ensure that the database provide and the connection string are correct.
If client credentials are not explicitly provided, they will be automatically generated.
This process requires valid authorization admin credentials (setup.auth_admin_client_id and setup.auth_admin_client_secret) to register the service with the authorization server.

| Key                         | Type    | Default                                                                                     | Description                                                                                     |
|-----------------------------|---------|---------------------------------------------------------------------------------------------|-------------------------------------------------------------------------------------------------|
| `enabled`                     | boolean | true                                                                                        | Enable or disable the designtime service.                                                      |
| `image.repository`            | string  | skilja/vinna_designtime                                                                     | Docker image repository for the designtime service.                                            |
| `image.pullPolicy`            | string  | IfNotPresent                                                                                | Image pull policy for the designtime service.                                                  |
| `image.tag`                   | string  | ""                                                                                         | Overrides the image tag for the designtime service.                                            |
| `replicaCount`                | int     | 1                                                                                          | Number of designtime pods to deploy.                                                           |
| `podAnnotations`              | object  | {}                                                                                         | Annotations to add to the designtime pods.                                                     |
| `podLabels`                   | object  | {}                                                                                         | Labels to add to the designtime pods.                                                          |
| `resources.requests.memory`   | string  | "256Mi"                                                                                    | Memory requested for the designtime pods.                                                      |
| `resources.requests.cpu`      | string  | "100m"                                                                                     | CPU requested for the designtime pods.                                                         |
| `resources.limits.memory`     | string  | "512Mi"                                                                                    | Maximum memory allowed for the designtime pods.                                                |
| `resources.limits.cpu`        | string  | "200m"                                                                                     | Maximum CPU allowed for the designtime pods.                                                   |
| `autoscaling.enabled`         | boolean | false                                                                                      | Enable or disable autoscaling for the designtime service.                                       |
| `autoscaling.minReplicas`     | int     | 1                                                                                          | Minimum number of replicas for autoscaling.                                                    |
| `autoscaling.maxReplicas`     | int     | 5                                                                                          | Maximum number of replicas for autoscaling.                                                    |
| `autoscaling.targetCPUUtilizationPercentage` | int | 80                                                                                     | Target CPU utilization percentage for autoscaling.                                             |
| `autoscaling.targetMemoryUtilizationPercentage` | int | 80                                                                                 | Target memory utilization percentage for autoscaling.                                          |
| `logging.loglevel`            | string  | Information                                                                                | Log level for the designtime service.                                                          |
| `logging.writejson`           | boolean | null                                                                                       | Write logs in JSON format if set to true.                                                      |
| `logging.httpRequestLoggingIncludesQuery` | boolean | null                                                                                 | Include query strings in HTTP request logs if set to true.                                     |
| `pathBase`                    | string  | "/dt"                                                                                     | Base path for the designtime service.                                                          |
| `client_id`                   | string  | ""                                                                                         | Client ID for the designtime service.                                                          |
| `client_secret`               | string  | ""                                                                                         | Client secret for the designtime service.                                                      |
| `databaseProvider`            | string  | "postgresql"                                                                               | Database provider for the designtime service: `postgresql` or `mssql`.                          |
| `databaseConnectionStringPostgresql` | string | "Host=postgresql; Port=5432;Database=vinna; Search Path=dt; Userid=postgres; Password=secretPwd; Pooling=true; MinPoolSize=1; MaxPoolSize=50; Timeout=15; SslMode=Disable;" | PostgreSQL connection string for the designtime service.                                       |
| `automaticDatabaseMigration`  | boolean | true                                                                                       | Enable automatic database migration for the designtime service.                                |
| `signalRBackplaneEnabled`     | boolean | false                                                                                      | Enable SignalR backplane for the designtime service.                                           |
| `signalRBackplaneEndpoint`    | string  | ""                                                                                         | SignalR backplane endpoint for the designtime service.                                         |
| `openTelemetry` | object | {} | Overrides single keys of the global `openTelemetry` block for this component (see OpenTelemetry). |
| `debug.printConfigs`          | boolean | false                                                                                      | Print designtime configuration settings for debugging.                                         |
| `debug.printSettings`         | boolean | false                                                                                      | Print designtime settings for debugging.                                                       |
| `debug.testDatabaseConnection` | boolean | false                                                                                     | Test database connection during designtime initialization.                                     |
| `volumes`                     | array   | []                                                                                         | Additional volumes for the designtime pods.                                                    |
| `volumeMounts`                | array   | []                                                                                         | Additional volume mounts for the designtime pods.                                              |

### Process Editor Configuration

The Process Editor configuration does not need to be adjusted if the clients are automatically registered with the Authorization Server.
In case the Process Editor Client ID already exists, set `client_id` to that value.

| Key                         | Type    | Default                                                                                     | Description                                                                                     |
|-----------------------------|---------|---------------------------------------------------------------------------------------------|-------------------------------------------------------------------------------------------------|
| `enabled`                   | boolean | true                                                                                        | Deploy the Process Editor. Requires its backend (see "Modules and valid combinations").                 |
| `path`                      | string  | "/processeditor" (PE), "/processmonitor" (PM), "/systemmonitor" (SM)                         | URL path of the web app (Ingress / HTTPRoute, redirect URI, nginx location). Not `/`.          |
| `postLogoutRedirectUri`     | string  | ""                                                                                         | Optional post-logout redirect URI of the client registration; defaults to the redirect URI.    |
| `image.repository`            | string  | skilja/vinna_processeditor                                                                  | Docker image repository for the process editor service.                                         |
| `image.pullPolicy`            | string  | IfNotPresent                                                                                | Image pull policy for the process editor service.                                               |
| `image.tag`                   | string  | ""                                                                                         | Overrides the image tag for the process editor service.                                         |
| `replicaCount`                | int     | 1                                                                                          | Number of process editor pods to deploy.                                                       |
| `podAnnotations`              | object  | {}                                                                                         | Annotations to add to the process editor pods.                                                  |
| `podLabels`                   | object  | {}                                                                                         | Labels to add to the process editor pods.                                                       |
| `resources.requests.memory`   | string  | "256Mi"                                                                                    | Memory requested for the process editor pods.                                                   |
| `resources.requests.cpu`      | string  | "100m"                                                                                     | CPU requested for the process editor pods.                                                      |
| `resources.limits.memory`     | string  | "512Mi"                                                                                    | Maximum memory allowed for the process editor pods.                                             |
| `resources.limits.cpu`        | string  | "200m"                                                                                     | Maximum CPU allowed for the process editor pods.                                                |
| `autoscaling.enabled`         | boolean | false                                                                                      | Enable or disable autoscaling for the process editor service.                                   |
| `autoscaling.minReplicas`     | int     | 1                                                                                          | Minimum number of replicas for autoscaling.                                                     |
| `autoscaling.maxReplicas`     | int     | 3                                                                                          | Maximum number of replicas for autoscaling.                                                     |
| `autoscaling.targetCPUUtilizationPercentage` | int | 80                                                                                     | Target CPU utilization percentage for autoscaling.                                              |
| `autoscaling.targetMemoryUtilizationPercentage` | int | 80                                                                                 | Target memory utilization percentage for autoscaling.                                           |
| `client_id`                   | string  | ""                                                                                         | Client ID for the process editor service.                                                       |

## Runtime Configuration

The runtime service is a critical component of the application, responsible for executing processes and managing runtime operations.
It is designed to be scalable and configurable to meet various deployment needs.

| Key                         | Type    | Default                                                                                     | Description                                                                                     |
|-----------------------------|---------|---------------------------------------------------------------------------------------------|-------------------------------------------------------------------------------------------------|
| `enabled`                   | boolean | true                                                                                        | Enable or disable the runtime service.                                                         |
| `image.repository`          | string  | skilja/vinna_runtime                                                                        | Docker image repository for the runtime service.                                               |
| `image.pullPolicy`          | string  | IfNotPresent                                                                                | Image pull policy for the runtime service.                                                     |
| `image.tag`                 | string  | ""                                                                                         | Overrides the image tag for the runtime service.                                               |
| `replicaCount`              | int     | 1                                                                                          | Number of runtime pods to deploy.                                                              |
| `podAnnotations`            | object  | {}                                                                                         | Annotations to add to the runtime pods.                                                        |
| `podLabels`                 | object  | {}                                                                                         | Labels to add to the runtime pods.                                                             |
| `resources.requests.memory` | string  | "256Mi"                                                                                    | Memory requested for the runtime pods.                                                         |
| `resources.requests.cpu`    | string  | "100m"                                                                                     | CPU requested for the runtime pods.                                                            |
| `resources.limits.memory`   | string  | "512Mi"                                                                                    | Maximum memory allowed for the runtime pods.                                                   |
| `resources.limits.cpu`      | string  | "200m"                                                                                     | Maximum CPU allowed for the runtime pods.                                                      |
| `autoscaling.enabled`       | boolean | false                                                                                      | Enable or disable autoscaling for the runtime service.                                          |
| `autoscaling.minReplicas`   | int     | 1                                                                                          | Minimum number of replicas for autoscaling.                                                    |
| `autoscaling.maxReplicas`   | int     | 5                                                                                          | Maximum number of replicas for autoscaling.                                                    |
| `autoscaling.targetCPUUtilizationPercentage` | int | 80                                                                                     | Target CPU utilization percentage for autoscaling.                                             |
| `autoscaling.targetMemoryUtilizationPercentage` | int | 80                                                                                 | Target memory utilization percentage for autoscaling.                                          |
| `logging.loglevel`          | string  | Information                                                                                | Log level for the runtime service.                                                             |
| `logging.writejson`         | boolean | null                                                                                       | Write logs in JSON format if set to true.                                                      |
| `logging.httpRequestLoggingIncludesQuery` | boolean | null                                                                                 | Include query strings in HTTP request logs if set to true.                                     |
| `pathBase`                  | string  | "/rt"                                                                                     | Base path for the runtime service.                                                             |
| `client_id`                 | string  | ""                                                                                         | Client ID for the runtime service.                                                             |
| `client_secret`             | string  | ""                                                                                         | Client secret for the runtime service.                                                         |
| `databaseProvider`          | string  | "postgresql"                                                                               | Database provider for the runtime service: `postgresql` or `mssql`.                             |
| `databaseConnectionStringPostgresql` | string | "Host=postgresql; Port=5432; Database=vinna; Search Path=rt; Userid=postgres; Password=secretPwd; Pooling=true; MinPoolSize=1; MaxPoolSize=20; Timeout=15; SslMode=Disable;" | PostgreSQL connection string for the runtime service.                                          |
| `automaticDatabaseMigration` | boolean | true                                                                                       | Enable automatic database migration for the runtime service.                                   |
| `documentStorages`          | array   |                                                                                            | Document storage configuration for the runtime service.                                        |
| `signalRBackplaneEnabled`   | boolean | false                                                                                      | Enable SignalR backplane for the runtime service.                                              |
| `signalRBackplaneEndpoint`  | string  | ""                                                                                         | SignalR backplane endpoint for the runtime service.                                            |
| `openTelemetry` | object | {} | Overrides single keys of the global `openTelemetry` block for this component (see OpenTelemetry). |
| `debug.printConfigs`        | boolean | false                                                                                      | Print runtime configuration sources used for debugging.                                        |
| `debug.printSettings`       | boolean | false                                                                                      | Print runtime settings for debugging. **Outputs sensitive information into log files**         |
| `debug.testDatabaseConnection` | boolean | false                                                                                     | Test database connection during runtime initialization.                                        |
| `volumes`                   | array   | []                                                                                         | Additional volumes for the runtime pods.                                                       |
| `volumeMounts`              | array   | []                                                                                         | Additional volume mounts for the runtime pods.                                                 |

### Process Monitor Configuration

The Process Monitor configuration allows you to monitor and manage processes within the application.
It is installed when `runtime.enabled` and `processMonitor.enabled` are true.
Similar to other components, it can be scaled and customized to fit deployment requirements.

| Key                         | Type    | Default                                                                                     | Description                                                                                     |
|-----------------------------|---------|---------------------------------------------------------------------------------------------|-------------------------------------------------------------------------------------------------|
| `enabled`                   | boolean | true                                                                                        | Deploy the Process Monitor. Requires its backend (see "Modules and valid combinations").                 |
| `path`                      | string  | "/processeditor" (PE), "/processmonitor" (PM), "/systemmonitor" (SM)                         | URL path of the web app (Ingress / HTTPRoute, redirect URI, nginx location). Not `/`.          |
| `postLogoutRedirectUri`     | string  | ""                                                                                         | Optional post-logout redirect URI of the client registration; defaults to the redirect URI.    |
| `image.repository`          | string  | skilja/vinna_processmonitor                                                                 | Docker image repository for the process monitor service.                                       |
| `image.pullPolicy`          | string  | IfNotPresent                                                                                | Image pull policy for the process monitor service.                                             |
| `image.tag`                 | string  | ""                                                                                         | Overrides the image tag for the process monitor service.                                       |
| `replicaCount`              | int     | 1                                                                                          | Number of process monitor pods to deploy.                                                      |
| `podAnnotations`            | object  | {}                                                                                         | Annotations to add to the process monitor pods.                                                |
| `podLabels`                 | object  | {}                                                                                         | Labels to add to the process monitor pods.                                                     |
| `resources.requests.memory` | string  | "256Mi"                                                                                    | Memory requested for the process monitor pods.                                                 |
| `resources.requests.cpu`    | string  | "100m"                                                                                     | CPU requested for the process monitor pods.                                                    |
| `resources.limits.memory`   | string  | "512Mi"                                                                                    | Maximum memory allowed for the process monitor pods.                                           |
| `resources.limits.cpu`      | string  | "200m"                                                                                     | Maximum CPU allowed for the process monitor pods.                                              |
| `autoscaling.enabled`       | boolean | false                                                                                      | Enable or disable autoscaling for the process monitor service.                                 |
| `autoscaling.minReplicas`   | int     | 1                                                                                          | Minimum number of replicas for autoscaling.                                                    |
| `autoscaling.maxReplicas`   | int     | 3                                                                                          | Maximum number of replicas for autoscaling.                                                    |
| `autoscaling.targetCPUUtilizationPercentage` | int | 80                                                                                     | Target CPU utilization percentage for autoscaling.                                             |
| `autoscaling.targetMemoryUtilizationPercentage` | int | 80                                                                                 | Target memory utilization percentage for autoscaling.                                          |
| `client_id`                 | string  | ""                                                                                         | Client ID for the process monitor service.                                                     |

### Activity Server Configuration

`activityServer` is a map: one activity server deployment (StatefulSet) per key, the key is its name. Every entry inherits `activityServerDefaults` and only sets the keys it changes; maps such as `resources` or `image` are merged key by key.
The name must consist of lower case letters, digits and `-` (max. 30 characters), it becomes part of the StatefulSet, Service and client names.
Each instance can be individually enabled or disabled (`activityServer.<name>.enabled`).

```yaml
activityServer:
  default: {}                          # all settings from activityServerDefaults
  laera:                               # LAERA activities on a GPU node
    configuration: "All_withLaera"
    image: { repository: skilja/vinna_activitylauncher, tag: 4.2-laera8.0-llm-cuda }
    resources: { limits: { memory: 16Gi } }
    runtimeClassName: nvidia
    nodeSelector: { hardware/gpu: nvidia }
```
If a named activity server is disabled or removed, Helm removes its Kubernetes objects; its client in the Authorization Server stays and can be deleted manually.

Some Activities require specialized images that provide additional resources or applications inside.
For example, OCR activities can require graphics card support that is provided by a different image than `skilja/vinna_activitylauncher`.
Or some activities have higher memory requirements than normal activities, and you'd like to have them contained in a specialized deployment with higher resources configured.
`configuration` is the name of the Activity Server configuration in Vinna (defined in the Process Editor); it does not have to match the entry name. A configuration that does not exist yet gets no activities.

The table lists the keys of `activityServerDefaults`, which can be overridden per entry.

| Key                         | Type    | Default                                                                                     | Description                                                                                     |
|-----------------------------|---------|---------------------------------------------------------------------------------------------|-------------------------------------------------------------------------------------------------|
| `enabled`                   | boolean | true                                                                                        | Enable or disable the activity server instance.                                                |
| `image.repository`          | string  | skilja/vinna_activitylauncher                                                               | Docker image repository for the activity server instance.                                      |
| `image.pullPolicy`          | string  | IfNotPresent                                                                                | Image pull policy for the activity server instance.                                            |
| `image.tag`                 | string  | ""                                                                                         | Overrides the image tag for the activity server instance.                                      |
| `replicaCount`              | int     | 1                                                                                          | Number of activity server pods to deploy.                                                      |
| `podAnnotations`            | object  | {}                                                                                         | Annotations to add to the activity server pods.                                                |
| `podLabels`                 | object  | {}                                                                                         | Labels to add to the activity server pods.                                                     |
| `labels`                    | object  | { app.kubernetes.io/component: activityserver-default, app.kubernetes.io/part-of: vinna }  | Additional labels for the activity server pods.                                                |
| `resources.requests.memory` | string  | "256Mi"                                                                                    | Memory requested for the activity server pods.                                                 |
| `resources.requests.cpu`    | string  | "100m"                                                                                     | CPU requested for the activity server pods.                                                    |
| `resources.limits.memory`   | string  | "512Mi"                                                                                    | Maximum memory allowed for the activity server pods.                                           |
| `resources.limits.cpu`      | string  | "200m"                                                                                     | Maximum CPU allowed for the activity server pods.                                              |
| `autoscaling.enabled`       | boolean | false                                                                                      | Enable or disable autoscaling for the activity server instance.                                |
| `autoscaling.minReplicas`   | int     | 1                                                                                          | Minimum number of replicas for autoscaling.                                                    |
| `autoscaling.maxReplicas`   | int     | 5                                                                                          | Maximum number of replicas for autoscaling.                                                    |
| `autoscaling.targetCPUUtilizationPercentage` | int | 80                                                                                     | Target CPU utilization percentage for autoscaling.                                             |
| `autoscaling.targetMemoryUtilizationPercentage` | int | 80                                                                                 | Target memory utilization percentage for autoscaling.                                          |
| `logging.loglevel`          | string  | Information                                                                                | Log level for the activity server instance.                                                    |
| `logging.writejson`         | boolean | null                                                                                       | Write logs in JSON format if set to true.                                                      |
| `logging.httpRequestLoggingIncludesQuery` | boolean | null                                                                                 | Include query strings in HTTP request logs if set to true.                                     |
| `client_id`                 | string  | ""                                                                                         | Client ID for the activity server instance.                                                    |
| `client_secret`             | string  | ""                                                                                         | Client secret for the activity server instance.                                                |
| `configuration`             | string  | "All"                                                                                      | Configuration name used by the activity server instance.                                       |
| `openTelemetry` | object | {} | Overrides single keys of the global `openTelemetry` block for this component (see OpenTelemetry). |
| `debug.printConfigs`        | boolean | false                                                                                      | Print activity server configuration sources used for debugging.                                |
| `debug.printSettings`       | boolean | false                                                                                      | Print activity server settings for debugging.                                                  |
| `debug.testDatabaseConnection` | boolean | false                                                                                     | Test database connection during activity server initialization.                                |
| `volumes`                   | array   | []                                                                                         | Additional volumes for the activity server pods.                                               |
| `volumeMounts`              | array   | []                                                                                         | Additional volume mounts for the activity server pods.                                         |

## System Monitor Service Configuration

The System Monitor service is responsible for monitoring the overall health and performance of the system.
It provides insights into system metrics and ensures the system operates within expected parameters.
This section is about the backend service.
It is only installed if the runtime service is enabled.

| Key                         | Type    | Default                                                                                     | Description                                                                                     |
|-----------------------------|---------|---------------------------------------------------------------------------------------------|-------------------------------------------------------------------------------------------------|
| `enabled`                   | boolean | true                                                                                        | Enable or disable the system monitor service.                                                         |
| `image.repository`          | string  | skilja/vinna_runtime                                                                        | Docker image repository for the system monitor service (runtime image).                        |
| `image.pullPolicy`          | string  | IfNotPresent                                                                                | Image pull policy for the system monitor service.                                              |
| `image.tag`                 | string  | ""                                                                                         | Overrides the image tag for the system monitor service.                                        |
| `replicaCount`              | int     | 1                                                                                          | Number of system monitor pods to deploy.                                                       |
| `podAnnotations`            | object  | {}                                                                                         | Annotations to add to the system monitor pods.                                                 |
| `podLabels`                 | object  | {}                                                                                         | Labels to add to the system monitor pods.                                                      |
| `resources.requests.memory` | string  | "256Mi"                                                                                    | Memory requested for the system monitor pods.                                                  |
| `resources.requests.cpu`    | string  | "100m"                                                                                     | CPU requested for the system monitor pods.                                                     |
| `resources.limits.memory`   | string  | "512Mi"                                                                                    | Maximum memory allowed for the system monitor pods.                                            |
| `resources.limits.cpu`      | string  | "200m"                                                                                     | Maximum CPU allowed for the system monitor pods.                                               |
| `autoscaling.enabled`       | boolean | false                                                                                      | Enable or disable autoscaling for the system monitor service.                                  |
| `autoscaling.minReplicas`   | int     | 1                                                                                          | Minimum number of replicas for autoscaling.                                                    |
| `autoscaling.maxReplicas`   | int     | 3                                                                                          | Maximum number of replicas for autoscaling.                                                    |
| `autoscaling.targetCPUUtilizationPercentage` | int | 80                                                                                     | Target CPU utilization percentage for autoscaling.                                             |
| `autoscaling.targetMemoryUtilizationPercentage` | int | 80                                                                                 | Target memory utilization percentage for autoscaling.                                          |
| `pathBase`                  | string  | "/sysmon"                                                                                  | Base path for the system monitor service.                                                      |
| `client_id`                 | string  | ""                                                                                         | Client ID for the system monitor service.                                                      |
| `client_secret`             | string  | ""                                                                                         | Client secret for the system monitor service.                                                  |
| `databaseProvider`          | string  | "postgresql"                                                                               | Database provider for the system monitor service: `postgresql` or `mssql`.                      |
| `databaseConnectionStringPostgresql` | string | "Host=postgresql; Port=5432; Database=vinna; Search Path=sysmon; Userid=postgres; Password=secretPwd; Pooling=true; MinPoolSize=1; MaxPoolSize=20; Timeout=15; SslMode=Disable;" | PostgreSQL connection string for the system monitor service.                                   |
| `automaticDatabaseMigration` | boolean | true                                                                                       | Enable automatic database migration for the system monitor service.                            |
| `openTelemetry` | object | {} | Overrides single keys of the global `openTelemetry` block for this component (see OpenTelemetry). |
| `debug.printConfigs`        | boolean | false                                                                                      | Print system monitor configuration sources used for debugging.                                 |
| `debug.printSettings`       | boolean | false                                                                                      | Print system monitor settings for debugging. **Outputs sensitive information into log files**  |
| `debug.testDatabaseConnection` | boolean | true                                                                                      | Test database connection during system monitor initialization.                                 |
| `volumes`                   | array   | []                                                                                         | Additional volumes for the system monitor pods.                                                |
| `volumeMounts`              | array   | []                                                                                         | Additional volume mounts for the system monitor pods.                                          |

### System Monitor Website Configuration

The System Monitor website provides a user interface for monitoring the overall health and performance of the system.
It complements the backend service by offering visual insights into system metrics.
It is installed when `sysmon.enabled` and `systemMonitor.enabled` are true.

| Key                         | Type    | Default                                                                                     | Description                                                                                     |
|-----------------------------|---------|---------------------------------------------------------------------------------------------|-------------------------------------------------------------------------------------------------|
| `enabled`                   | boolean | true                                                                                        | Deploy the System Monitor website. Requires its backend (see "Modules and valid combinations").                 |
| `path`                      | string  | "/processeditor" (PE), "/processmonitor" (PM), "/systemmonitor" (SM)                         | URL path of the web app (Ingress / HTTPRoute, redirect URI, nginx location). Not `/`.          |
| `postLogoutRedirectUri`     | string  | ""                                                                                         | Optional post-logout redirect URI of the client registration; defaults to the redirect URI.    |
| `image.repository`          | string  | skilja/vinna_systemmonitor                                                                  | Docker image repository for the system monitor website.                                        |
| `image.pullPolicy`          | string  | IfNotPresent                                                                                | Image pull policy for the system monitor website.                                              |
| `image.tag`                 | string  | ""                                                                                         | Overrides the image tag for the system monitor website.                                        |
| `replicaCount`              | int     | 1                                                                                          | Number of system monitor website pods to deploy.                                               |
| `podAnnotations`            | object  | {}                                                                                         | Annotations to add to the system monitor website pods.                                         |
| `podLabels`                 | object  | {}                                                                                         | Labels to add to the system monitor website pods.                                              |
| `resources.requests.memory` | string  | "256Mi"                                                                                    | Memory requested for the system monitor website pods.                                          |
| `resources.requests.cpu`    | string  | "100m"                                                                                     | CPU requested for the system monitor website pods.                                             |
| `resources.limits.memory`   | string  | "512Mi"                                                                                    | Maximum memory allowed for the system monitor website pods.                                    |
| `resources.limits.cpu`      | string  | "200m"                                                                                     | Maximum CPU allowed for the system monitor website pods.                                       |
| `autoscaling.enabled`       | boolean | false                                                                                      | Enable or disable autoscaling for the system monitor website.                                  |
| `autoscaling.minReplicas`   | int     | 1                                                                                          | Minimum number of replicas for autoscaling.                                                    |
| `autoscaling.maxReplicas`   | int     | 3                                                                                          | Maximum number of replicas for autoscaling.                                                    |
| `autoscaling.targetCPUUtilizationPercentage` | int | 80                                                                                     | Target CPU utilization percentage for autoscaling.                                             |
| `autoscaling.targetMemoryUtilizationPercentage` | int | 80                                                                                 | Target memory utilization percentage for autoscaling.                                          |
| `client_id`                 | string  | ""                                                                                         | Client ID for the system monitor website.                                                      |

## Chart 0.3.2

- The env Secrets (`<release>-dt-envvars`, `-rt-envvars`, `-rt-job-envvars`, `-sysmon-envvars`, `-activityserver-<name>-envvars`, `-global-secrets`) use `data` instead of `stringData`. `stringData` is write-only, so Helm left keys in the Secrets that are no longer rendered, e.g. connection strings after switching to `existingSecret`. With `data` they are removed on upgrade. The values are unchanged; the pods restart once because the checksum annotations change.
- Oracle removed (not supported by Vinna 4.2): `databaseProvider: oracle` is rejected by the validation.
- Example connection strings: designtime `MaxPoolSize=50` (was 20, exhausted while activity servers register their packages), readme tables `Pooling=true` (as in `values.yaml`), new section "Database connection pools".

### Moving connection strings into an existing Secret (releases installed before 0.3.2)

Copy the connection strings from the release Secrets **before** the upgrade (they belong to the release, so do not reference them as `existingSecret`):

```powershell
function dec($b) { [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($b)) }
$dt = (kubectl get secret <release>-dt-envvars -n <namespace> -o json | ConvertFrom-Json).data
$rt = (kubectl get secret <release>-rt-envvars -n <namespace> -o json | ConvertFrom-Json).data
$sm = (kubectl get secret <release>-sysmon-envvars -n <namespace> -o json | ConvertFrom-Json).data
kubectl create secret generic <release>-db -n <namespace> `
  --from-literal="designtime=$(dec $dt.GIULIA_ConnectionStrings__Designtime)" `
  --from-literal="runtime=$(dec $rt.GIULIA_ConnectionStrings__runtime)" `
  --from-literal="sysmon=$(dec $sm.GIULIA_ConnectionStrings__SystemMonitor)" `
  --from-literal="docstorage=$(dec $rt.GIULIA_Service__AutomaticDatabaseMigration__DocumentStorages__0__ConnectionString)"
Remove-Variable dt, rt, sm
```

Set `designtime/runtime/sysmon.existingSecret` and `runtime.documentStorages[].existingSecret` with these keys (see "Preparing database and secrets") and the admin client via `setup.existingSecret`, then check with `helm upgrade ... --dry-run=server` that the client ids stay the same (they are reused from the existing ConfigMaps / Secrets).

If the release was installed with a chart before 0.3.2, the old keys stay in the release Secrets once (the server uses the existing Secret anyway, the explicit `env` entries win). Remove them after the upgrade; keep `GIULIA_Service__ClientSecret`:

```powershell
kubectl patch secret <release>-dt-envvars -n <namespace> --type=json -p '[{"op":"remove","path":"/data/GIULIA_ConnectionStrings__Designtime"}]'
kubectl patch secret <release>-rt-envvars -n <namespace> --type=json -p '[{"op":"remove","path":"/data/GIULIA_ConnectionStrings__runtime"},{"op":"remove","path":"/data/GIULIA_Service__AutomaticDatabaseMigration__DocumentStorages__0__ConnectionString"}]'
kubectl patch secret <release>-rt-job-envvars -n <namespace> --type=json -p '[{"op":"remove","path":"/data/GIULIA_Service__AutomaticDatabaseMigration__DocumentStorages__0__ConnectionString"}]'
kubectl patch secret <release>-sysmon-envvars -n <namespace> --type=json -p '[{"op":"remove","path":"/data/GIULIA_ConnectionStrings__SystemMonitor"}]'
```

Old release revisions (`sh.helm.release.v1.<release>.v*`) still contain the old values with the connection strings; delete them after a successful upgrade.

## Chart 0.3.1

- **Gateway API:** the HTTPRoutes set `X-Forwarded-Host` (`gateway.setForwardedHost`, default `true`). Before, the runtime handed out its internal endpoints to clients behind a Gateway that does not send the header (e.g. Cilium).
- **Internal endpoints:** runtime (`ConfigurationServiceEndpoint`, `ProcessServiceEndpoint`, `DocumentServiceEndpoint`), sysmon (`SystemMonitorServiceEndpoint`) and designtime (`DesignerServiceEndpoint`) point to their Service (`http://<release>-rt|sysmon|dt:8080`) instead of `http://localhost:8080`, which pointed other pods to themselves.

No values changes needed, `helm upgrade` is enough. Designtime, runtime and sysmon pods restart (checksum annotation).

## Upgrade from chart 0.2.x to 0.3.0

Chart 0.3.0 changes the values structure for hosts and paths and several defaults:

| Before (0.2.x) | Now (0.3.0) |
|---|---|
| `ingress.dthosts`, `pehosts`, `rthosts`, `sysmonhosts`, `pmhosts`, `smhosts` | `ingress.hosts` (host names) + one path per component (see "Hosts and paths") |
| `ingress.pehost` / `pehostpath`, `pmhost` / `pmhostpath`, `smhost` / `smhostpath` | `publicHost` and `processEditor.path`, `processMonitor.path`, `systemMonitor.path` |
| HTTPRoute hosts from the `ingress.*hosts` lists | `gateway.hostnames` |
| `trustSslCertificates: true` | `false` |
| `logging.httpRequestLoggingIncludesQuery: true` | `false` |
| `serviceAccount.automount: true` (had no effect) | `false`, applied to all pods |
| empty `podSecurityContext` / `securityContext` | PodSecurity "restricted" defaults |
| per-component `labels` (had no effect) | removed, use `podLabels` |
| `activityServer` as list (`- name: default ...`) | map keyed by name (`activityServer: { default: {} }`) + `activityServerDefaults`; app.kubernetes.io/component is set from the name |

Ingress names change to `<release>-<component>` (e.g. `vinna-dt`); the old Ingress objects are removed by `helm upgrade`. The activity server StatefulSets keep their names, but their selector changes (immutable field): delete them before the upgrade with `kubectl delete statefulset -n <namespace> -l app.kubernetes.io/instance=<release>`. The activity servers are stateless, `helm upgrade` creates them again. Old keys in a values file are ignored: move hosts and paths before the upgrade, otherwise the defaults (`k8s.local`, standard paths) apply.

### Upgrade from chart 0.1.x

Tested on AWS EKS (ALB) from 0.1.0 to 0.3.1. In addition to the table above:

- Write the values new on the basis of the 0.3 `values.yaml` (`helm get values <release> --all` shows the old ones) instead of migrating them line by line.
- Keep `nameOverride` (and `fullnameOverride`) as before: they are part of the selector labels, which cannot change.
- Delete the activity server StatefulSets before the upgrade (selector / spec change); `helm upgrade --dry-run=server` does not detect this.
- Chart 0.1 does not set `Giulia_Service__Proxy__Authority`. Vinna 4.2 then ignores all `Proxy__*` endpoints and the configuration service hands out internal addresses (`localhost` + pod names) to every client. Since 0.2 the chart sets it from `authority`.
- With a shared AWS ALB the listener certificates are collected from the `alb.ingress.kubernetes.io/certificate-arn` annotations of all Ingresses: use the certificate of this release's host, otherwise TLS fails for the host (`SEC_E_WRONG_PRINCIPAL`).
- Move the connection strings into an existing Secret and clean up the old keys, see "Chart 0.3.2".

## Upgrade to Vinna 4.2

- **Activity server authorization:** the activity server now authorizes the activity trigger requests of the runtime (manual trigger of time driven activities in the Process Monitor). The activity server client needs "Allow introspection" = Yes in the Authorization Server. New installations create the client with `ClientRole: ActivityServer` through the runtime job, which sets this (confirmed for 4.2). The job never changes existing clients: after an upgrade set "Allow introspection" to Yes manually for the client of each activity server. Without it, the trigger fails with HTTP 400 in the activity server and `<anonymous>` in its log.
- `processEditor/processMonitor/systemMonitor.postLogoutRedirectUri` (optional) sets a post-logout redirect URI that differs from the redirect URI.
- `runtime.globalSystemMonitorUrl` (optional) sets `GIULIA_Service__SystemMonitor__GlobalSystemMonitorUrl`, the shared System Monitor URL for the Process Monitor.
- `activityServer.<name>.preferActivityFolder` (optional) sets `OPT_IN_ASSEMBLY_RESOLVER_PREFER_ACTIVITY_FOLDER` for .NET Framework activities.
- The 4.2 images run unprivileged and without a shell (Chiseled Ubuntu, unprivileged nginx). Use `kubectl port-forward` instead of `kubectl exec` for diagnostics.

## OpenTelemetry

Vinna 4.2 exports logs, traces and metrics via OpenTelemetry (`Giulia_OpenTelemetry__*`). The 4.1 keys (`metrics_otlpEndpoint`, `metrics_aspMetrics`) are not read by 4.2 and were removed. Telemetry is on as soon as `openTelemetry.endpoint` is set. `designtime`, `runtime`, `sysmon` and every `activityServer` entry can override single keys with their own `openTelemetry` map, which is merged over the global block.

| Key | Default | Description |
|---|---|---|
| `openTelemetry.endpoint` | `""` | Collector endpoint, empty = off |
| `openTelemetry.protocol` | `Grpc` | `Grpc` or `HttpProtobuf` |
| `openTelemetry.disabled.*` | `false` | `aspNetCoreMetrics`, `aspNetCoreTracing`, `sqlTracing`, `sqlMetrics`, `logging` |
| `openTelemetry.resourceAttributes` | `{}` | Additional resource attributes, e.g. `deployment.environment` |
| `openTelemetry.sampler` / `samplerArg` | `""` | `OTEL_TRACES_SAMPLER` / `OTEL_TRACES_SAMPLER_ARG` |
| `openTelemetry.serviceName` / `serviceNamespace` | `""` | `OTEL_SERVICE_NAME` / `OTEL_SERVICE_NAMESPACE` |

## Secrets from existing Kubernetes Secrets

Keep credentials out of the values and out of the Helm release:

| Key | Description |
|---|---|
| `setup.existingSecret` | Secret with the admin client id and secret. Replaces `setup.auth_admin_client_id/secret`. Keys: `setup.existingSecretIdKey` / `existingSecretSecretKey` (default `AuthAdminClientId` / `AuthAdminClientSecret`). The Secret of the Authorization Server chart can be used directly: `auth-admin-client` with `AS_Service__CreateAdminClientID` / `AS_Service__CreateAdminClientSecret`. |
| `designtime.existingSecret`, `runtime.existingSecret`, `sysmon.existingSecret` | Secret with the database connection string. Replaces `databaseConnectionString*`. |
| `runtime.documentStorages[].existingSecret` | Secret with the connection string of this document storage. Replaces `connectionString` of the entry. |
| `*.existingSecretKey` | Key inside that Secret, default `connectionString`. |

## Preparing database and secrets

The chart does not create database users or databases (that needs superuser rights) and does not generate the database password (the role must know it). Prepare them once before the first install. The examples use PostgreSQL, the namespace `vinna`, the role and database `vinna` and the Secret names used in `examples/values-additional-environment.yaml`; adapt the names to your setup.

### 1. Database role and empty database

Run as a PostgreSQL superuser (for CloudNativePG e.g. `kubectl exec -i -n <pg namespace> <primary pod> -c postgres -- psql -U postgres`):

```sql
CREATE ROLE vinna LOGIN PASSWORD '<db password>';
CREATE DATABASE vinna OWNER vinna;
```

The schemas (`dt`, `rt`, `sysmon`, `rt_doc1`, ...) are created by the `migrate-database` init containers on the first start (`automaticDatabaseMigration: true`), because the role owns the database. Use a password without `;`, `'` or `"` so it can be used in connection strings unchanged.

### 2. Connection strings

One Secret with one key per component; the keys are referenced by `*.existingSecretKey`:

```shell
kubectl create secret generic vinna-db -n vinna \
  --from-literal=designtime="Host=<pg host>;Port=5432;Database=vinna;Search Path=dt;Userid=vinna;Password=<db password>;Pooling=true;MinPoolSize=1;MaxPoolSize=50;Timeout=15;SslMode=Prefer;" \
  --from-literal=runtime="Host=<pg host>;Port=5432;Database=vinna;Search Path=rt;Userid=vinna;Password=<db password>;Pooling=true;MinPoolSize=1;MaxPoolSize=20;Timeout=15;SslMode=Prefer;" \
  --from-literal=sysmon="Host=<pg host>;Port=5432;Database=vinna;Search Path=sysmon;Userid=vinna;Password=<db password>;Pooling=true;MinPoolSize=1;MaxPoolSize=20;Timeout=15;SslMode=Prefer;" \
  --from-literal=docstorage="Host=<pg host>;Port=5432;Database=vinna;Search Path=rt_doc1;Userid=vinna;Password=<db password>;Pooling=true;MinPoolSize=1;MaxPoolSize=20;Timeout=15;SslMode=Prefer;"
```

```yaml
designtime: { existingSecret: vinna-db, existingSecretKey: designtime }
runtime:
  existingSecret: vinna-db
  existingSecretKey: runtime
  documentStorages:
    - { storageName: DefaultDocStorage, provider: postgresql, isDefault: true, existingSecret: vinna-db, existingSecretKey: docstorage }
sysmon: { existingSecret: vinna-db, existingSecretKey: sysmon }
```

Pool sizes as in the example: designtime 50, the others 20 (see "Database connection pools"). Without `MaxPoolSize` Npgsql uses 100 per connection string. (PowerShell: replace the line continuation `\` with a backtick.) To change a value later, render the Secret with `--dry-run=client -o yaml | kubectl apply -f -` and restart the affected pods (`kubectl rollout restart deployment/<release>-rt`, ...). Existing Secrets are not part of the checksum annotations (they are not rendered by the chart), so `helm upgrade` does not restart pods for them.

### 3. Admin client

The setup jobs need the admin client of the Authorization Server. In the same namespace as the auth chart, reference its Secret directly:

```yaml
setup:
  existingSecret: auth-admin-client
  existingSecretIdKey: AS_Service__CreateAdminClientID
  existingSecretSecretKey: AS_Service__CreateAdminClientSecret
```

Otherwise create an own Secret with the same id and secret as configured in the Authorization Server:

```shell
kubectl create secret generic vinna-admin-client -n vinna \
  --from-literal=AuthAdminClientId=<admin client id> \
  --from-literal=AuthAdminClientSecret=<admin client secret>
```

```yaml
setup: { existingSecret: vinna-admin-client }
```

### 4. Additional environment

A further environment (see "Add a second environment") can use the same role and database with its own schemas. Do **not** set a new password for the shared role, it would break the connection strings of the existing environment. Its Secret needs no `designtime` key:

```shell
kubectl create secret generic vinna-test-db -n vinna \
  --from-literal=runtime="Host=<pg host>;Port=5432;Database=vinna;Search Path=rt_test;Userid=vinna;Password=<db password>;SslMode=Prefer;" \
  --from-literal=sysmon="Host=<pg host>;Port=5432;Database=vinna;Search Path=sysmon_test;Userid=vinna;Password=<db password>;SslMode=Prefer;" \
  --from-literal=docstorage="Host=<pg host>;Port=5432;Database=vinna;Search Path=rt_doc1_test;Userid=vinna;Password=<db password>;SslMode=Prefer;"
```

The admin client Secret is shared. For a separate database instead of separate schemas, create a second role and database as in step 1.

## Image digests

Every image block (components and `activityServer.<name>.image`) has an optional `digest`. It is rendered as `repository:tag@digest`: the tag stays readable, Kubernetes pulls by digest. There is no global digest, because the chart deploys several different images. `image.repository` is required for every component; an `activityServer` entry without `image.repository` uses `skilja/vinna_activitylauncher`.

## Activity servers on special hardware

- `activityServer.<name>.runtimeClassName` sets the pod's `runtimeClassName` (e.g. `nvidia` for CUDA activities). The `RuntimeClass`, the NVIDIA container runtime on the node and a GPU node must exist outside the chart.
- `nodeSelector`, `affinity` and `tolerations` of an `activityServer` entry are **merged** with the global values. The global `kubernetes.io/arch: amd64` pin therefore stays in place when a launcher adds e.g. `hardware/gpu: nvidia`.
- `activityServer` is a map keyed by name. Values files and `--set` are merged per entry, e.g. `--set activityServer.default.replicaCount=3`. Keys missing in an entry come from `activityServerDefaults`.
- Do not scale with `kubectl scale`: the per-pod services (`<name>-<n>`) only exist up to `replicaCount` (or `autoscaling.maxReplicas`), so the runtime cannot reach additional pods, and the next `helm upgrade` resets the count. For a fixed count without load-based scaling use `autoscaling` with `minReplicas = maxReplicas` (requires metrics-server).

## Hosts and paths

Each component is served under one path on all configured host names:

| Component | Path value | Default |
|---|---|---|
| Designtime | `designtime.pathBase` | `/dt` |
| Process Editor | `processEditor.path` | `/processeditor` |
| Runtime | `runtime.pathBase` | `/rt` |
| Process Monitor | `processMonitor.path` | `/processmonitor` |
| Sysmon | `sysmon.pathBase` | `/sysmon` |
| System Monitor | `systemMonitor.path` | `/systemmonitor` |

The host names come from `ingress.hosts` or `gateway.hostnames`. All external URLs (redirect URIs registered in the Authorization Server, service endpoints of the web apps) use `publicHost`, by default the first of these host names. Paths must start with `/`, must not be the root and must be unique; rendering fails otherwise. A web app at the root of its own domain is not supported.

## GitOps and `helm template`

Client IDs and client secrets that are not set in the values are generated randomly and reused on upgrades through `lookup` of the existing ConfigMaps and Secrets. `lookup` only works against a cluster. With `helm template | kubectl apply`, Argo CD or another render without a cluster, every render creates new credentials that no longer match the clients registered in the Authorization Server. For such pipelines set `client_id` / `client_secret` of all components explicitly (or use `helm install` / `helm upgrade`).

## Configuration changes and pod restarts

Every Deployment and StatefulSet carries `checksum/...` annotations of the ConfigMaps and Secrets rendered by the chart (not of `existingSecret`s; after changing those, restart the pods with `kubectl rollout restart`). A `helm upgrade` that changes a component's configuration (e.g. `designtime.additionalEnvironments`, logging, OpenTelemetry, backplane) therefore restarts exactly the pods of that component; the services read their configuration only at startup. Without changes the checksums stay the same and no pod restarts. In renders without a cluster (see above) generated client secrets change on every render, and so do the checksums.

## Forwarded headers / reverse proxy

Designtime, runtime and sysmon use the `X-Forwarded-*` headers of the ingress or gateway for redirects and URLs. The product default accepts them from any network and for any host name (`forwardedHeaders.acceptFromAll: true`) and logs a warning about it. For production:

```yaml
forwardedHeaders:
  acceptFromAll: false
  knownNetworks: ["10.244.0.0/16"]       # pod network of the ingress / gateway pods
  allowedForwardedHosts: ["vinna.example.com"]
```

The lists only take effect with `acceptFromAll: false`; rendering fails for other combinations.

## Further 4.2 settings

| Key | Description |
|---|---|
| `designtime.additionalEnvironments[].clientId/clientSecret` | Only for an environment that uses a different Authorization Server. |
| `designtime.environmentRegistration.startupDelaySeconds/retries` | Timing of the environment registration (default 30 s, 3 retries). The designtime registers environments only at startup: restart it after adding an environment. |
| `<designtime/runtime/sysmon>.setupCommandTimeoutSeconds` | Command timeout of the database setup/migration (default 300), e.g. for Azure SQL. |
| `runtime.encryptDocumentConnectionStrings` | Encrypt the document storage connection strings in the runtime database. |
| `sysmon.activityLauncherServices` | Service names of the activity servers the System Monitor queries for work loads. Default: all enabled activity servers of the release. |
| `activityServer.<name>.description` | Description of the activity server. |
| `activityServer.<name>.disableFileSystemCleanup` | Keep deployed activity packages; only for activity servers that share the Activities folder. |

The runtime also sets `Giulia_Service__Proxy__Authority` (equal to `authority`) for the service discovery of external clients.

## Database migration and startup order

With `automaticDatabaseMigration: true`, designtime, runtime and sysmon create or migrate their database in an initContainer (`migrate-database`, command `setup database=<name>`) before the service container starts. The service therefore never starts against a missing schema; previously sysmon restarted once on every fresh install because the post-install job migrated the database while the pod was already running. The post-install jobs now only register the clients at the Authorization Server (`setup autoRegisterClients`). With more than one replica, each starting pod runs the migration; scale up after the first pod is ready.

Activity servers in Kubernetes and Docker always register as transient: they register at start, re-register every 60 s and deregister at stop. When a node fails, the activity server disappears from the list without an offline marker.

## Third-party components

| Component | Used for | License | Source | Included in chart |
|---|---|---|---|---|
| Valkey (optional, `valkey.enabled`) | SignalR backplane for designtime / runtime with more than one replica | BSD-3-Clause (Linux Foundation) | official image `valkey/valkey` on Docker Hub, https://valkey.io | No. The chart only references the image; it is pulled from the official source at install time. |

Valkey is an optional open source component installed alongside Vinna; it is not a Skilja product. Pin the version with `valkey.image.tag` / `digest`. For air-gapped installations, mirror the image and set `valkey.image.registry`. Valkey runs without persistence (pub/sub only); a restart only interrupts live updates for a moment, no data is lost.

## Environment name

`runtime.name` has no default and must be set for every release that contains a runtime (e.g. `Prod`, `Test`). Rendering fails without it, so a values file copied from another environment cannot silently reuse its name. After `helm install` / `upgrade`, NOTES warn if the environment name does not appear in the runtime or sysmon connection string (hint only, naming conventions differ; not checked with `existingSecret`).

## Modules and valid combinations

Every module can be switched off in the values, so one chart can build different releases (for example a PROD release and a TEST release).

| Key | Default | Requires |
|---|---|---|
| `designtime.enabled` | `true` | - |
| `processEditor.enabled` | `true` | `designtime.enabled` |
| `runtime.enabled` | `true` | - |
| `processMonitor.enabled` | `true` | `runtime.enabled` |
| `sysmon.enabled` | `true` | `runtime.enabled` |
| `systemMonitor.enabled` | `true` | `sysmon.enabled` |
| `activityServer.<name>.enabled` | per entry | `runtime.enabled` |

`helm install`, `helm upgrade` and `helm template` fail with a descriptive message for invalid combinations (see `templates/validation.yaml`):

- a web app is enabled without its backend (see table), or no module is enabled at all
- an environment name is used twice (`runtime.name` and `designtime.additionalEnvironments`), or an additional environment lacks `name` / `internalUri`
- `designtime.additionalEnvironments` is set while `designtime.enabled` is `false`
- `databaseProvider` is unknown, or the connection string for the chosen provider is empty
- `gateway.enabled` and `ingress.enabled` are both `true`, or `gateway.enabled` without `gateway.parentRefs`
- no public host name (`publicHost`, `ingress.hosts` or `gateway.hostnames`), a path that does not start with `/`, or two components with the same path
- a `runtime.documentStorages` entry without `connectionString` and `existingSecret`

## Several environments (PROD + TEST)

The designtime (with the Process Editor) is installed once and publishes into the runtime of each environment. Every environment is its own release of this chart:

| Release | Contains | Example |
|---|---|---|
| main release | designtime, Process Editor, its own runtime, monitors, activity servers | `vinna`, environment `Prod` |
| further environment | runtime, Process Monitor, System Monitor backend, activity servers (`designtime.enabled=false`, `processEditor.enabled=false`) | `vinnatest`, environment `Test` |

### Add a second environment

1. **Database and Secret**: give the new environment its own schemas (or database) for runtime, sysmon and document storage, e.g. `rt_test`, `sysmon_test`, `rt_doc1_test`, and a Secret with their connection strings, see "Preparing database and secrets", step 4. The designtime schema is not needed; the schemas themselves are created by the migration.

2. **Values of the new release**: only the runtime side, its own environment name, own schemas and, on a shared host, own paths:

   ```yaml
   acceptEula: "y"
   authority: "https://vinna.example.com/auth"          # same Authorization Server as the main release
   setup:
     existingSecret: "auth-admin-client"                # same admin client
     existingSecretIdKey: "AS_Service__CreateAdminClientID"
     existingSecretSecretKey: "AS_Service__CreateAdminClientSecret"
   designtime:
     enabled: false
   processEditor:
     enabled: false
   runtime:
     name: "Test"                                       # environment name, shown in the Process Editor
     pathBase: "/rt-test"
     existingSecret: "vinna-test-db"
     existingSecretKey: "runtime"
     documentStorages:
       - storageName: "DefaultDocStorage"
         existingSecret: "vinna-test-db"
         existingSecretKey: "docstorage"
         provider: "postgresql"
         isDefault: true
   sysmon:
     pathBase: "/sysmon-test"
     existingSecret: "vinna-test-db"
     existingSecretKey: "sysmon"
   processMonitor:
     path: "/processmonitor-test"
   systemMonitor:
     path: "/systemmonitor-test"
   ```

   Ingress or gateway settings as in the main release.

3. **Install the new release**: `helm upgrade --install vinnatest <chart> -n <namespace> -f values-test.yaml`

4. **Register the environment in the main release** and upgrade it. The designtime restarts (checksum annotation) and registers the environment at startup:

   ```yaml
   designtime:
     additionalEnvironments:
       - name: "Test"                                   # = runtime.name of the new release
         internalUri: "http://vinnatest-rt.<namespace>.svc:8080"
   ```

   `internalUri` is the in-cluster address of the new runtime: `http://<release>-rt.<namespace>.svc:8080` (no `pathBase`). It must be reachable from the designtime pods, check NetworkPolicies when the releases run in different namespaces.

5. **License the new environment**: it is a separate system with its own system identifier (Process Editor, Environments). Without a license its type stays `<Undefined>`.

6. **Check**: the Process Editor lists both environments with version and system identifier; a process published to `Test` shows up in `/processmonitor-test` only and runs on the activity servers of the new release.

### Notes

- `additionalEnvironments[].name` must match `runtime.name` of the other release exactly; an environment name must not change after the first install.
- On a shared host every release needs its own paths (`runtime.pathBase`, `sysmon.pathBase`, `processMonitor.path`, `systemMonitor.path`). Gateway API and Ingress match path prefixes segment by segment, so `/rt` and `/rt-test` do not overlap.
- Both releases use the same Authorization Server; each release registers its own clients.
- Removing an environment: delete the release, remove the entry from `additionalEnvironments` and upgrade the main release. The environment entry in the Process Editor can then be deleted there.

Examples:

| File | Content |
|---|---|
| `examples/values-additional-environment.yaml` | Additional environment without designtime, existing Secrets only, Gateway API (tested setup) |
| `examples/values-prod.yaml` + `examples/values-test.yaml` | PROD with designtime + separate TEST runtime (credentials in the values) |
| `examples/values-test-full.yaml` + `examples/values-prod-shared-dt.yaml` | Designtime in the TEST release, PROD runtime only |

| Key | Type | Default | Description |
|---|---|---|---|
| `designtime.additionalEnvironments` | array | `[]` | Runtimes of other releases to register in the designtime. Entries: `name` (= `runtime.name` of that release), `internalUri`, optional `clientId` / `clientSecret` (only for a different Authorization Server). The local runtime is registered automatically. |

## Ingress controllers

The Ingress objects contain no controller specific annotations (no regex or rewrite rules), so the chart works with any Ingress controller (ALB, Traefik, Cilium, nginx, ...). Paths are plain prefixes (`ingress.pathType`, default `Prefix`) and are passed to the pods unchanged. One Ingress per component is created for all `ingress.hosts`. Add controller specific annotations via `ingress.annotations`.

## Gateway API

Set `gateway.enabled=true` (and `ingress.enabled=false`) to expose the chart through Gateway API `HTTPRoute` objects instead of an Ingress. The `Gateway` with its listener and TLS certificate is provided by the cluster. One `HTTPRoute` per component is created for all `gateway.hostnames`, the paths come from the components (see "Hosts and paths"). No path rewriting is needed, because the backend services use their `pathBase` and the web apps serve their own prefix, including the redirect from `/path` to `/path/`, via the nginx of the pod.

| Key | Type | Default | Description |
|---|---|---|---|
| `gateway.enabled` | boolean | `false` | Create HTTPRoutes. Mutually exclusive with `ingress.enabled`. |
| `gateway.hostnames` | array | `[]` | Host names of all routes. The first one is the default for `publicHost`. Required unless `publicHost` is set. |
| `gateway.parentRefs` | array | `[]` | Gateways / listeners to attach to (`name`, `namespace`, `sectionName`). Required if enabled. |
| `gateway.annotations` | object | `{}` | Annotations for all HTTPRoutes. |
| `gateway.setForwardedHost` | boolean | `true` | Set the `X-Forwarded-Host` header to `publicHost` on all routes (see below). |

Unlike ingress-nginx, many Gateway implementations (e.g. Cilium/Envoy) do not send `X-Forwarded-Host`. Designtime, runtime and sysmon only treat a request as coming through the proxy when the header is present; otherwise the configuration service (`<runtime.pathBase>/api/v2.1/configservice/Environment/endpoints`) hands out the internal service endpoints (`http://<release>-rt:8080`) instead of the public URLs, and clients outside the cluster cannot connect. The routes therefore set the header to `publicHost` with a `RequestHeaderModifier` filter. With several `gateway.hostnames` all requests report `publicHost`. Set `setForwardedHost: false` only if the Gateway already sends the header.

See `examples/values-gateway.yaml`.

## Database connection pools

Every pod opens up to `MaxPoolSize` connections **per connection string**; the runtime has two (runtime + document storage). The pool is a maximum: with `MinPoolSize=1` Npgsql opens connections on demand and closes idle ones again.

| Component | Pools per pod | Example `MaxPoolSize` | Max. connections per pod |
|---|---|---|---|
| Designtime | 1 | 50 | 50 |
| Runtime | 2 | 20 | 40 |
| Sysmon | 1 | 20 | 20 |

**Designtime needs more:** when activity servers start, every replica registers its activity packages with the designtime, each package upload holds a connection while it is written. With several activity server replicas and large configurations (e.g. `All` with LAERA) a pool of 20 is exhausted: `The connection pool has been exhausted, either raise 'Max Pool Size' (currently 20) or 'Timeout' (currently 15 seconds)` in the designtime log, from `ActivityStorage.RegisterActivity`. 50 is tested for 2 activity server replicas with `All` + LAERA.

**Check the database limit:** the sum over all pods and replicas of all applications on the same PostgreSQL server must stay below `max_connections` (PostgreSQL / CloudNativePG default 100, minus a few reserved connections). With the example values one release with one replica per component can reach 110. The designtime peak (activity server start) and the runtime peak (processing) rarely coincide, but with several releases, replicas or other applications (Authorization Server, VIA, LAERA) on the same server raise `max_connections` (CloudNativePG: `spec.postgresql.parameters.max_connections`, needs more memory) or lower the pools.

```powershell
kubectl exec -n <db namespace> <primary pod> -- psql -U postgres -c "show max_connections;" -c "select datname, count(*) from pg_stat_activity group by datname;"
```

To change a pool size, change the connection string in the Secret (or in the values) and restart the pods of that component.

## Scaling Notes
 
All components ship an HPA template, but autoscaling is disabled by default (`autoscaling.enabled: false` everywhere).
 
| Component | Workload type |
|---|---|
| Activity Launcher | StatefulSet |
| Design Time | Deployment |
| Process Editor | Deployment |
| Process Monitor | Deployment |
| Runtime | Deployment |
| Sysmon | Deployment |
| System Monitor | Deployment |
 
Note: Runtime and designtime send live updates (process state, publishing progress) via SignalR. With more than one replica, set `signalRBackplaneEnabled: true` and `signalRBackplaneEndpoint` (a Valkey/Redis instance, e.g. `valkey:6379,channelPrefix=G_RuntimeSignalR_` for the runtime and `channelPrefix=G_DesigntimeSignalR_` for the designtime). Without the backplane, clients only receive the updates of the replica they are connected to. Set `valkey.enabled: true` to let the chart deploy a single Valkey pod for this; designtime and runtime then use it automatically (see "Third-party components").
 
## Security Notes / Hardening
 
- **PodSecurity "restricted"**: the default `podSecurityContext` / `securityContext` meet the "restricted" profile (non-root, seccomp `RuntimeDefault`, no privilege escalation, all capabilities dropped). The Vinna images run as UID 1654 (services) and 101 (web apps), Valkey as 999. `readOnlyRootFilesystem` is not supported.
- **Service account token**: `serviceAccount.automount` is `false`, the pods get no Kubernetes API token (Vinna does not use the API).
- **Default credentials**: Several `values.yaml` defaults (e.g. database passwords, client secrets) are currently hardcoded placeholder values rather than left empty to trigger the chart's generate-if-empty logic. **These must be overridden before any production install** - do not deploy with default values.
- **SslMode=Disable**: Database connection strings default to `SslMode=Disable`, intended for local/dev use only. For production, set an appropriate SSL mode (e.g. `Require` or `VerifyFull`) via your own values override.

## Multi-Chart Installation
 
When installing the `vinna` chart together with the `auth` chart:
 
 - **Installation order / dependency**: Post-install jobs in `vinna` reach the Auth Server via its public ingress URL. This means DNS, ingress, and a valid TLS certificate for the Auth Server must all be live *before* `vinna`'s post-install setup runs - not just before end-user access.
 
- **Admin client credentials must match.** `setup.auth_admin_client_id` / `setup.auth_admin_client_secret` (or `setup.existingSecret`) of this chart must be an admin client of the Authorization Server (`auth.adminClient` / `auth.adminSecret` in the auth chart). Otherwise the post-install jobs fail with `401 invalid_client`. If both charts run in the same namespace, reference the Secret of the auth chart directly instead of copying the credentials:

  ```yaml
  setup:
    existingSecret: "auth-admin-client"      # = auth.existingAdminClientSecret; without it e.g. "auth-authorizationserver-envvars"
    existingSecretIdKey: "AS_Service__CreateAdminClientID"
    existingSecretSecretKey: "AS_Service__CreateAdminClientSecret"
  ```


## Known Limitations
 
- **Architecture support**: Images are currently built for `linux/amd64` only. Running on Apple Silicon (M1-M4) or other ARM hosts requires emulation via Docker Desktop/Rosetta and is not officially supported - expect degraded performance and potential emulation artifacts. Native `linux/arm64` support is planned longterm.