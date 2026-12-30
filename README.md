# ci-action

Reusable CI/CD workflows and scripts for Go projects.

## Caller permissions and tokens

Each workflow needs only the permissions in this table. If the caller grants less, GitHub does not start the workflow.

| Workflow              | `permissions` of the caller | Secret              | Token access                                                                                   |
| --------------------- | --------------------------- | ------------------- | ---------------------------------------------------------------------------------------------- |
| `ci.yml`              | `contents: read`            | `reporeading_token` | Read the repository and its private Go modules                                                 |
| `ci_pr.yml`           | `contents: read`            | `reporeading_token` | The same as `ci.yml`, and read pull requests                                                   |
| `check_workflows.yml` | `contents: read`            | None                | Read the repository with the `GITHUB_TOKEN` of the run                                         |
| `cp.yml`, `rc.yml`    | `contents: read`            | `git_token`         | Read team members of the organization, write issues, and write the `rc` and `release` branches |
| `create_issue.yml`    | None (`permissions: {}`)    | `personaltoken`     | Write issues in the target repository                                                          |

If the `rc` branch is protected, the owner of `git_token` must also be allowed to delete and create it.

The jobs of `cp.yml` and `rc.yml` that write a branch use the `release-automation` environment of the calling repository. If the environment does not exist, GitHub creates it without protection rules.

## Pin a caller to a verified revision

With `@main`, a caller receives each change of ci-action at merge. A caller that pins a commit receives changes only when its own reference changes. The bundled scripts and actions always come from the same commit as the workflow.

1. Select a ci-action commit that passed the validation.
2. In the caller workflow, replace `@main` with the full commit SHA.
3. Run the caller workflow.

```yaml
uses: untillpro/ci-action/.github/workflows/ci.yml@<full commit SHA>
```

## Reusable Workflows

### ci.yml - Main CI Workflow

Reusable workflow for Go projects that performs validation and testing.

```yaml
name: CI
on: [push, pull_request_target]
jobs:
  build:
    uses: untillpro/ci-action/.github/workflows/ci.yml@main
    with:
      short_test: "false" # Optional: run short tests only
      go_race: "false" # Optional: enable race detector
      install_tinygo: "false" # Optional: install TinyGo (needed for voedger)
    secrets:
      reporeading_token: ${{ secrets.REPOREADING_TOKEN }}
```

**What it does:**

**Job 1: `validate-code`**

1. Checks out code (the PR head commit for pull request events)
2. Detects project language (Go or Node.js) from that checkout
3. Checks hidden folders (no `.folder` allowed)
4. Checks bash script headers (`#!/usr/bin/env bash` + `set -Eeuo pipefail`)
5. Checks copyright notices

**Job 2: `run-tests-go`** (runs only if language is Go)

1. Checks out code and sets up Go (auto-detects version from `go.work`/`go.mod`)
2. Optionally installs TinyGo (if `install_tinygo: 'true'`)
3. Validates `go.mod` (no local `replace` directives)
4. Downloads Go dependencies, with access to private modules (`github.com/untillpro/*`)
5. Runs Go tests
6. Runs linters (`golangci-lint`)
7. Runs vulnerability check (`govulncheck`) unless `short_test: 'true'`

After checkout, only step 4 receives `reporeading_token`. Tests, linters and `govulncheck` run without it.

To skip a directory and its descendant Go modules during linting, place an empty `.nolint` file in that directory.

### ci_pr.yml - Pull Request Workflow

Extends `ci.yml` with pull request-specific checks. Automatically cancels duplicate workflow runs for the same PR using GitHub's native concurrency control.

```yaml
name: CI-PR
on: pull_request_target
jobs:
  build:
    uses: untillpro/ci-action/.github/workflows/ci_pr.yml@main
    with:
      short_test: "false" # Optional: same as ci.yml
      go_race: "false" # Optional: same as ci.yml
      install_tinygo: "false" # Optional: same as ci.yml
    secrets:
      reporeading_token: ${{ secrets.REPOREADING_TOKEN }}
```

**What it does:**

**Concurrency Control:**

- Automatically cancels previous workflow runs for the same PR when a new commit is pushed

**Job 1: `pull-request-check`**

- Checks PR file size limits

**Job 2: `CI`**

- Calls `ci.yml` with all the same inputs and secrets

### check_workflows.yml - GitHub Actions Checks

Checks the GitHub Actions files of the calling repository. A finding in either check fails the run.

- `actionlint` finds errors in workflows. It reads the optional `.github/actionlint.yaml` of the calling repository
- `zizmor` finds security problems in workflows and actions. It reads the optional `.github/zizmor.yml` of the calling repository. By default, zizmor rejects references such as `@main`, so [allow them](.github/zizmor.yml) there

```yaml
name: Check workflows
on:
  pull_request:
  push:
    branches: [main]
permissions: {}
concurrency:
  group: ${{ github.workflow }}-${{ github.event.pull_request.number || github.sha }}
  cancel-in-progress: true
jobs:
  workflows:
    name: Workflows
    permissions:
      contents: read
    uses: untillpro/ci-action/.github/workflows/check_workflows.yml@main
```

Do not add path filters to the caller. If a filter skips a required check, the pull request cannot be merged.

To make the checks required, use their full names in the branch rules: `<caller job name> / actionlint` and `<caller job name> / zizmor`. In this example, the names are `Workflows / actionlint` and `Workflows / zizmor`.

### cp.yml - Cherry Pick Workflow

Cherry pick commits to rc/release branches via issue creation.

- The author of the issue must be an active member of `team`
- The issue body is a list of commit SHAs (7 to 40 hex characters) separated by spaces, commas, dots, or new lines
- An issue title that starts with `cprc` picks commits from `main` to `rc`. A title that starts with `cprelease` picks commits from `rc` to `release`
- Each commit must be in the source branch. A commit that was picked to `rc` has a new SHA there, so use the SHA from `rc` for `release`
- If a commit is not valid, the target branch does not change

### rc.yml - Release Candidate Workflow

Delete the `rc` branch and create it again from `main`.

- The author of the issue must be an active member of `team`
- Commits that are only in `rc` are lost
- If a run fails after the deletion, `rc` is missing until the next successful run

### create_issue.yml - Create Issue Workflow

Create issues programmatically.

## Composite Actions

### checkout-and-setup-go

The action checks out the repository and sets up Go with the detected version. It removes its Git credentials when checkout finishes.

```yaml
- uses: untillpro/ci-action/checkout-and-setup-go@main
  with:
    fetch_depth: 0
    # ref: ${{ github.event.pull_request.head.sha }}
```

**Inputs:**

- `fetch_depth` - Fetch depth for checkout (default: 1)
- `ref` - Git ref to checkout
- `token` - Token for checkout
- `submodules` - Submodules option
- `path` - Path to checkout into (default: ".")
- `go-version` - Go version (auto-detected from go.work/go.mod if not specified)

**Outputs:**

- `go-version` - The Go version being used

### wait-for-scylla

Poll a Scylla/Cassandra service container until CQL is ready, failing with container state and logs on timeout. Runs inside the calling job, so it operates on that job's service container:

```yaml
jobs:
  build:
    runs-on: ubuntu-22.04
    services:
      scylladb:
        image: scylladb/scylla:5.1.13
        ports:
          - 9042:9042
    steps:
      - uses: untillpro/ci-action/checkout-and-setup-go@main
      - uses: untillpro/ci-action/wait-for-scylla@main
        with:
          container-id: ${{ job.services.scylladb.id }}
          attempts: "60" # Optional: readiness attempts, one per second (default: 60)
          # port: "9042" # Optional: CQL port to probe (default: 9042)
```

**Inputs:**

- `container-id` - ID of the Scylla service container (e.g. `${{ job.services.scylladb.id }}`) (required)
- `port` - CQL port to probe (default: "9042")
- `attempts` - Maximum number of readiness attempts, one per second (default: "60")

## Scripts

The scripts are in the `scripts/` directory. The workflows of this repository run the scripts from their own commit and do not download them.

### Core CI Scripts

| Script                 | Purpose                                      |
| ---------------------- | -------------------------------------------- |
| `detect_language.sh`   | Detect Go/Node.js in the current checkout    |
| `detect-go-version.sh` | Detect Go version from `go.work`/`go.mod`    |
| `ci_go.sh`             | Tidy modules and run Go tests                |

Run `detect_language.sh` from the checked-out project root.

### Validation Scripts

| Script                     | Purpose                                             |
| -------------------------- | --------------------------------------------------- |
| `reject_hidden_folders.sh` | Validate repository structure (no hidden folders)   |
| `check_sh_header.sh`       | Validate bash script headers                        |
| `check_copyright.sh`       | Validate copyright notices                          |
| `check_gomod.sh`           | Validate `go.mod` has no local `replace` directives |

### Go Tooling Scripts

| Script              | Purpose                                  |
| ------------------- | ---------------------------------------- |
| `run-linters.sh`    | Run `golangci-lint`                      |
| `install-tinygo.sh` | Install TinyGo for a specific Go version |

### PR Scripts

| Script       | Purpose                   |
| ------------ | ------------------------- |
| `checkPR.sh` | Check PR file size limits |

### Release & Issue Management Scripts

| Script                | Purpose                                    |
| --------------------- | ------------------------------------------ |
| `cp.sh`               | Cherry-pick commits to rc/release branches |
| `rc.sh`               | Create release candidate branch            |
| `createissue.sh`      | Create GitHub issues                       |
| `close-issue.sh`      | Close GitHub issues                        |
| `add-issue-commit.sh` | Add comment to issue                       |
| `unlinkmilestone.sh`  | Unlink milestone from issue                |

### Utility Scripts

| Script                  | Purpose              |
| ----------------------- | -------------------- |
| `updateConfig.sh`       | Update configuration |
| `deleteDockerImages.sh` | Delete Docker images |

## Setup

### Required Secrets

**`REPOREADING_TOKEN`** (required)

- Create a personal access token: [GitHub Settings > Tokens](https://github.com/settings/tokens)
- Needs `repo` scope to access private repositories
- Add as repository or organization secret
- Used for:
  - Checking out code
  - Accessing private Go modules (`github.com/untillpro/*`)

### Example Workflow Setup

**For regular CI (push and PR):**

```yaml
# .github/workflows/ci.yml
name: CI
on:
  push:
    branches: [main]
  pull_request_target:

jobs:
  build:
    uses: untillpro/ci-action/.github/workflows/ci.yml@main
    secrets:
      reporeading_token: ${{ secrets.REPOREADING_TOKEN }}
```

**For pull requests:**

```yaml
# .github/workflows/ci-pr.yml
name: CI-PR
on:
  pull_request_target:

jobs:
  build:
    uses: untillpro/ci-action/.github/workflows/ci_pr.yml@main
    secrets:
      reporeading_token: ${{ secrets.REPOREADING_TOKEN }}
```

**For voedger (with TinyGo):**

```yaml
name: CI
on: [push, pull_request_target]

jobs:
  build:
    uses: untillpro/ci-action/.github/workflows/ci.yml@main
    with:
      install_tinygo: "true"
    secrets:
      reporeading_token: ${{ secrets.REPOREADING_TOKEN }}
```

## License

The scripts and documentation in this project are released under the [MIT License](LICENSE)
