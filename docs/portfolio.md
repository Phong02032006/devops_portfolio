# Release Lab | CV and interview notes

**Project link:** [Source](https://github.com/Phong02032006/devops_portfolio)
· [Verified release](https://github.com/Phong02032006/devops_portfolio/actions/runs/50605935677)

## CV bullets

- Built a GitHub Actions pipeline that tests Terraform deployments and validates Kubernetes manifests, tests Docker and kind deployments, and publishes commit-tagged images to GitHub Container Registry.
- Tested recovery from an HTTP 503 release by restoring the original Docker container and verifying that a Kubernetes Service kept routing to healthy v1 during a stalled rollout.
- Provisioned Grafana and Prometheus, injected an API outage, and automated checks for alert firing, service recovery and alert resolution.

## Interview walkthrough

1. Run the [Python rehearsal](../README.md#run-the-incident). Explain why a
   process can be alive but not ready for traffic.
2. Compare [Docker](../scripts/container-rollback.sh) with
   [Kubernetes](../scripts/kind-test.sh). Docker stops the baseline first.
   Kubernetes allows a surge pod but no unavailable replicas. Readiness keeps
   the candidate out of the Service; the script explicitly requests rollback.
3. Show the [outage recording and log](incident.md). Explain why scrape status
   does not replace a client-facing health check.
4. Show the release job. A commit tag identifies the source; the registry digest
   identifies the actual published image. The lab is temporary, not a hosted
   production service. Terraform manages only a disposable Docker container in CI.
