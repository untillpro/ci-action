#!/usr/bin/env bash
set -Eeuo pipefail

# Detect Go version from go.work/go.mod in the given directory (or current dir by default).

dir="${1:-.}"

if [ ! -d "$dir" ]; then
	echo "Directory '$dir' does not exist" >&2
	exit 1
fi

cd "$dir"

if [ -f go.work ]; then
	ver=$(grep '^go ' go.work | head -n 1 | awk '{print $2}')
elif [ -f go.mod ]; then
	ver=$(grep '^go ' go.mod | head -n 1 | awk '{print $2}')
else
	echo "No go.work or go.mod found in '$dir'" >&2
	exit 1
fi

# The file can have CRLF line endings
ver="${ver%$'\r'}"

if [ -z "$ver" ]; then
  echo "Unable to detect Go version" >&2
  exit 1
fi

if [[ ! "$ver" =~ ^[0-9]+\.[0-9]+(\.[0-9]+|(beta|rc)[0-9]+)?$ ]]; then
  echo "Go version in '$dir' is not valid, expected a version such as 1.27, 1.27.5 or 1.27rc1" >&2
  exit 1
fi

if [ -n "${GITHUB_OUTPUT:-}" ]; then
  echo "go-version=$ver" >> "$GITHUB_OUTPUT"
else
  echo "$ver"
fi
