#!/usr/bin/env bash
# Copyright (c) 2020-present unTill Pro, Ltd. and Contributors
#
# This source code is licensed under the MIT license found in the
# LICENSE file in the root directory of this source tree.

set -Eeuo pipefail

# Detect project language (go, node_js or github_actions) in the current checkout.

if [ -f "go.mod" ]; then
    echo "go"
    exit 0
fi

FIND_BIN=/usr/bin/find

# Succeeds if a file outside hidden folders and node_modules matches one of the name patterns
has_file() {
    local names=(-name "$1")
    local pattern
    for pattern in "${@:2}"; do
        names+=(-o -name "$pattern")
    done
    [ -n "$("$FIND_BIN" . -type f \( "${names[@]}" \) -not -path "*/.*/*" -not -path "*/node_modules/*" -print -quit)" ]
}

if has_file "*.js" "*.jsx" "*.ts" "*.tsx"; then
    echo "node_js"
    exit 0
fi

# A repository that only provides GitHub Actions, such as ci-action
if has_file "action.yml" "action.yaml"; then
    echo "github_actions"
    exit 0
fi

echo "unknown"
