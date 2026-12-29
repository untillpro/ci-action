#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(dirname "$(realpath "$0")")"

echo "Starting cherry-pick..."
case "$branch" in
  rc) source_branch="main" ;;
  release) source_branch="rc" ;;
  *)
    echo "Target branch must be 'rc' or 'release', but it is '$branch'"
    exit 1
    ;;
esac

# commit_list holds commit hashes separated by spaces or line breaks.
# With -d '' read takes all lines, and returns 1 at the end of the input.
read -r -d '' -a requested_commits <<< "$commit_list" || true
echo "Requested commits: ${requested_commits[*]}"

if [ "${#requested_commits[@]}" -eq 0 ]; then
  if [[ "$repo" != "airs-bp3" ]]; then
    echo "List of commits to cherry-pick is empty"
    exit 1
  fi
  echo "No commits are required to cherry-pick. Will upgrade voedger version."
fi

echo "Clone https://github.com/$org/$repo"
git clone -b "$branch" "https://github.com/$org/$repo" chp
cd chp

git config --local user.email "v.istratenko@dev.untill.com"
git config --local user.name "upload-robot"

if [ "${#requested_commits[@]}" -eq 0 ]; then
  go mod tidy
  git commit -am "Cherry-pick auto-create" --allow-empty
  git push origin "$branch"
  exit 0
fi

if ! git show-ref --verify --quiet "refs/remotes/origin/$source_branch"; then
  echo "Source branch '$source_branch' does not exist"
  exit 1
fi

# Check every commit before the first cherry-pick
commits=()
for requested_commit in "${requested_commits[@]}"; do
  if ! commit=$(git rev-parse --verify --quiet "$requested_commit^{commit}"); then
    echo "Commit $requested_commit does not exist"
    exit 1
  fi
  if ! git merge-base --is-ancestor "$commit" "origin/$source_branch"; then
    echo "Commit $requested_commit is not in the branch '$source_branch', so it cannot be picked to '$branch'"
    exit 1
  fi
  commits+=("$commit")
done

# Oldest first, and a parent always before its child, even if their dates are equal
sorted_commits=$(git rev-list --reverse --date-order "origin/$source_branch" | grep -Fx -f <(printf '%s\n' "${commits[@]}"))

for commit in $sorted_commits; do
  echo "Cherry-picking commit $commit from $source_branch to $branch..."
  git cherry-pick "$commit" -m 1 || {
    echo "Error cherry-picking commit $commit. Aborting."
    exit 1
  }
done

# Run Go-specific dependency updates only when the project language is Go
LANGUAGE=$(bash "$SCRIPT_DIR/detect_language.sh")
if [ "$LANGUAGE" = "go" ]; then
  go get "github.com/voedger/voedger@$branch"
  go mod tidy
fi

git add .
git commit -m "Cherry-pick auto-create" --allow-empty
git push origin "$branch"

echo "Cherry-pick completed successfully."
