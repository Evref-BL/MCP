#!/usr/bin/env bash
# Refuses a release whose tag is not the version its code declares, which
# serverInfo and the telemetry resource report. A release made by hand skips
# the release pull request that sets MCP class >> version. The version is read
# as a release reads it, by .github/release/version, on the tag's own tree.
set -euo pipefail

release=${1:?Give a release tag of the form vX.Y.Z}
tree=$(mktemp -d)
trap 'rm -rf "$tree"' EXIT
git archive "$release^{commit}" | tar -x -C "$tree"
declared=$(cd "$tree" && bash .github/release/version)

if [[ "v$declared" != "$release" ]]; then
  echo "Release $release declares version ${declared:-none} in MCP class >> version." >&2
  echo "Release through the release pull request, which sets it." >&2
  exit 1
fi
echo "Release $release declares $declared."
