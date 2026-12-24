#!/usr/bin/env bash
# Tags the commit checked out here as the next <release>-patched.<n>, unless the newest tag of that
# release already holds the same source. Run by the verify workflow after a merge into patched.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"

release=$(cat patched/UPSTREAM_VERSION)
last=$(git tag --list "$release-patched.*" | sort -V | tail -n 1)
if [ -n "$last" ] && git diff --quiet "$last" HEAD -- . ':!.github' ':!patched'; then
  echo "$last already holds this source."
  exit 0
fi
next="$release-patched.$((${last##*.} + 1))"
[ -n "$last" ] || next="$release-patched.1"
git tag -a "$next" -m "Syft $release with our edits"
git push origin "refs/tags/$next"
echo "Tagged $next."
