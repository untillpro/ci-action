#!/usr/bin/env bash
set -Eeuo pipefail

# Go language-specific CI logic, extracted from ci_main.sh

build_test_cmd() {
    local cmd="$1"
    cmd="$cmd -count=1"
    if [ "$CODECOV_GO_RACE" = "true" ]; then
        cmd="$cmd -race"
    fi
    if [ "$SHORT_TEST" = "true" ]; then
        cmd="$cmd -short"
    fi
    echo "$cmd"
}

echo "::group::Build & test"

export GOPRIVATE="github.com/untillpro/*"

# Run go mod tidy
go mod tidy

# Run go test
TEST_CMD="go test ./..."
TEST_CMD=$(build_test_cmd "$TEST_CMD")
echo $TEST_CMD
eval "$TEST_CMD"

echo "::endgroup::"

