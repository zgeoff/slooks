#!/usr/bin/env bash
# Packs the package with bun, with no credential, and lists the tarball with
# its SHA-256 in the shape that zgeoff/tools' npm-publish.yml reads. The
# publish job checks the digest, then publishes the tarball.
#
#   scripts/pack-npm-tarball.sh
#
# Writes the tarball to dist/npm-tarball, and packed=<JSON array> to
# $GITHUB_OUTPUT when it is set: one entry, with folder, name, version, file
# (relative to dist/npm-tarball) and sha256.
set -euo pipefail

cd "$(dirname "$0")/.."

out=dist/npm-tarball

rm -rf "$out"
mkdir -p "$out"
bun pm pack --destination "$out"

file=$(cd "$out" && ls -- *.tgz)
sha256=$(sha256sum "$out/$file" | cut -d' ' -f1)
packed=$(jq -c --arg file "$file" --arg sha256 "$sha256" \
  '[{folder: ".", name, version, file: $file, sha256: $sha256}]' package.json)
echo "packed $packed"

if [ -n "${GITHUB_OUTPUT:-}" ]; then
  echo "packed=$packed" >> "$GITHUB_OUTPUT"
fi
