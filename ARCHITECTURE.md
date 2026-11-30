# mwaeckerlin/allow-write-access architecture

| Entry | Value |
| --- | --- |
| Subject | Image `mwaeckerlin/allow-write-access` and its build |
| Reader | Administrator, developer |
| Basis | Source, [FEATURES.md](FEATURES.md) and [TESTS.md](TESTS.md) of this repository |
| Date | 2026-10-30 |

## 1. Introduction and Goals

The image hands the volumes of a stack to the unprivileged user of the other containers, so they can write into them.

### 1.1 Requirements overview

At start the owner of `/app` and of everything below it becomes `somebody:somebody` (F1), the owners before and after are logged (F2), and the container waits until it is stopped and stops at once (F3). The image is [headless](#headless) (F4) and published for amd64 and arm64 (F5).

### 1.2 Quality goals

| Priority | Goal | Meaning here |
| --- | --- | --- |
| 1 | Correctness | Every file below `/app` belongs to the run user afterwards, symbolic links are not followed |
| 2 | Small surface | One static program in the image |
| 3 | Orchestrator fit | The container stays up and ends at once on `docker stop` |

### 1.3 Stakeholders

| Role | Expectation |
| --- | --- |
| Administrator | Mounts the volumes of a stack below `/app` beside the services that write into them |
| Service | Writes into the volume as `somebody` |
| Developer | Changes the image and runs `npm test` |

## 2. Architecture Constraints

The constraints come from the image family and from the file system.

### 2.1 Technical constraints

Only `root` may change the owner of a file that belongs to someone else, so this image runs as `root`, against the rule of the family; the decision is open in [TODO.md](TODO.md). The delivered image starts from the [runtime base](#runtime-base) and has no shell, so the work is done by the static program `allow`, compiled from `allow.cpp` in a [build stage](#build-stage) with the `g++` of the [package distribution](#package-distribution).

### 2.2 Organisational constraints

The rules of the image family apply to every image of this repository: `master` is the only branch, a version number is never written into a Dockerfile, a setting of the operator is an environment variable with a default, and every image is built and published by the reusable workflow `docker-image.yml` of `mwaeckerlin/scratch`.

## 3. Context and Scope

The image is one container that shares volumes with the services of its stack.

### 3.1 Business context

![Business context](architecture-context.svg)

<details>
<summary>PlantUML source</summary>

```plantuml
@startuml architecture-context
left to right direction
actor "Administrator" as admin
package "mwaeckerlin" {
  component "mwaeckerlin/allow-write-access" as allow
}
package "Stack" {
  database "Volume of the stack" as volume
  node "Service as somebody" as service
}
package "Container registry" {
  artifact "[[#container-registry mwaeckerlin/allow-write-access]]" as image
}
admin --> allow : volumes below /app
allow --> volume : chown somebody
service --> volume : writes
image --> allow : docker pull
@enduml
```

</details>

### 3.2 Technical context

| Interface | Protocol or form | Direction | Features |
| --- | --- | --- | --- |
| Mount points at or below `/app` | volumes of the stack | in and out | F1 |
| Standard output | owners before and after, `done` | out | F2 |
| Signals | `SIGTERM`, `SIGINT` end the wait | in | F3 |

## 4. Solution Strategy

- `allow` looks up `RUN_USER` and `RUN_GROUP` in the `/etc/passwd` and `/etc/group` of the image and changes the owner with `lchown`, walking below `/app` without following symbolic links.
- After the change it blocks the stop signals and waits for one with `sigwait`, so `docker stop` ends it at once.

## 5. Building Block View

The building blocks are the stage of the Dockerfile and what it leaves in the delivered image.

### 5.1 Whitebox of the image

![Building blocks](architecture-building-blocks.svg)

<details>
<summary>PlantUML source</summary>

```plantuml
@startuml architecture-building-blocks
package "mwaeckerlin" {
  package "Build stage" {
    component "g++ allow.cpp" as build
  }
  package "Delivered image" {
    component "/usr/bin/allow" as allow
    artifact "/app" as app
  }
}
build --> allow
allow --> app : lchown below /app
@enduml
```

</details>

| Block | Responsibility | Source |
| --- | --- | --- |
| `allow` | Changes the owners, logs them, waits for the stop signal | `allow.cpp` |

## 6. Runtime View

The run below is the one the e2e tests walk.

### 6.1 Start and stop

1. `allow` lists the owners below `/app`.
2. It changes the owner of `/app` and of every entry below it to `somebody:somebody`.
3. It lists the owners again, writes `done` and waits.
4. `docker stop` sends `SIGTERM`, and the program ends.

## 7. Deployment View

The image is built and published by the workflow of the family and runs as one container per stack.

### 7.1 Build and publication

A push to `master`, a manual start and the hourly check start `.github/workflows/docker.yml`, which calls the reusable workflow `docker-image.yml` of `mwaeckerlin/scratch`. The workflow builds every image of the compose file on one runner of the [source hosting and CI](#source-hosting) per architecture, amd64 and arm64, runs `npm test` there, pushes the tested image under an architecture tag to the [container registry](#container-registry) and then joins the architectures under the tags `latest`, `YYYYMMDD`, `<version>` and `<version>-YYYYMMDD`, the version read from `package.json`. The hourly check builds only when a parent image or a download changed, or when the published image is a week old.

![Build and publication](architecture-deployment.svg)

<details>
<summary>PlantUML source</summary>

```plantuml
@startuml architecture-deployment
left to right direction
package "mwaeckerlin" {
  artifact "Dockerfile\ndocker-compose.yml" as src
  component "docker-image.yml\nof mwaeckerlin/scratch" as wf
}
package "Source hosting and CI" {
  node "[[#source-hosting runner amd64]]" as amd64
  node "[[#source-hosting runner arm64]]" as arm64
}
package "Container registry" {
  artifact "[[#container-registry mwaeckerlin/allow-write-access]]\nlatest, <version>, YYYYMMDD" as img
}
src --> wf : push to master,\nhourly check
wf --> amd64 : build, npm test
amd64 --> img : latest-amd64
wf --> arm64 : build, npm test
arm64 --> img : latest-arm64
@enduml
```

</details>

### 7.2 Operation

| Element | Value |
| --- | --- |
| Port | none |
| Volumes | every volume of the stack the services write into, at or below `/app` |
| User | `root` |
| Network | none needed |
| Secret | none |

## 8. Cross-cutting Concepts

The concepts below apply to every building block.

### 8.1 Security

The container runs as `root` with nothing but one static program, so a code execution in it finds no shell and no tool. Symbolic links are not followed, so a link in a volume cannot hand a file outside it to the run user.

### 8.2 Tests

`npm test` runs the docs contract, the image contract and the e2e suite of `tests/run-e2e.sh`, in which an unprivileged container writes into a root owned volume only after this image ran on it. [TESTS.md](TESTS.md) lists every test with its feature.

## 9. Architecture Decisions

The decisions below shape the program.

### 9.1 Waiting instead of ending

An orchestrator restarts a container that ends, so the container waits; `sigwait` lets it end at once on `docker stop`.

## 10. Quality Requirements

The scenarios below are measured by the tests named.

### 10.1 Quality scenarios

| Scenario | Expected result | Test |
| --- | --- | --- |
| A fresh volume and a service as `somebody` | the service writes after this image ran | `tests/run-e2e.sh` › writes_after_grant |
| A volume this container did not mount | unchanged | `tests/run-e2e.sh` › other_volumes_untouched |
| `docker stop` | the container ends in less than 10 seconds | `tests/run-e2e.sh` › stops_at_once |

## 11. Risks and Technical Debt

The items below are open in [TODO.md](TODO.md).

### 11.1 Root in the container

The image runs as `root`, which the family rules exclude; the alternative, an added capability, is excluded by the same rules.

### 11.2 Licence

The repository carries no `LICENSE`.

## 12. Glossary

The terms of this document and the providers of its external dependencies.

### 12.1 Terms

| Term | Meaning |
| --- | --- |
| <a id="headless"></a>Headless | The delivered image carries no shell, no interpreter and no package manager, only the program it runs and its libraries |
| <a id="build-stage"></a>Build stage | A `FROM` stage of the Dockerfile that compiles or collects files and is not part of the delivered image |
| <a id="runtime-base"></a>Runtime base | `mwaeckerlin/scratch`, the empty image with the users of the family that every delivered image of the family starts from |

### 12.2 Logical designations

The external dependencies stand under their function in this document; the table names who provides them.

| Logical designation | Description | Company in the UK | Company in Switzerland |
| --- | --- | --- | --- |
| <a id="source-hosting"></a>Source hosting and CI | Holds the git repository and runs the workflow on its runners for amd64 and arm64 | GitHub, Inc. | GitHub, Inc. |
| <a id="container-registry"></a>Container registry | Serves the published images and the parent images a build pulls | Docker, Inc. | Docker, Inc. |
| <a id="package-distribution"></a>Package distribution | Delivers the packages that `$PKG_INSTALL` installs in the build stages on `mwaeckerlin/very-base` | Alpine Linux project, no company | Alpine Linux project, no company |
