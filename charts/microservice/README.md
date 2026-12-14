# microservice

Deploys one Nubis Weather service per Helm release.

## Naming

Resources are named after the release, or after `fullnameOverride` when set.
Release `station` creates Deployment and Service `station`, so another service
reaches it at `http://station:9898`, for example with
`backends: [http://station:9898/echo]`.

## Image contract

The service image runs a single binary, `/usr/local/bin/app`, set as its
`ENTRYPOINT`; the chart relies on nothing else in it:

- The Deployment sets no `command`: it passes the service flags as `args`, so the
  image entrypoint runs.
- The liveness, readiness and startup probes are `httpGet` probes on
  `/healthz` and `/readyz` of the HTTP port, under `prefix` when set.
- The Helm test pods and the hook jobs run `tests.image`, not the service image.
  That image must provide `sh`, `curl` and `podcli`; the tests use them to call
  the release's Service.

## Values

| Value | Purpose |
| --- | --- |
| `image.repository` | Required service image repository, without a tag or digest. |
| `image.tag` | Required image tag. Quote numeric tags to preserve their spelling. |
| `image.digest` | Optional `sha256:` followed by 64 lowercase hexadecimal digits. |
| `tests.image` | Image of the Helm test pods and hook jobs (default: the podinfo image pinned by digest in `values.yaml`). |
| `fullnameOverride` | Name of the resources instead of the release name. |
| `nameOverride` | Override the `app.kubernetes.io/name` label used in workload selectors. |
| `replicaCount` | Number of replicas when autoscaling is disabled (default `1`). |
| `service.httpPort`, `service.externalPort` | Container and Service HTTP ports (both default to `9898`). |
| `service.grpcPort`, `service.grpcService` | gRPC port (default `9999`) and gRPC service name. |
| `backends`, `grpcBackends` | Lists of HTTP and gRPC backend URLs. |
| `cache`, `cacheOptions` | External Redis or Valkey URL and connection settings. |
| `faults.error`, `faults.delay`, `faults.unhealthy`, `faults.unready` | Inject request errors, latency or probe failures; all default to `false`. |
| `ui.message`, `ui.color` | Customize the service's UI. |
| `extraEnvs` | Extra environment variables; one with the name of a variable the chart sets replaces it. |

With an empty or omitted digest, the chart renders `<repository>:<tag>`.
With a digest, it renders `<repository>:<tag>@<digest>`. Repository and tag have
no defaults, even when a digest is supplied.

The Deployment rolls out with `maxUnavailable: 0` and `maxSurge: 1`, so a
single-replica service stays available during a rollout.
