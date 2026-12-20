# Incident drill: API unavailable, then restored

**Scope:** an intentional outage in an isolated Compose stack. No production
traffic was involved. [Main run](https://github.com/Phong02032006/devops_portfolio/actions/runs/50605935677)
· [Monitoring job](https://github.com/Phong02032006/devops_portfolio/actions/runs/50605935677/job/156151260774)
· [Test script](../scripts/monitoring-test.sh)

## What happened

The test stopped the API container after confirming a healthy response through
Nginx and a successful scrape through Grafana. Prometheus could no longer
collect metrics. Its [ApiDown rule](../monitoring/alerts.yml) requires a failed
scrape for ten seconds before firing. The **test script**, not Prometheus,
then restarted the API and checked that the alert cleared.

### Observations from the job log (20 December 2026, UTC)

- **09:12:03** — Grafana returned `up=1`; the alert was inactive.
- **09:12:12** — Grafana returned `up=0`.
- **09:12:22** — Prometheus reported the alert firing.
- **09:12:24** — Nginx forwarded a successful health check after restart.
- **09:12:28** — Grafana returned `up=1` and Prometheus reported the alert inactive.

These are polling observations, not exact outage boundaries or a production
recovery-time guarantee.

## See the failure

[Watch the dashboard recording (MP4, 3× speed)](assets/recovery.mp4).
These screenshots come from a separate local reproduction with Grafana 12.3.1,
Prometheus 3.5.0 and the Python API on loopback, using the repository dashboard
and rule. The API process was stopped and restarted, not the CI container.

![Successful scrape before the outage](assets/healthy.png)

![Failed scrape during the outage](assets/outage.png)

![Successful scrape after restarting the API](assets/recovered.png)

The counter includes scrape requests and starts over with each API process.
The green panel means the metrics endpoint responded, not that every request
succeeded. Keep the separate HTTP checks: the intentionally broken v2 release
can still serve metrics while its health endpoint returns 503.

## Reproduce or troubleshoot

Use a disposable stack. Run from the repository root in Bash (WSL on Windows)
with Docker Compose v2, curl, jq and GNU timeout:

```sh
docker compose --profile monitoring up -d --build
bash scripts/monitoring-test.sh
docker compose --profile monitoring down --volumes
```

If the drill fails, inspect the stack before cleanup:

- **No API response:** check `docker compose ps -a` and
  `docker compose logs api nginx`. Restart a stopped API with
  `docker compose start api`.
- **API works but the panel is down:** inspect the
  [Prometheus target](http://127.0.0.1:9090/targets) and its last scrape error.
  If the target is healthy, check the Grafana data source.
- **No alert:** inspect [rule health](http://127.0.0.1:9090/alerts).
  A short failure can clear before the pending period ends. The rule does not
  detect a missing target series or an outage of Prometheus itself.
