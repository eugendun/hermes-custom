#!/bin/sh
# Täglicher Update-Lauf für den Fork: Backend aktualisieren, Fork rebasen, bauen, installieren.
#
#   ./scripts/custom-nightly.sh             vollständiger Lauf
#   ./scripts/custom-nightly.sh --dry-run   nur prüfen und berichten, nichts ändern
#   ./scripts/custom-nightly.sh --no-build  Backend + Rebase, aber nicht bauen
#
# Aufruf durch die Hermes-Routine "hermes-custom nightly" (cron, no_agent) über den Wrapper
# ~/.hermes/scripts/custom-nightly.sh. Die Ausgabe ist der Bericht der Routine; Exit != 0 = Fehler.
#
# Regeln, an denen sich der Lauf festhält:
#   - sauberer Arbeitsbaum ist Pflicht (ein Worktree mit offenen Änderungen kann nicht rebasen)
#   - nur vorwärts rebasen: die Basis steht in refs/custom-base, ein älterer Install-Commit
#     (Kanalwechsel nach unten) wird gemeldet statt automatisch angewandt
#   - Konflikt oder rotes tsc verwirft den Rebase und lässt den funktionierenden Stand installiert
#   - ohne Codeänderung wird nicht gebaut (sonst würde die App grundlos neu gestartet)
set -eu

# Der Fork ist das Verzeichnis ueber scripts/. Startet eine Kopie ausserhalb (Cron-Wrapper in ~/.hermes/scripts),
# steht der Fork nicht neben dem Script - dann gilt der uebliche Pfad.
fork=$(cd "$(dirname "$0")/.." && pwd)
if [ ! -f "$fork/scripts/build-custom-mac.sh" ] && [ -f "$HOME/hermes-custom/scripts/build-custom-mac.sh" ]; then
  fork="$HOME/hermes-custom"
fi
if [ -n "${CUSTOM_FORK:-}" ]; then fork="$CUSTOM_FORK"; fi
install="$HOME/.hermes/hermes-agent"
branch=custom/no-nous
logdir="$HOME/.hermes/logs"
log="$logdir/custom-nightly.log"
stamp=$(date '+%Y-%m-%d %H:%M:%S')
tagstamp=$(date '+%Y%m%d-%H%M%S')

# Node, pnpm und die Hermes-Tools müssen auch in einem minimalen Cron-PATH auffindbar sein.
for d in "$HOME"/.hermes/tools/*/bin "$HOME"/.hermes/tools/pnpm-*; do
  [ -d "$d" ] && PATH="$d:$PATH"
done
PATH="$PATH:/opt/homebrew/bin:/usr/local/bin"
export PATH

dry=0
build=1
for arg in "$@"; do
  case "$arg" in
    --dry-run) dry=1 ;;
    --no-build) build=0 ;;
    -h|--help) sed -n '2,17p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "Unbekanntes Argument: $arg" >&2; exit 2 ;;
  esac
done

mkdir -p "$logdir"

say() { printf '%s\n' "$*"; }

note() {
  if [ "$(uname -s)" = 'Darwin' ]; then
    osascript -e "display notification \"$1\" with title \"Hermes Custom\"" >/dev/null 2>&1 || true
  fi
}

fail() {
  say "FEHLER: $1"
  if [ -n "${2:-}" ]; then say "$2"; fi
  note "Update abgebrochen: $1"
  exit 1
}

if command -v hermes >/dev/null 2>&1; then
  hermes_bin=$(command -v hermes)
elif [ -x "$HOME/.hermes/hermes-agent/.hermes/bin/hermes" ]; then
  hermes_bin="$HOME/.hermes/hermes-agent/.hermes/bin/hermes"
else
  fail "hermes-CLI nicht gefunden" "Weder im PATH noch unter $HOME/.hermes/hermes-agent/.hermes/bin/hermes"
fi

# Diese Datei liegt im Fork, und waehrend eines Rebase ist sie im Arbeitsbaum nicht da (der Zielcommit kennt sie
# nicht). Der Cron-Wrapper darf deshalb nicht auf den Fork-Pfad zeigen: er startet diese Kopie.
self_copy="$HOME/.hermes/scripts/custom-nightly.sh"
if [ -f "$fork/scripts/custom-nightly.sh" ] && [ "$(cd "$(dirname "$0")" && pwd)/$(basename "$0")" != "$self_copy" ]; then
  cp "$fork/scripts/custom-nightly.sh" "$self_copy" 2>/dev/null || true
fi

say "== hermes-custom nightly · $stamp =="
echo "== hermes-custom nightly · $stamp ==" >>"$log" 2>/dev/null || true
if [ "$dry" -eq 1 ]; then say "   (Probelauf: nichts wird geändert)"; fi

# --- 1. Vorbedingungen -------------------------------------------------------
if [ ! -e "$install/.git" ]; then
  fail "Install-Baum fehlt" "$install ist kein Git-Checkout."
fi

# Ein abgebrochener Lauf kann einen Rebase mitten im Konflikt hinterlassen (detached HEAD, gemischter Baum).
# Den vor dem Pruefen raeumen, statt daran zu scheitern - der alte Stand bleibt installiert.
if [ -d "$fork/.git/rebase-merge" ] || [ -d "$fork/.git/rebase-apply" ]; then
  say "-> Raeume abgebrochenen Rebase in $fork auf"
  git -C "$fork" rebase --abort >/dev/null 2>&1 || git -C "$fork" rebase --quit >/dev/null 2>&1 || true
fi

dirty=$(git -C "$fork" status --porcelain)
if [ -n "$dirty" ]; then
  fail "Arbeitsbaum nicht sauber" \
    "In $fork liegen uncommittete Änderungen — bitte committen oder verwerfen, dann läuft die Routine weiter."
fi

current_branch=$(git -C "$fork" rev-parse --abbrev-ref HEAD)
if [ "$current_branch" != "$branch" ]; then
  fail "Falscher Branch" "Der Fork steht auf '$current_branch', erwartet wird '$branch'."
fi

before_fork=$(git -C "$fork" rev-parse HEAD)
before_install=$(git -C "$install" rev-parse HEAD)
base=$(git -C "$fork" rev-parse -q --verify refs/custom-base 2>/dev/null || git -C "$fork" merge-base HEAD origin/main)

say "   Fork:    $(git -C "$fork" rev-parse --short HEAD)"
say "   Backend: $(git -C "$install" rev-parse --short HEAD)"
say "   Basis:   $(printf '%.10s' "$base")"

# --- 2. Backend aktualisieren ------------------------------------------------
if [ "$dry" -eq 1 ]; then
  say "-> Backend: Prüfung (hermes update --check)"
  "$hermes_bin" update --check 2>&1 | tail -5 | sed 's/^/   /' || true
  target=$before_install
else
  say "-> Backend: hermes update --yes --no-gateway-restart"
  printf '\n--- %s hermes update\n' "$stamp" >>"$log"
  if ! "$hermes_bin" update --yes --no-gateway-restart >>"$log" 2>&1; then
    fail "Backend-Update fehlgeschlagen" "Log: $log · der installierte Stand bleibt unverändert."
  fi
  target=$(git -C "$install" rev-parse HEAD)
  say "   Ziel:    $(printf '%.10s' "$target")"
fi

# --- 3. Rebase-Entscheidung --------------------------------------------------
if [ "$target" = "$base" ]; then
  say "-> Fork ist schon auf der Backend-Basis — kein Rebase."
elif git -C "$fork" merge-base --is-ancestor "$base" "$target"; then
  say "-> Rebase auf $(printf '%.10s' "$target")"
  if [ "$dry" -eq 1 ]; then
    say "   (Probelauf: Rebase wird nicht ausgeführt)"
    if git -C "$fork" merge-tree --write-tree "$target" HEAD >/dev/null 2>&1; then
      say "   Probe: keine Konflikte erwartet."
    else
      say "   Probe: Konflikte möglich — der echte Lauf bricht dann ab und meldet die Dateien."
    fi
  else
    git -C "$fork" tag -f "backup/nightly-$tagstamp" "$before_fork" >/dev/null
    if ! git -C "$fork" rebase "$target" >>"$log" 2>&1; then
      git -C "$fork" rebase --abort >/dev/null 2>&1 || true
      fail "Rebase-Konflikt" "Der Rebase wurde abgebrochen, der alte Stand bleibt installiert. Log: $log"
    fi
    git -C "$fork" update-ref refs/custom-base "$target"
    say "   Neuer Fork-Tip: $(git -C "$fork" rev-parse --short HEAD)"
  fi
else
  fail "Backend älter als die Fork-Basis" \
    "Install-Commit liegt hinter der Basis — Kanal gewechselt? Kein automatisches Rebase."
fi

new_fork=$(git -C "$fork" rev-parse HEAD)
if [ "$dry" -eq 1 ]; then
  say "== Probelauf beendet — es wurde nichts geändert. =="
  exit 0
fi

if [ "$new_fork" = "$before_fork" ]; then
  say "== Keine Änderung — nichts zu bauen. =="
  exit 0
fi

# --- 4. Typen prüfen ---------------------------------------------------------
say "-> Typecheck (tsc --build)"
# Der Desktop-Monorepo braucht mehr als die 4 GB V8-Default; ohne das stirbt tsc mit "heap out of memory".
if ! (cd "$fork/apps/desktop" && NODE_OPTIONS=--max-old-space-size=8192 npx tsc --build tsconfig.json --pretty false) >>"$log" 2>&1; then
  git -C "$fork" reset --hard "$before_fork" >/dev/null
  git -C "$fork" update-ref refs/custom-base "$base"
  fail "Typecheck nach dem Rebase rot" "Rebase verworfen, alter Stand bleibt installiert. Log: $log"
fi

# --- 5. Bauen und installieren ----------------------------------------------
if [ "$build" -eq 0 ]; then
  say "== Rebase übernommen, Build auf Wunsch übersprungen (--no-build). =="
  exit 0
fi

say "-> Build + Installation (build-custom-mac.sh)"
app_was_running=0
if pgrep -f 'Hermes Custom.app/Contents/MacOS' >/dev/null 2>&1; then app_was_running=1; fi
printf '\n--- %s build\n' "$stamp" >>"$log"
if ! (cd "$fork" && ./scripts/build-custom-mac.sh) >>"$log" 2>&1; then
  fail "Build fehlgeschlagen" "Der Rebase bleibt auf der Branch, die App läuft im alten Stand weiter. Log: $log"
fi

# --- 6. App zurückholen ------------------------------------------------------
# Nur, wenn sie vor dem Lauf offen war: nachts soll der Build keine App starten, die niemand
# geöffnet hat. Der Neustart ist verzögert und abgekoppelt, damit dieser Bericht zuerst zugestellt
# wird — ein App-Start kann den Gateway ersetzen, in dem der Cron-Worker läuft.
if [ "$app_was_running" -eq 1 ]; then
  if pgrep -f 'Hermes Custom.app/Contents/MacOS' >/dev/null 2>&1; then
    say "   App läuft bereits."
  else
    nohup sh -c 'sleep 20; open -a "Hermes Custom"' >/dev/null 2>&1 &
    say "   App wird in 20 s neu gestartet."
  fi
else
  say "   App war nicht geöffnet — bleibt geschlossen."
fi

say "== Fertig: Fork $(git -C "$fork" rev-parse --short HEAD) auf Backend $(printf '%.10s' "$target") =="
note "Hermes Custom aktualisiert"
