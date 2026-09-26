# Features

Numbered register of every feature; a number is never reused. Every feature is covered by tests listed in [TESTS.md](TESTS.md); the guard `tests/docs-contract.sh` fails when a feature has no test.

- **F1 — Write access for the runtime user.** At start the owner of `/app` and of everything below it becomes `somebody:somebody` (`RUN_USER` and `RUN_GROUP` of `mwaeckerlin/scratch`), so every volume mounted at or below `/app` becomes writable for the unprivileged user of the other containers; volumes that are not mounted into this container stay as they are.
- **F2 — Visible result.** The owners before and after the change are written to the container log, followed by `done`.
- **F3 — Stays up, stops at once.** After the change the container waits, so an orchestrator that restarts terminated containers leaves it alone; `docker stop` ends it immediately.
- **F4 — Headless.** The image contains one static program and nothing else: no shell, no busybox.
- **F5 — Published for amd64 and arm64.** Every push builds the image natively for both architectures and publishes it under one tag on Docker Hub, with the reusable workflow of `mwaeckerlin/scratch`.
