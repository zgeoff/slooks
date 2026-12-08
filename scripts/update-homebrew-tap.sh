#!/usr/bin/env bash
# Commits the Homebrew formula for one released version to the tap, reading
# each platform's checksum from the SHA256SUMS that the release holds. It
# checks SHA256SUMS against the digest that the build output, and leaves a
# formula for a newer version alone, so a rerun of an older release's run
# never rolls the tap back.
#
#   scripts/update-homebrew-tap.sh <version> <path to SHA256SUMS> <its SHA-256>
#
# Env: GH_TOKEN, a token that may push to the tap; TAP, the tap's owner/name.
set -euo pipefail

version="$1"
sums="$2"
expected="$3"
formula="$(dirname "$0")/build-formula.sh"
tap=$(mktemp -d)

actual=$(sha256sum "$sums" | cut -d' ' -f1)

if [ "$actual" != "$expected" ]; then
  echo "SHA256SUMS has SHA-256 $actual, and the build output $expected" >&2
  exit 1
fi

git clone "https://x-access-token:$GH_TOKEN@github.com/$TAP.git" "$tap"
mkdir -p "$tap/Formula"

current=$(sed -n 's/^  version "\(.*\)"$/\1/p' "$tap/Formula/slooks.rb" 2> /dev/null || true)

if [ -n "$current" ] && [ "$current" != "$version" ] &&
  [ "$(printf '%s\n%s\n' "$current" "$version" | sort -V | tail -n1)" = "$current" ]; then
  echo "the tap's formula is at $current, newer than $version; leaving it"
  exit 0
fi

bash "$formula" "$version" "$sums" > "$tap/Formula/slooks.rb"

cd "$tap"
git config user.name "github-actions[bot]"
git config user.email "41898282+github-actions[bot]@users.noreply.github.com"
git add Formula/slooks.rb

if git diff --cached --quiet; then
  echo "formula already at $version"
  exit 0
fi

git commit -m "slooks $version"
git push
