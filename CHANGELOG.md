- 2026-12-01 **1.0.7**
    - Test cleanup also verifies ownership of idle volumes and networks. Resources without matching ownership are retained and make the test run fail.
    - A failed startup stops the E2E runner before later assertions. The stop-time assertion now also requires Compose stop to succeed, so a quickly failing stop cannot pass.
    - Publication diagrams show the run-specific architecture tags and explain that these staging tags remain in the registry. Runtime tags keep their existing names.
    - Test runners use private image tags and ownership-checked stacks, preserve foreign resources and report cleanup failures. The unprivileged writer fixture verifies denied access before the grant and successful writes afterwards.
    - Interpreter absence is accepted only on Docker exit `127`; failed probes no longer pass the headless contract.

- 2026-12-01 **1.0.6**
    - A push never cancels a run that a person started by hand

- 2026-12-01 **1.0.5**
    - A push cancels the running pipeline of an earlier commit of the same branch

- 2026-12-01 **1.0.4**
    - The architecture explains the wait after setup in terms of the orchestrator's restart policy.

- 2026-12-01 **1.0.3**
    - Documentation explains shared volume ownership and the process that remains running after setup, including the distinction from an init container that must exit

- 2026-11-30 **1.0.2**
    - The architecture of the image is described in `ARCHITECTURE.md`, with diagrams of its context, its building blocks and its publication

- 2026-09-26 **1.0.1**
    - The image is now headless: one small static program changes the owners and then waits, so the image contains no shell and no busybox any more
    - `docker stop` ends the container at once; before, the waiting `sleep` ignored the stop signal and every stop took the full timeout
    - The image is published for amd64 and arm64 under one tag, built and published automatically on every change and every week

- 2026-03-27 **1.0.0**
    - The owner of `/app` and of every volume mounted at or below it becomes the unprivileged runtime user, so the other containers of a stack can write into these volumes
    - The owners before and after the change are shown in the container log, and the container keeps running afterwards so orchestrators do not restart it
