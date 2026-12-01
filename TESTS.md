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

## Runner contracts

These contracts check the test tools with synthetic Docker results; they do not replace the real image and E2E checks. Run them with `npm run test:ownership`.

- `tests/stack-ownership.sh` checks the actual runner and cleanup helpers with a fake Docker command. Failed container, volume or network listings, foreign owners, missing owner labels and mixed ownership leave the stack untouched. The volume/network cases include stacks with no containers and a successful cleanup control for owned resources. A held lock prevents a second invocation from changing the stack.
- `tests/stack-ownership.sh` checks that failed initial cleanup stops startup, successful cleanup preserves a successful result, failed final cleanup makes a successful run fail, and an existing failure keeps its exit status. Cleanup removes the private image tags only after their builds succeeded; a failed removal fails the run.
- `tests/with-image.sh` builds the private image used by the image contract and removes its tag after success or failure. The ownership suite checks build failure, contract exit status, failed cleanup and the lock held through the operation. The E2E runner builds and tests its own image tags.
- The writer fixture runs without root and starts with no permission to write the fresh root-owned volume. The E2E suite checks the denial before granting access, successful writes afterwards, nested paths and an untouched separate volume.
- **F4** `tests/stack-ownership.sh` exercises Docker statuses `127`, `126`, `125` and `0` through the interpreter probes of `tests/image-contract.sh`. Only `127` proves absence; a runnable program or a failed probe fails the headless check.

- `tests/stack-ownership.sh`: `run_stops_before_any_test_when_the_stack_up_fails` prevents later assertions after a failed startup. `stops_at_once_passes_when_the_stop_succeeds_quickly` and `stops_at_once_fails_when_the_stop_fails` distinguish an actual quick stop from a failed Compose stop through the real runner.

Run the full regression with `npm test`; individual groups have their own package.json scripts.
