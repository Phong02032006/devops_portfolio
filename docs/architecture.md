# How a change reaches the registry

[Workflow source](../.github/workflows/release-lab.yml) · [Incident report](incident.md)

```mermaid
flowchart TD
  Event[Push, pull request to main or manual run] --> A[Unit tests and Python rollback]
  Event --> B[Compose and Kubernetes validation plus local Terraform deployment]
  A --> Gate{Both pass?}
  B --> Gate
  Gate -->|Yes| C[Docker recovery and monitoring]
  Gate -->|Yes| D[kind rollout and recovery]
  C --> Release{Both pass on a push to public main?}
  D --> Release
  Release -->|Yes| E[Rebuild and smoke-test the release image]
  E --> F[Push SHA tag to GHCR]
```

The two integration jobs run on separate disposable Ubuntu runners. They build
from the same commit, not from a shared image artifact. Only the publishing job
gets package write access. A SHA tag identifies the source revision; use the
registry digest for an immutable image reference.

## What the monitoring job sees

```mermaid
flowchart LR
  Client[HTTP client] -->|localhost:8080| N[Nginx]
  N -->|/health and /version| API[Python API]
  G[Grafana :3000] -->|PromQL| P[Prometheus :9090]
  P -->|/metrics every 5s| API
  P -->|up equals 0 for 10s| Alert[ApiDown]
```

Prometheus bypasses Nginx. A broken proxy can therefore produce client errors
while the dashboard is green. A broken release can also return HTTP 503 from
`/health` while still serving `/metrics`. The pipeline checks all three signals:
direct scrape success, application health through the proxy, and the version
returned by the service.

The Docker rollback test uses a separate loopback port. The kind test runs the
same API in its own cluster; Kubernetes does not depend on the Compose network.
There is no permanent public service, AWS deployment or external alert receiver.
