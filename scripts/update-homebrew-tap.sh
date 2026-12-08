#!/usr/bin/env bash
# Commits the Homebrew formula for one released version to the tap, reading
# each platform's checksum from the SHA256SUMS that the release holds.
#
#   scripts/update-homebrew-tap.sh <version> <path to SHA256SUMS>
#
# Env: GH_TOKEN, a token that may push to the tap; TAP, the tap's owner/name.
set -euo pipefail

version="$1"
sums="$2"
formula="$(dirname "$0")/build-formula.sh"
tap=$(mktemp -d)

git clone "https://x-access-token:$GH_TOKEN@github.com/$TAP.git" "$tap"
mkdir -p "$tap/Formula"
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
