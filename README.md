# Release Lab | Local DevOps Portfolio

**Can a release pipeline detect a broken build and restore the last working version?**
This lab runs that experiment on a laptop. The core demo uses real HTTP requests
and local Python processes. It needs no cloud account, credentials, or paid runner.

## Run the incident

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
servers. It does not apply Terraform, provision cloud resources or upload
artifacts. GitHub currently provides [standard public runners](https://docs.github.com/en/billing/concepts/product-billing/github-actions)
and [GHCR storage and bandwidth](https://docs.github.com/en/billing/concepts/product-billing/github-packages)
for free. Recheck billing before changing repository visibility or runner type.

On Windows, reproduce the API checks in PowerShell:

```powershell
py -m unittest discover -s app -v
py scripts/demo.py
```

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
