#!/bin/sh
# Build this fork's unsigned macOS app and install it beside the official Hermes.
#
#   ./scripts/build-custom-mac.sh              build + install to /Applications
#   ./scripts/build-custom-mac.sh --no-install build only
#
# What it does: pnpm install, electron-builder pack (no payload staging, no DMG), then
# ditto → /Applications/Hermes Custom.app, clears quarantine and re-signs ad-hoc so macOS
# keeps one stable identity for TCC prompts.
#
# The app talks to the Hermes backend the CLI installed (~/.hermes) and shares its settings and
# sessions. It pins its own userData (HermesCustom), so it runs beside the official app.
#
# HERMES_PYTHON: electron-builder's packaging tools need a prepared interpreter; the Hermes
# install already ships one, so this points at it unless you say otherwise.
set -eu

install=1
for arg in "$@"; do
  case "$arg" in
    --no-install) install=0 ;;
    -h|--help)
      sed -n '2,14p' "$0" | sed 's/^# \{0,1\}//'
      exit 0
      ;;
    *)
      echo "Unknown argument: $arg" >&2
      exit 2
      ;;
  esac
done

root=$(cd "$(dirname "$0")/.." && pwd)
tools="$HOME/.hermes/tools"
app_name="Hermes Custom"
built="$root/apps/desktop/release/mac-arm64/${app_name}.app"
target="/Applications/${app_name}.app"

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

if [ ! -d "$built" ]; then
  echo "Build finished but $built is missing." >&2
  exit 1
fi

echo
echo "Built: ${built}"

if [ "$install" -eq 0 ]; then
  exit 0
fi

# Replacing a running bundle leaves the old process alive and the new one locked out. An app that
# was installed over by the official build runs a binary called "Hermes", so match the bundle path,
# not the executable name, and wait for it to actually exit.
if pgrep -f "${app_name}.app/Contents/MacOS" >/dev/null 2>&1; then
  echo "Quitting the running ${app_name}…"
  osascript -e "tell application \"$app_name\" to quit" >/dev/null 2>&1 || true
  sleep 2
  pkill -f "${app_name}.app/Contents/MacOS" >/dev/null 2>&1 || true

  waited=0
  while pgrep -f "${app_name}.app/Contents/MacOS" >/dev/null 2>&1 && [ "$waited" -lt 10 ]; do
    sleep 1
    waited=$((waited + 1))
  done

  if pgrep -f "${app_name}.app/Contents/MacOS" >/dev/null 2>&1; then
    echo "Force-quitting the remaining ${app_name} process…"
    pkill -9 -f "${app_name}.app/Contents/MacOS" >/dev/null 2>&1 || true
    sleep 1
  fi
fi

echo "Installing to ${target}…"
rm -rf "$target"
ditto "$built" "$target"
xattr -dr com.apple.quarantine "$target" >/dev/null 2>&1 || true
codesign --force --deep --sign - "$target" >/dev/null 2>&1
codesign --verify --deep --strict "$target"

echo "Installed and signed: ${target}"
echo "Launch: open -a \"$target\""
