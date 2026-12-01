# Docker volume ownership

**Prepare persistent volumes for an unprivileged application.**

`mwaeckerlin/allow-write-access` changes ownership below `/app` to the runtime user of the mwaeckerlin image family. It contains one static executable and no shell. Run it beside an application in Docker Compose, Docker Swarm or Kubernetes when a shared volume needs its owner corrected.

## Purpose

When you attach volumes to a Docker service, the files and directories are typically owned by `root` (user ID 0). This creates permission issues when your containerized application tries to write to these mounted volumes, as most containers run as a non-root user for security reasons.

This image solves this problem by:

1. Changing the owner of `/app` and everything below it to the container's non-root user (`somebody:somebody`, `RUN_USER` and `RUN_GROUP` of [mwaeckerlin/scratch](https://github.com/mwaeckerlin/scratch))
2. Keeping the container running until it is stopped, so an orchestrator does not restart it
3. Performing the operation with one static program and no shell

## Operators

### Shared volume

Use this as a sidecar container in your docker-compose setup to grant write access to shared volumes:

```yaml
services:
  allow-write-access:
    image: mwaeckerlin/allow-write-access:latest
    volumes:
      - app-data:/app

  your-app:
    image: your-app-image
    volumes:
      - app-data:/app
    depends_on:
      - allow-write-access

volumes:
  app-data:
```

The `allow-write-access` service will change the ownership of the `/app` directory in the shared volume, allowing `your-app` to write to it. The container log shows the owners before and after the change and ends with `done`.

### Multiple volumes

You can attach multiple volumes at or below `/app`:

```yaml
services:
  allow-write-access:
    image: mwaeckerlin/allow-write-access:latest
    volumes:
      - vol1:/app/vol1
      - vol2:/app/vol2

  your-app:
    image: your-app-image
    volumes:
      - vol1:/app/vol1
      - vol2:/app/vol2
    depends_on:
      - allow-write-access

volumes:
  vol1:
  vol2:
```

This image is designed to be used in docker-compose, Docker Swarm, or Kubernetes where the container should not terminate. `docker stop` ends it at once.

### Runtime requirements

- The executable runs as `root` because changing ownership of another user's files requires that privilege.
- The image contains no shell or busybox.
- Ownership comes from `RUN_USER` and `RUN_GROUP`; no additional configuration is required.
- The image is published for `linux/amd64` and `linux/arm64`.

The process stays running after it changes ownership. An orchestrator that requires an init container to exit must account for this behaviour.

## Development

```bash
npm run build
npm test
```

`npm test` checks the feature register ([FEATURES.md](FEATURES.md), [TESTS.md](TESTS.md)), the headless image contract, and an end-to-end run in which an unprivileged container can write into a root owned volume only after this image ran on it. The image is built and published by the reusable workflow of [mwaeckerlin/scratch](https://github.com/mwaeckerlin/scratch#publishing-on-docker-hub).

## Internals

The image uses a multi-stage build:

1. **Build Stage**: compiles `allow.cpp` statically on [mwaeckerlin/very-base](https://github.com/mwaeckerlin/very-base)
2. **Final Stage**: [mwaeckerlin/scratch](https://github.com/mwaeckerlin/scratch) with only that program as entrypoint; it runs as `root`, because only root may change the owner of files that belong to someone else

The program looks up `RUN_USER` and `RUN_GROUP` in the image's `/etc/passwd` and `/etc/group`, changes the owner of every file and directory below `/app` without following symbolic links, lists the result, and waits for the stop signal.

The build stages, ownership change and publication are described in [ARCHITECTURE.md](ARCHITECTURE.md).
