#!/usr/bin/env bash
# Proves one compiled slooks binary on its own platform: it prints its
# version and help, `events` with no daemon fails, and `send` with no token
# names the missing token.
#
#   scripts/smoke-binary.sh <path to the binary>
# No pipefail: `send` exits non-zero by design, and each check reads only
# grep's status.
set -eu

bin="$1"

chmod +x "$bin"
"$bin" --version | grep -q '^[0-9]'
"$bin" help | grep -q 'slooks daemon'

if "$bin" events; then
  echo "events should fail with no daemon" >&2
  exit 1
fi

SLOOKS_CONFIG=/nonexistent/config.json "$bin" send C1 hi 2>&1 | grep -q 'no user token'
