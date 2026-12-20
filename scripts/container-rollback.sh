#!/usr/bin/env bash
# Rehearse a restart-based rollback on a private, dynamically assigned port.
set -euo pipefail

stable=$(docker run -d -p 127.0.0.1::8080 devops-lab:v1)
candidate=
cleanup() {
  if [[ -n $candidate ]]; then docker rm -f "$candidate"; fi
  docker rm -f "$stable"
}
trap cleanup EXIT
address=$(docker port "$stable" 8080/tcp)
base="http://$address"

verify_version() {
  curl -fsS --retry 10 --retry-delay 1 --retry-all-errors --max-time 3 "$base/version" |
    jq -e --arg version "$1" '.version == $version'
}

verify_version v1
curl -fsS "$base/health" | jq -e '.status == "healthy"'
bad_image=$(docker build -q - <<'DOCKERFILE'
FROM devops-lab:v1
ENV VERSION=v2 FAIL_HEALTH=1
DOCKERFILE
)
docker stop "$stable"
candidate=$(docker run -d -p "$address:8080" "$bad_image")

# Distinguish the intended failure from a container that never booted.
status=unreachable
if verify_version v2; then
  status=$(curl -sS --max-time 3 -o /dev/null -w '%{http_code}' "$base/health") || status=unreachable
fi
if [[ $status == 200 ]]; then
  echo "Fault injection failed: the candidate is healthy." >&2
  exit 1
fi

echo "Candidate health: $status. Restoring the original container."
docker rm -f "$candidate"
candidate=
docker start "$stable"
address=$(docker port "$stable" 8080/tcp)
base="http://$address"
verify_version v1
curl -fsS "$base/health" | jq -e '.status == "healthy"'
echo "Verified v1 recovery."
[[ $status == 503 ]]
