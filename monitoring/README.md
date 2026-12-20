# Local API monitoring

Run these commands from the repository root with Docker Compose v2. All published
ports bind to IPv4 loopback. The API is reachable through Nginx, not directly
from the host.

Start just the API and Nginx:

```sh
docker compose up -d --build
curl -fsS http://127.0.0.1:8080/metrics
```

To include Prometheus and Grafana, start with the monitoring profile instead
(or run this after the base stack is up):

```sh
docker compose --profile monitoring config --quiet
docker compose --profile monitoring up -d --build
docker compose --profile monitoring ps
```

1. Check the [Prometheus targets](http://127.0.0.1:9090/targets). Prometheus
   scrapes `api:8080/metrics` every five seconds, bypassing Nginx.
2. Open the [Release API dashboard](http://127.0.0.1:3000/d/release-api/release-api)
   as an anonymous viewer. No login or manual configuration is required.
3. Generate traffic and allow two scrape intervals for the graph to update:

   ```sh
   for i in 1 2 3 4 5; do curl -fsS http://127.0.0.1:8080/version; done
   ```

**API metrics scrape** shows whether Prometheus collected metrics successfully
(`up`), not whether a release passed its health check. **Requests since API
startup** shows the cumulative `release_requests_total` counter, including Prometheus scrapes. It resets
when the API restarts.

## Test alert firing and recovery

With the monitoring profile running, use a disposable local or CI stack only.
This test **stops the API** briefly. It requires Bash, curl, jq and GNU timeout.

```sh
bash scripts/monitoring-test.sh
```

The test checks the provisioned dashboard and queries Prometheus through
Grafana before, during and after the outage. The [ApiDown rule](http://127.0.0.1:9090/alerts)
evaluates every five seconds and fires after `up{job="api"} == 0` persists
for ten seconds. It clears once scraping succeeds again. The test also checks
`/health` through Nginx before and after the outage. Each check retries for
up to one minute. On failure during the outage the script attempts to restart
the API. No external notification service or cloud resources are required.

## Cleanup

Stop the entire stack and remove its disposable data volumes:

```sh
docker compose --profile monitoring down --volumes
```
