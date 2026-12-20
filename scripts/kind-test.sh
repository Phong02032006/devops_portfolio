#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."
cluster="devops-lab-$$-$RANDOM"
workdir=$(mktemp -d)
export KUBECONFIG="$workdir/config"

cleanup() {
  kind delete cluster --name "$cluster"
  rm -rf "$workdir"
}
trap cleanup EXIT

k() {
  kubectl --context "kind-$cluster" --namespace default "$@"
}

kind create cluster --name "$cluster" --wait 120s
kind load docker-image devops-lab:v1 --name "$cluster"
k apply -f infra/minikube/api.yaml
k rollout status deployment/devops-lab --timeout=120s
baseline=$(k get pods -l app=devops-lab -o jsonpath='{.items[0].metadata.name}')

# Use the Python already in the image to exercise the in-cluster Service.
check_service() {
  k exec -i "$baseline" -- python - <<'PY'
import json
from urllib.request import urlopen

for path, expected in [("health", {"status": "healthy"}), ("version", {"version": "v1"})]:
    with urlopen(f"http://devops-lab:8080/{path}", timeout=5) as response:
        body = json.load(response)
        print(f"Service /{path}: HTTP {response.status} {body}")
        if response.status != 200 or body != expected:
            raise SystemExit("Expected healthy v1")
PY
}

# Allow DNS and Service routing to converge on a fresh cluster.
for attempt in {1..10}; do
  check_service && break
  (( attempt < 10 )) || exit 1
  sleep 2
done
k set env deployment/devops-lab VERSION=v2 FAIL_HEALTH=1
for _ in {1..60}; do
  candidate=$(k get pods -l app=devops-lab --field-selector="metadata.name!=$baseline" -o name)
  [[ -n $candidate ]] && break
  sleep 1
done
: "${candidate:?No v2 pod created}"
k wait --for=jsonpath='{.status.phase}'=Running "$candidate" --timeout=60s
if result=$(k rollout status deployment/devops-lab --timeout=8s 2>&1); then
  echo "Unexpected successful v2 rollout" >&2
  exit 1
fi
echo "$result"
[[ $result == *"timed out waiting"* || $result == *"context deadline exceeded"* ]]
k wait --for=condition=Ready=false "$candidate" --timeout=5s
k exec -i "$candidate" -- python - <<'PY'
import json
from http.client import HTTPConnection

client = HTTPConnection("127.0.0.1", 8080, timeout=5)
client.request("GET", "/version")
if json.load(client.getresponse()) != {"version": "v2"}:
    raise SystemExit("Expected v2 candidate")
client.request("GET", "/health")
response = client.getresponse()
print(f"Candidate /health: HTTP {response.status}")
if response.status != 503:
    raise SystemExit("Expected unhealthy v2")
PY

check_service
k rollout undo deployment/devops-lab
k rollout status deployment/devops-lab --timeout=120s
check_service
echo "Rollback verified: unhealthy v2 rejected, healthy v1 served."
