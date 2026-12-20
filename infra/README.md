# Optional local deployments

Choose either example. Neither requires Compose, a cloud account, or a registry
push. Run commands from the repository root with curl, a local Docker Engine,
and the API image built locally. Initial setup may download tools or images.

```sh
docker build -t devops-lab:v1 ./app
docker image inspect devops-lab:v1
```

## Minikube: practice a manual rollback

Install Minikube and kubectl. Use the local Docker driver and the default
Minikube profile. The cluster needs room for two API pods during an update.

```sh
minikube start --driver=docker
minikube image load devops-lab:v1
kubectl --context=minikube apply -f infra/minikube/api.yaml
kubectl --context=minikube rollout status deployment/devops-lab --timeout=90s
kubectl --context=minikube port-forward service/devops-lab 8082:8080
```

Leave the forward running. In another terminal, verify v1 and simulate a bad
release by changing the pod environment without rebuilding the image:

```sh
curl -fsS http://127.0.0.1:8082/health
curl -fsS http://127.0.0.1:8082/version
kubectl --context=minikube set env deployment/devops-lab VERSION=v2 FAIL_HEALTH=1
kubectl --context=minikube rollout status deployment/devops-lab --timeout=15s
```

The timeout is expected. The new pod fails readiness, so the Service keeps
the healthy v1 endpoint. Liveness eventually restarts the failing container;
it does not undo the release. Inspect the pods and restore the last revision:

```sh
kubectl --context=minikube get pods -l app=devops-lab
kubectl --context=minikube rollout undo deployment/devops-lab
kubectl --context=minikube rollout status deployment/devops-lab --timeout=90s
curl -fsS http://127.0.0.1:8082/health
curl -fsS http://127.0.0.1:8082/version
```

Expect healthy v1 again. Stop the forward with Ctrl+C, then run
`kubectl --context=minikube delete -f infra/minikube/api.yaml`. If you started
the cluster just for this exercise, run `minikube stop`.

## Terraform: run the API directly on Docker

Install Terraform 1.x. Make sure the Docker provider can reach the same local
daemon that holds the image and that loopback port 8081 is free. Review the
plan before confirming the apply.

```sh
terraform -chdir=infra/terraform init
terraform -chdir=infra/terraform apply
curl -fsS http://127.0.0.1:8081/health
curl -fsS http://127.0.0.1:8081/version
```

Expect a healthy response and version v1. To remove the container, run
`terraform -chdir=infra/terraform destroy` and confirm. Terraform reads the
local image without managing it, so cleanup preserves the original build.
