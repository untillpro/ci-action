---
change_id: 2612290845-harden-shared-workflows
type: ci
issue_url: https://untill.atlassian.net/jira/browse/AIR-5589
---

# Change request: Hardening of shared CI, cherry-pick and release workflows

Refs:

- [AIR-5589: Harden shared CI, cherry-pick and release workflows in ci-action](./issue-AIR-5589.md)

## Why

Both airs-bp3 and voedger run the shared ci-action workflows with their own credentials, so a change or weakness here affects both repositories. Repository tests currently receive a token, several jobs run scripts downloaded from the main branch, and a failed release operation can leave the target branch missing.

## What

Shared workflows limit credential exposure and protect the branches that they update:

- Checkout leaves no credentials in Git configuration, and repository tests run without repository-write or release credentials
- Each job receives only the permissions and credentials that it needs, and callers can find the minimum permissions they must supply
- Invalid inputs, unauthorized requests and commits outside the expected source branch leave the target branch unchanged
- A failed or concurrent release operation preserves the previous branch or a newer authorized update; the exclusion is `rc.sh`, which deletes `rc` and creates it again
- Workflows run only reviewed, pinned actions, tools and scripts, so callers can pin one verified revision
- Workflow changes pass automated security checks

## How

Decisions:

- Reference bundled actions with the `$/` syntax, which GitHub resolves to the ci-action commit of the running workflow, and let one bundled action expose the script directory of that commit; the scripts stay outside the caller workspace, so the repository checks do not see them
- Keep the paths and environment contracts of scripts that callers download directly, because those callers move to a pinned revision separately
- Separate credentials by step inside the Go test job: one step downloads the dependencies of every tested and linted module with `reporeading_token`, and all later steps run without it; do not pass the module cache between jobs, because an artifact would expose private module sources
- Keep the current use of `REPOREADING_TOKEN`: callers pass it as `reporeading_token` to CI and as the required `git_token` to the release workflows; AIR-5592 proposes a separate release token
- Remove the `extra_env` input instead of restricting it, because no caller passes it; a caller that still passes it cannot start the workflow
- Validate all release inputs and commits before the first write; accept into `rc` only commits of `main`, and into `release` only commits of `rc`
- Keep the deletion and re-creation of `rc` in `rc.sh`, which needs no force-push; accept that a failure after the deletion leaves `rc` missing until the next successful run, and that an update by another writer during the run can be lost; keep the current commit message, because caller pipelines react to it
- Queue `cp.yml` and `rc.yml` runs that write to the same target branch in one concurrency group, and never cancel a run in progress; this does not protect `rc` from writers outside these workflows
- Reference external actions by exact version tags, such as `v7.0.1`, instead of commit SHAs; this replaces the SHA requirement of AIR-5589 for these references and accepts that a publisher can move a tag
- Install actionlint, golangci-lint and TinyGo by exact version from their GitHub releases, without a checksum check; accept that a replaced release file would not be detected
- Delete `git-release.sh` and `domergepr.sh` instead of hardening them: the first has no caller and stores a token in global Git configuration; the second accepts members of any team, and its only caller is `merge.yml` of voedger-smm, a repository without pushes since September 2025
- Run the workflow security checks on each ci-action pull request, together with the script tests in `tests/` if there are any; this change adds no script tests
- Release in two stages: validate a candidate commit in a private repository, then pin that commit in airs-bp3 and voedger; callers that still use `@main` receive the change at merge

Assumptions:

- No caller passes `extra_env`, and voedger-smm no longer needs `domergepr.sh`; a GitHub code search in the `untillpro` and `voedger` organizations found no other use
- The owner of `git_token` is allowed to delete and create the protected `rc` branch
- Private Go modules of all callers belong to the `untillpro` organization

Out of scope:

- Changes to caller workflows in airs-bp3, voedger and other repositories
- Separation of the read and release tokens, see [AIR-5592](https://untill.atlassian.net/browse/AIR-5592)
- Isolation of untrusted code from the runner process within a job; until AIR-5592 is done, the token in that process can have write access

References (internal):

- [Go validation, test and lint jobs](../../../../../.github/workflows/ci.yml)
- [cherry-pick job and credential flow](../../../../../.github/workflows/cp.yml)
- [release candidate job and credential flow](../../../../../.github/workflows/rc.yml)
- [dependency download and test execution](../../../../../scripts/ci_go.sh)
- [cherry-pick source branch handling](../../../../../scripts/cp.sh)
- [release branch replacement](../../../../../scripts/rc.sh)
- [module discovery for linting](../../../../../scripts/lint-all.sh)
- [known script and workflow callers](../../../../../docs/ci-action-usages.md)

References (external):

- [GitHub self-repository reference syntax](https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#jobsjob_idstepsuses)
- [GitHub concurrency behavior and queuing](https://docs.github.com/en/actions/concepts/workflows-and-actions/concurrency)

## Provisioning and configuration

### Tools for local checks

- [x] install: actionlint 1.7.12
  - `go install github.com/rhysd/actionlint/cmd/actionlint@v1.7.12`; do not use Scoop, which installs a fork from another publisher
- [x] install: zizmor 1.33.1
  - `uv tool install zizmor==1.33.1`

### Reusable workflows

- [x] update: [workflows/ci.yml](../../../../../.github/workflows/ci.yml) (manual edit - no CLI available)
  - add: `permissions: {}` at the top level, `contents: read` for each job, and `timeout-minutes`
  - add: `$/bundled-scripts` in each job, and replace every `curl | bash` step with the bundled script; reference the Go setup action as `$/checkout-and-setup-go`
  - add: step that downloads the dependencies of all tested and linted modules, as the only step in the Go job that receives `reporeading_token` after checkout
  - update: run tests, linters and `govulncheck` without a token in the environment
  - remove: the `extra_env` input and its step, also from `ci_pr.yml`
  - update: pass the Go version and other inputs to scripts through quoted environment variables
  - remove: references to the undeclared `ref` and `path` inputs
  - update: pin `actions/checkout` to v7.0.1 and `govulncheck` to v1.11.0
- [x] update: [workflows/ci_pr.yml](../../../../../.github/workflows/ci_pr.yml) (manual edit - no CLI available)
  - add: `permissions: {}` at the top level, `contents: read` for both jobs, and `timeout-minutes` for the size check; do not request `pull-requests: read`, because a caller that does not grant it cannot start the workflow
  - update: run the bundled size check script
- [x] update: [workflows/cp.yml](../../../../../.github/workflows/cp.yml) (manual edit - no CLI available)
  - update: authenticate Git with `git_token` through the environment, without a token in Git configuration
  - add: `timeout-minutes`, and a concurrency group per repository and target branch with `queue: max` and without cancellation
  - update: run the bundled scripts, and pin `actions/checkout` to v7.0.1
  - remove: installation of `jq`, which the runner image already includes
- [x] update: [workflows/rc.yml](../../../../../.github/workflows/rc.yml) (manual edit - no CLI available)
  - add: the same authentication, timeout, pinning and bundled script changes as in `cp.yml`
  - add: the concurrency group that `cp.yml` uses for the `rc` branch
  - add: the `release-automation` environment for the job that writes the branch, also in `cp.yml`
- [x] update: [workflows/create_issue.yml](../../../../../.github/workflows/create_issue.yml): add `permissions: {}`, `timeout-minutes` and the bundled script (manual edit - no CLI available)
- [x] update: [checkout-and-setup-go/action.yml](../../../../../checkout-and-setup-go/action.yml) (manual edit - no CLI available)
  - update: pin `actions/checkout` to v7.0.1 and `actions/setup-go` to v7.1.0
  - update: pass `path` to the version detection script through the environment
  - fix: pass the declared `fetch_depth` input to checkout
  - add: restore `GOTOOLCHAIN=auto`, because setup-go v7 blocks the toolchain downloads that callers such as air-devops need
- [x] create: [bundled-scripts/action.yml](../../../../../bundled-scripts/action.yml): export the path of the scripts at the running ci-action commit (manual edit - no CLI available)

### Repository automation

- [x] create: [workflows/check.yml](../../../../../.github/workflows/check.yml) (manual edit - no CLI available)
  - run on ci-action pull requests and pushes to `main` with `contents: read`
  - run actionlint 1.7.12
  - run zizmor 1.33.1 through `zizmorcore/zizmor-action` v0.9.2
  - pin `actions/checkout` to v7.0.1, and run the script tests `tests/*_test.sh`; pass when the folder is missing or has no tests
- [x] create: [.github/actionlint.yaml](../../../../../.github/actionlint.yaml): ignore only the errors for `concurrency.queue` and `$/` references, which GitHub supports but actionlint 1.7.12 rejects (manual edit - no CLI available)
- [x] create: [.github/zizmor.yml](../../../../../.github/zizmor.yml): accept exact version tags in `uses` (manual edit - no CLI available)
- [x] create: [.github/dependabot.yml](../../../../../.github/dependabot.yml): weekly `github-actions` updates for the workflows and all composite actions (manual edit - no CLI available)

### Manual steps for administrators

These steps are not to-do items, because they need administrator rights or a rollout decision. Track them in AIR-5589.

Before the merge to `main`:

1. In ci-action, set the default workflow permissions to read-only.
   - `gh api -X PUT repos/untillpro/ci-action/actions/permissions/workflow -f default_workflow_permissions=read -F can_approve_pull_request_reviews=false`
2. In each repository that calls `cp.yml` or `rc.yml`, create the `release-automation` environment.
3. If the GitHub plan supports required reviewers, decide whether each release run must wait for an approval.
4. In the same repositories, let only the account that owns `git_token` write to `rc` and `release`.
5. Let that account delete and create `rc`.
6. Validate the candidate commit in a private repository, with CI, private dependency downloads, cherry-pick and release candidate runs.
7. Review who and what had access to `REPOREADING_TOKEN`. If you cannot rule out an exposure, replace the token.

After the merge to `main`:

1. In the ci-action rules for `main`, require a pull request and the checks from `check.yml`.

Notes:

- The callers found are airs-bp3, voedger, airc-backoffice2 and web-portals
- Step 5 is necessary because `rc.sh` deletes `rc` and creates it again; without it, GitHub rejects the deletion of a protected `rc`
- An environment that does not exist is created by the first run, without protection

## Construction

### Release scripts

- [x] update: [scripts/rc.sh](../../../../../scripts/rc.sh)
  - fix: remove the message that reads `source_branch` before it is set, so that a run no longer stops at line 8
  - keep: deletion and re-creation of `rc`, and the commit message "Release candidate auto-create", because `ci.yml` of the callers compares it
- [x] update: [scripts/cp.sh](../../../../../scripts/cp.sh)
  - add: map the target to its source (`rc` from `main`, `release` from `rc`), and reject any other target
  - fix: the current check accepts a commit from any remote branch; resolve every value to a commit and check that it is an ancestor of the source branch, before the first cherry-pick
  - update: do the checks in the clone of `org/repo` that receives the commits
  - remove: download of `detect_language.sh` from `main`; use the bundled script only

### Tool installation and input checks

- [x] update: [scripts/run-linters.sh](../../../../../scripts/run-linters.sh)
  - update: download the golangci-lint 2.14.0 archive directly, instead of running `install.sh` from `HEAD`
  - update: run `lint-all.sh` from the same directory, instead of downloading it from `main`
- [x] update: [scripts/install-tinygo.sh](../../../../../scripts/install-tinygo.sh)
  - update: download to a temporary directory, not to the caller checkout
- [x] update: [scripts/detect-go-version.sh](../../../../../scripts/detect-go-version.sh): remove a trailing carriage return, and accept only a Go version such as `1.27`, `1.27.5` or `1.27rc1`

### Removal and documentation

- [x] delete: `scripts/git-release.sh`
- [x] delete: `scripts/domergepr.sh`
- [x] update: [docs/ci-action-usages.md](../../../../../docs/ci-action-usages.md) and [scripts/ci-action-data.csv](../../../../../docs/scripts/ci-action-data.csv): remove the entries of the two deleted scripts
- [x] update: [README.md](../../../../../README.md)
  - add: minimum caller permissions and token access for each reusable workflow, and the `release-automation` environment
  - add: how to pin a caller to a verified ci-action revision
  - update: the CI job downloads dependencies with the token and runs tests, linters and `govulncheck` without it
  - update: source branch rule of `cp.yml`, and deletion and re-creation of `rc` by `rc.yml`
  - fix: private access covers only `github.com/untillpro/*`, not `github.com/heeus/*`
  - fix: the workflows run the bundled scripts, not scripts downloaded with `curl`
  - remove: table rows for `git-release.sh`, `domergepr.sh` and `ci_node_js.sh`, which does not exist
