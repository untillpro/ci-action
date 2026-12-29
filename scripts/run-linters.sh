#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(dirname "$(realpath "$0")")"

version="2.14.0"

name="golangci-lint-${version}-linux-amd64"
install_dir=$(mktemp -d)
trap 'rm -rf "$install_dir"' EXIT

echo "Install golangci-lint ${version}"
curl -fsSL -o "$install_dir/$name.tar.gz" "https://github.com/golangci/golangci-lint/releases/download/v${version}/${name}.tar.gz"
tar -xzf "$install_dir/$name.tar.gz" -C "$install_dir"

"$install_dir/$name/golangci-lint" --version

# lint-all.sh finds golangci-lint in PATH
export PATH="$install_dir/$name:$PATH"

bash "$SCRIPT_DIR/lint-all.sh"
