#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

grafana=http://127.0.0.1:3000/api
compose=(timeout 30s docker compose --profile monitoring)

wait_for() {
    local description=$1 deadline=$((SECONDS + 60))
    shift
    until "$@"; do
        if (( SECONDS >= deadline )); then
            echo "Timed out: $description" >&2
            return 1
        fi
        sleep 2
    done
    echo "Verified: $description"
}

get() {
    curl -fsS --max-time 4 "$@"
}

dashboard() {
    get "$grafana/dashboards/uid/release-api" |
        jq -e '.dashboard | .uid == "release-api" and .title == "Release API"
            and any(.panels[]; .datasource.uid == "prometheus"
                and any(.targets[]; .expr == "up{job=\"api\"}"))' >/dev/null
}

scrape() {
    get -G "$grafana/datasources/proxy/uid/prometheus/api/v1/query" \
        --data-urlencode 'query=up{job="api"}' |
        jq -e --arg expected "$1" '.status == "success" and
            any(.data.result[]; .metric.instance == "api:8080" and .value[1] == $expected)' >/dev/null
}

alert() {
    get 'http://127.0.0.1:9090/api/v1/rules?type=alert' |
        jq -e --arg expected "$1" '.status == "success" and
            any(.data.groups[].rules[]; .name == "ApiDown" and .health == "ok"
                and .state == $expected)' >/dev/null
}

wait_for "provisioned Grafana dashboard" dashboard
wait_for "API reachable through Nginx" get -o /dev/null http://127.0.0.1:8080/health
wait_for "Grafana reports up=1" scrape 1
wait_for "ApiDown inactive" alert inactive

trap '"${compose[@]}" start api' EXIT
"${compose[@]}" stop -t 5 api
wait_for "Grafana reports up=0" scrape 0
wait_for "ApiDown firing" alert firing
"${compose[@]}" start api
trap - EXIT

wait_for "API recovered through Nginx" get -o /dev/null http://127.0.0.1:8080/health
wait_for "Grafana reports up=1 again" scrape 1
wait_for "ApiDown resolved" alert inactive
