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
