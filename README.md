# Release Lab · Deployment recovery with Docker and Kubernetes

[![Release Lab on main](https://github.com/Phong02032006/devops_portfolio/actions/workflows/release-lab.yml/badge.svg?branch=main)](https://github.com/Phong02032006/devops_portfolio/actions/workflows/release-lab.yml)
[![Python 3.10+](https://img.shields.io/badge/Python-3.10%2B-3776AB)](app/server.py)

**What happens when a new release starts but returns HTTP 503?** This lab
runs the same failure two ways. Docker restores the previous container after a
brief interruption. Kubernetes keeps v1 in service while v2 fails readiness.
A separate outage drill checks that monitoring detects and clears an alert.

[Architecture](docs/architecture.md) · [Incident report](docs/incident.md) ·
[Watch the demo](docs/assets/recovery.mp4) · [CV and interview notes](docs/portfolio.md)

![Grafana showing a healthy scrape after recovery](docs/assets/recovered.png)

## Verified release

[The first published build](https://github.com/Phong02032006/devops_portfolio/actions/runs/50605935677)
passed both recovery exercises before publishing to GHCR. To pull that exact
image with Docker, use its digest (registry access may require sign-in):

```sh
docker pull ghcr.io/phong02032006/devops_portfolio@sha256:42caa64c1de9900035e4cc8b4f9fb507a3af0a53559668cdcc9955af647c3b14
```

No registry access is needed for the local demo.

## Run the incident

On Windows, reproduce the API checks in PowerShell:

```powershell
py -m unittest discover -s app -v
py scripts/demo.py
```

From the repository root on Linux or macOS, with Python 3.10+:

```sh
python3 -m unittest discover -s app -v
python3 scripts/demo.py
```

With Make installed, run both with `make check`. The demo starts its own API
processes and shuts them down when done. It does not change a running Compose
stack or Kubernetes cluster.

1. **Baseline:** check that v1 is healthy and serving the expected version.
2. **Fault injection:** launch v2 with `FAIL_HEALTH=1`. The process is alive,
   but its health endpoint returns HTTP 503. A running process is not enough
   to declare a release successful.
3. **Recovery:** restore v1 and verify its health and version over HTTP.

A successful rehearsal means recovery was verified, **not** that v2 passed.
This is a restart-based rollback, not a zero-downtime deployment.

Sample output from a local run:

```text
v1: /health returned HTTP 200
v2: /health returned HTTP 503
Rejecting v2 and rolling back to v1.
v1: /health returned HTTP 200
Rollback verified: v1 is healthy again.
```

## GitHub Actions

[Release Lab](https://github.com/Phong02032006/devops_portfolio/actions/workflows/release-lab.yml) runs on pushes, pull requests
to main, and manual runs from the Actions tab. API tests and the rollback
rehearsal run alongside Compose, Terraform and Kubernetes validation.

The infrastructure job uses Terraform to create a Docker container on the
runner, check health and version on loopback, require a second plan with no
changes, and destroy the container. No cloud provider or remote state is used.

After validation, two disposable environments exercise the same API:

- **Docker:** start v1, replace it with a deliberately unhealthy v2 image,
  then restore the original container on failure. The check requires an HTTP
  503 from v2 and a healthy v1 after recovery. Compose separately tests the
  Nginx proxy, Grafana and a Prometheus alert during a real API outage.
- **Kubernetes:** create a single-node kind cluster, load the local image and
  apply the Minikube manifests. Check that the unready v2 pod returns 503
  while the Service still serves v1, undo the rollout and delete the cluster.

### Image releases

Only a push to public `main` that passes both environments can publish to
GitHub Container Registry. The release job smoke-tests the image before pushing
`ghcr.io/phong02032006/devops_portfolio:sha-<full-commit-sha>`. Find the exact
tag in the job summary. Pull requests and manual runs never publish. New
packages may be private even when the source repository is public.

The workflow uses standard Ubuntu runners, not larger runners or persistent
servers. It does not provision cloud resources or upload
artifacts. GitHub currently provides [standard public runners](https://docs.github.com/en/billing/concepts/product-billing/github-actions)
and [GHCR storage and bandwidth](https://docs.github.com/en/billing/concepts/product-billing/github-packages)
for free. Recheck billing before changing repository visibility or runner type.

## Runtime safeguards

CI checks that the image runs as a non-root user. The Compose, Terraform
and Kubernetes API containers use a read-only root filesystem, drop all
Linux capabilities and block privilege escalation. The Kubernetes pod also
uses the runtime default seccomp profile, has CPU and memory requests and
limits, and does not mount a service account token.

[Dependabot](.github/dependabot.yml) checks GitHub Actions, the API base
image, Compose images and Terraform providers weekly. Updates are proposed
as pull requests, not merged automatically. Actions are pinned to commits;
the Terraform provider lock file records the selected version and checksums.

## Explore the platform

- **Local CI:** create a Jenkins Pipeline from SCM using [Jenkinsfile](Jenkinsfile)
  on a trusted Unix agent with Python and Make. It runs the same checks as the
  laptop demo without a Docker socket or cloud credentials.
- **Container networking and metrics:** follow the [Compose guide](monitoring/README.md)
  to run the API behind Nginx and inspect Prometheus metrics in Grafana.
- **Infrastructure as code:** see the [infrastructure guide](infra/README.md)
  for independent Minikube and Terraform exercises. These are alternatives,
  not prerequisites for the Python demo.

## Cloud design exercise

In an AWS design, an ECS service would replace the local process supervisor.
A load balancer would check `/health` before routing traffic to a task.
An ECS rolling deployment with the deployment circuit breaker and rollback
enabled could revert to the last completed deployment if the new tasks failed
health checks. A first deployment has no completed revision to fall back to.

This mapping is conceptual. Nothing here provisions AWS resources.
