# Nubis Weather charts

The [`microservice` Helm chart](charts/microservice/) deploys the Nubis Weather
services. The chart is published at `oci://ghcr.io/nubis-weather/charts/microservice`.
Chart releases are independent of service images: each service supplies its own
image repository, tag and optional digest.

Resources are named after the Helm release: release `station` creates
Deployment and Service `station`. A service image runs its binary,
`/usr/local/bin/app`, as the entrypoint: the chart passes the service flags as
`args`, probes `/healthz` and `/readyz` with `httpGet`, and runs the Helm tests
and hook jobs with `tests.image`. See the [chart README](charts/microservice/README.md).

## Release

Bump `version` in `charts/microservice/Chart.yaml` in a pull request. After the
PR merges, an org admin tags the merge commit with `vX.Y.Z` and pushes the
tag. The release workflow checks that the commit is on `main` and the tag
matches the chart version,
publishes the chart to GHCR, and signs its manifest digest with cosign.

The Nubis Weather clusters run the chart in steps: dev builds it from `main`
within a minute of a merge, as version `<Chart.yaml version>+<commit>`;
staging runs the latest release within the chart's major version; production runs the version pinned for it in
[k8s-apps](https://github.com/nubis-weather/k8s-apps).

## Verify a release

Set `version` to the chart version you want to verify:

```sh
version=1.0.0
cosign verify \
  --certificate-oidc-issuer https://token.actions.githubusercontent.com \
  --certificate-identity-regexp '^https://github\.com/nubis-weather/k8s-charts/\.github/workflows/release\.yaml@refs/tags/v.*$' \
  "ghcr.io/nubis-weather/charts/microservice:${version}"
```

The chart is derived from [podinfo's Helm chart](https://github.com/stefanprodan/podinfo), licensed under Apache-2.0.
