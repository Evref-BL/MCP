#!/usr/bin/env bash
# Refuses a release whose tag is not the version its code declares, which
# serverInfo and the telemetry resource report. A release made by hand skips
# the release pull request that sets MCP class >> version. The version is read
# as a release reads it, by .github/release/version, on the tag's own tree;
# a tag older than that reader is read by this checkout's.
set -euo pipefail

release=${1:?Give a release tag of the form vX.Y.Z}
reader="$(cd "$(dirname "${BASH_SOURCE[0]}")/../release" && pwd)/version"
tree=$(mktemp -d)
trap 'rm -rf "$tree"' EXIT
git archive "$release^{commit}" | tar -x -C "$tree"
if [ -f "$tree/.github/release/version" ]; then
  reader="$tree/.github/release/version"
fi
declared=$(cd "$tree" && bash "$reader")

if [[ "v$declared" != "$release" ]]; then
  echo "Release $release declares version ${declared:-none} in MCP class >> version." >&2
  echo "Release through the release pull request, which sets it." >&2
  exit 1
fi
echo "Release $release declares $declared."
