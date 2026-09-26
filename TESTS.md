# Tests

Register of all tests, sorted by the [FEATURES.md](FEATURES.md) number each test covers. `npm test` runs everything; the guard `tests/docs-contract.sh` fails when a feature has no test entry here.

## E2E (`tests/run-e2e.sh` against `tests/docker-compose.yml`)

- **F1** volume_starts_root_owned, writes_after_grant, writes_below_nested_directories, other_volumes_untouched — a fresh volume is not writable for `somebody`, it is after the container ran, down to a nested file, and a volume the container did not mount stays as it was.
- **F2** reports_done — the log ends with `done`.
- **F3** keeps_running, stops_at_once — the container keeps running and stops in less than 10 seconds (regression: `sleep infinity` as first process ignored `SIGTERM`, so every stop waited for the timeout).

## Image contract

- **F4** `tests/image-contract.sh` › no sh, no bash, no busybox, no perl — the image is headless.

## Workflow contract

- **F5** `tests/workflow-contract.sh` of `mwaeckerlin/scratch` — the reusable workflow selects exactly the images a repository publishes; this repository calls it from `.github/workflows/docker.yml`.
