# Harden shared CI, cherry-pick and release workflows in ci-action

- URL: https://untill.atlassian.net/jira/browse/AIR-5589
- ID: AIR-5589
- State: in-progress
- Author: Denis Gribanov
- Labels: none
- Assignees: Denis Gribanov
- Parent: AIR-5588

## Why

Both airs-bp3 and voedger run workflows from `untillpro/ci-action`. Changes here affect which code runs with caller credentials. The shared Go test step receives a token, and several jobs download scripts from `main` at runtime.

## What

### Implemented locally, pending rollout

- Disable checkout credential persistence in `ci.yml`, `cp.yml`, `rc.yml` and `checkout-and-setup-go`
- Remove the configurable `persist-credentials` input so checkout always removes its credentials immediately
- Grant only `contents: read` to the checkout jobs in `cp.yml` and `rc.yml`. Disable other job permissions for `GITHUB_TOKEN`
- Use temporary Git authentication for private modules, cherry-picks and release operations. Remove token-bearing global Git settings

### Separate credentials

- Define the minimum permissions that callers must supply for dependencies, team checks, issue updates and release writes
- Separate dependency downloads from test execution in `ci.yml` and `scripts/ci_go.sh`. Remove credentials before running repository tests
- Give write credentials only to authorized jobs that need them. Keep the current use of `REPOREADING_TOKEN`. [AIR-5592](https://untill.atlassian.net/browse/AIR-5592) proposes a separate release token
- Review any repository credentials used directly by ci-action. Rotate credentials if previous exposure cannot be ruled out

### Validate inputs and protect release branches

- Pass workflow inputs to shell commands through quoted environment variables. Remove the unused `extra_env` input
- Validate the Go version from `go.mod` or `go.work` before using it in installation commands
- In `scripts/cp.sh`, verify each commit belongs to the expected source branch before changing the target. Use `main` for `rc` and `rc` for `release`
- In `scripts/rc.sh`, initialize `source_branch` before its first use. The script deletes the `rc` branch and creates it again, see the exclusion in the acceptance criteria

### Secure dependencies and workflow changes

- Pin external actions and reusable workflows to reviewed full commit SHAs. Run bundled scripts from the same reviewed revision as the workflow
- Remove runtime `curl | bash` downloads. Replace `HEAD` and `@latest` with explicit versions
- Automate dependency update pull requests. Apply [GitHub’s secure use recommendations](https://docs.github.com/en/actions/reference/security/secure-use)
- Set read-only default workflow permissions
- Restrict release branch writes to authorized automation. Apply environment approval rules where supported
- Run `actionlint` and `zizmor` or equivalent checks on workflow changes

## Acceptance criteria

- Checkout leaves no credentials in local or global Git configuration. Pull request tests receive no repository-write or release credentials
- Invalid inputs, unauthorized requests and commits outside the expected source branch leave the target branch unchanged
- A failed or concurrent release operation preserves the previous branch or a newer authorized update. Exclusion: `scripts/rc.sh` deletes the `rc` branch and creates it again, so a failure after the deletion can leave `rc` missing, and a concurrent update of `rc` can be lost
- A reviewed revision passes CI, private dependency downloads, cherry-pick and release-candidate checks in a private repository
- Both caller repositories can pin the verified revision. The private validation results are available before voedger re-enables `cp.yml`
