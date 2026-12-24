#!/bin/sh
# Build this fork's unsigned macOS app (no dmgbuild, no payload staging):
#   apps/desktop/release/mac-arm64/Hermes Custom.app
#
# The app talks to the Hermes backend the CLI installed (~/.hermes) and shares its
# settings/sessions. Quit the official Hermes Desktop before launching it: both
# builds take the same single-instance lock.
#
# HERMES_PYTHON: electron-builder's packaging tools need a prepared interpreter;
# the Hermes install already ships one, so point at it unless told otherwise.
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
tools="$HOME/.hermes/tools"

if [ -z "${HERMES_PYTHON:-}" ]; then
  for candidate in "$tools"/python-*/bin/python3; do
    [ -x "$candidate" ] && HERMES_PYTHON="$candidate" && break
  done
fi

if [ -z "${HERMES_PYTHON:-}" ]; then
  echo "Set HERMES_PYTHON to a Python 3.11+ interpreter (or install Hermes so ~/.hermes/tools has one)." >&2
  exit 1
fi

cd "$root"
pnpm install --frozen-lockfile
CSC_IDENTITY_AUTO_DISCOVERY=false pnpm --dir apps/desktop run pack

echo
echo "Built: $root/apps/desktop/release/mac-arm64/Hermes Custom.app"
echo "Run:   open \"$root/apps/desktop/release/mac-arm64/Hermes Custom.app\""
