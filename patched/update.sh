#!/usr/bin/env bash
# Puts a newer Syft release under our edits, on a branch update/<release>. Pushes nothing.
#   patched/update.sh             the newest release
#   patched/update.sh v1.60.0     that release
#   patched/update.sh --verify    change nothing, only build and test what is here
#   patched/update.sh --prepare [release]    as above, without building or running any Syft code
set -euo pipefail

upstream=${SYFT_UPSTREAM:-https://github.com/anchore/syft.git}
cd "$(git rev-parse --show-toplevel)"
version_file=patched/UPSTREAM_VERSION

die() { echo "ERROR: $*" >&2; exit 1; }

verify() {
  echo "== build"
  go build ./...
  echo "== tests of the changed packages"
  # Test_JSONSchemaConventions compares generated files with upstream's own git history.
  go test -skip '^Test_JSONSchemaConventions$' ./syft/pkg ./syft/linux ./syft/format ./syft/format/syftjson \
    ./syft/format/cyclonedxjson ./syft/format/spdxjson ./syft/pkg/cataloger/internal/binutils
  echo "== no method lookup by name"
  local tmp
  tmp=$(mktemp -d)
  # grpcnotrace: without it gRPC's debug page brings such a call in.
  CGO_ENABLED=0 go build -tags grpcnotrace -ldflags "-dumpdep" -o "$tmp/check" ./patched/check > "$tmp/deps" 2>&1 ||
    { tail -n 20 "$tmp/deps" >&2; rm -rf "$tmp"; die "the check program does not build"; }
  "$tmp/check" . > /dev/null || { rm -rf "$tmp"; die "the check program does not scan a folder"; }
  grep -aq ' -> ' "$tmp/deps" || { rm -rf "$tmp"; die "the linker printed no dependency list"; }
  grep -a ' <ReflectMethod>' "$tmp/deps" | sed -e 's/ <ReflectMethod>.*//' -e 's/.* -> //' | sort -u > "$tmp/found" || true
  if [ -s "$tmp/found" ]; then
    echo "These functions look a method up by name, which keeps all unused code in the program:" >&2
    cat "$tmp/found" >&2
    rm -rf "$tmp"
    die "find their caller in Syft and replace it as our other edits do"
  fi
  rm -rf "$tmp"
}

if [ "${1:-}" = --verify ]; then
  verify
  echo "OK: Syft $(cat "$version_file") with our edits builds and passes."
  exit 0
fi

prepare=
if [ "${1:-}" = --prepare ]; then prepare=1; shift; fi

[ -z "$(git status --porcelain)" ] || die "there are uncommitted changes; commit or remove them first"

current=$(cat "$version_file")
target=${1:-}
if [ -z "$target" ]; then
  target=$(git ls-remote --tags --refs "$upstream" 'refs/tags/v*' | sed 's|.*refs/tags/||' |
    grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$' | sort -V | tail -n 1)
  [ -n "$target" ] || die "no release found at $upstream"
fi
[[ $target =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "'$target' is not a release like v1.60.0"

if [ "$target" = "$current" ]; then
  echo "Already on Syft $current."
  exit 0
fi
[ "$(printf '%s\n%s\n' "$current" "$target" | sort -V | tail -n 1)" = "$target" ] || die "$target is older than $current"

git rev-parse -q --verify "refs/heads/update/$target" > /dev/null && die "the branch update/$target exists; delete it to start again"
echo "== Syft $current to $target"
# Kept outside refs/tags, so a push never sends Syft's own tags.
git fetch --quiet --no-tags --depth=1 "$upstream" "+refs/tags/$current:refs/upstream/$current" "+refs/tags/$target:refs/upstream/$target"
patch=$(mktemp)
git diff --binary --full-index "refs/upstream/$current" "refs/upstream/$target" -- . ':!.github' ':!patched' > "$patch"
[ -s "$patch" ] || die "no difference between $current and $target"
if ! git apply --3way --index "$patch"; then
  echo >&2
  echo "CONFLICT: Syft changed the same lines as our edits, in:" >&2
  git diff --name-only --diff-filter=U >&2
  rm -f "$patch"
  die "resolve them as .github/README.md says under \"When it stops\", or undo with: git reset --hard"
fi
rm -f "$patch"
echo "$target" > "$version_file"

if [ -z "$prepare" ]; then verify; fi

git switch --quiet -c "update/$target"
git add "$version_file"
git commit --quiet -m "Syft $target"
echo "OK: committed Syft $target on the branch update/$target. Push it with:"
echo "  git push -u origin update/$target"
echo "and open a pull request into patched. The tag is made when it is merged."
