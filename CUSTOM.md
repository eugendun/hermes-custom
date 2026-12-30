# Hermes Custom — privater Desktop-Build ohne Nous-Abo

Diese Datei beschreibt, was dieser Fork ist und wie man ihn nach einem Update des offiziellen
Hermes wieder auf denselben Stand bringt.

## Was das ist

| | |
|---|---|
| Fork | `~/hermes-custom` — Git-Worktree des installierten Repos, Branch `custom/no-nous` |
| Upstream | `~/.hermes/hermes-agent` (das, was `hermes update` aktualisiert) |
| Basis-Commit | siehe `git log --oneline -1` im Fork (der Commit trägt das komplette Patch-Set) |
| Installiert als | `/Applications/Hermes Custom.app`, Bundle-ID `dev.eugen.hermes-custom` |
| UI-State | `~/Library/Application Support/HermesCustom` (eigener userData, eigener Single-Instance-Lock) |
| Backend | gemeinsam mit dem Original: `~/.hermes` — gleiche Sessions, Keys, Skills, Gateway |
| Weiterer Rechner | Windows-Rechner: siehe [Windows](#windows) |

Der Fork ändert nur die Desktop-Oberfläche, nicht den Agenten. Deshalb läuft er neben der
offiziellen App und teilt sich mit ihr das Backend.

### Was entfernt wurde

- Abrechnung/Plan: Settings-Tab, Home-Zeile, Composer-Strips, Credits-/Billing-Aktionen in
  Fehlerkarten, Free-Tier-Sign-in-Dialog, Onboarding-Intro
- Hermes Cloud als Gateway-Modus, Nous-Web-Access-Seite
- Nous-Zeilen und Sign-in-Pfade in Toolsets, STT/TTS und Live-Voice
- Portal-Links in Capabilities

### Was stattdessen drin ist

- Update-Hinweis auf offizielle Releases (GitHub-API, 6 h Cache, ein Toast pro Tag) —
  **ohne** Installationsmöglichkeit
- Eigene Identität, eigenes userData, kein Update-Feed

## Täglich

```sh
open -a "/Applications/Hermes Custom.app"
```

Läuft parallel zum Original. Beide sehen dieselben Chats, weil das Backend dasselbe ist.

## Update aus dem Original-Repo

Der Ablauf hat zwei Teile: das Backend wird offiziell aktualisiert, danach wird der Fork auf den
neuen Commit gehoben und neu gebaut.

```sh
# 1. Backend + offizielle Desktop-App im Install-Baum aktualisieren
hermes update

# 2. Zielstand notieren (das Install ist danach detached auf diesem Commit)
git -C ~/.hermes/hermes-agent rev-parse HEAD
hermes --version

# 3. Fork auf diesen Commit rebasen
cd ~/hermes-custom
git fetch origin
git rebase <sha-aus-schritt-2>

# 4. Bauen und nach /Applications installieren
./scripts/build-custom-mac.sh

# 5. Prüfen
open -a "/Applications/Hermes Custom.app"     # startet?
# Settings ▸ About: Backend-Version = neue Version, „Official Hermes"-Zeile vorhanden
```

`hermes update` baut die Desktop-App **im Install-Baum** neu (die offizielle). Der Fork bleibt
davon unberührt — genau deshalb Schritt 3 und 4.

### Konflikt-Hotspots beim Rebase

Diese Dateien hat der Fork angefasst; hier kracht es am ehesten:

| Datei | Was dort passiert |
|---|---|
| `apps/desktop/product-identity.cjs` / `.d.cts` | Name, appId, `pinUserData`, kein Feed |
| `apps/desktop/electron/product-identity.ts` | userData-Pinning |
| `apps/desktop/src/app/settings/index.tsx` | Billing- und Web-Access-Seite aus der Navigation |
| `apps/desktop/src/app/settings/about-settings.tsx` | „Official Hermes"-Zeile |
| `apps/desktop/src/app/settings/settings-home.tsx` | Billing-Karte raus |
| `apps/desktop/src/app/chat/composer/status-stack/*` | Free-Tier- und Billing-Strips raus |
| `apps/desktop/src/components/assistant-ui/thread/assistant-message.tsx` | Credits-/Billing-Aktionen raus |
| `apps/desktop/src/app/contrib/main-window-overlays.tsx` | Sign-in-Dialog raus, Upstream-Notice rein |
| `apps/desktop/src/store/onboarding.ts` | Free-Tier-Intro deaktiviert |
| `apps/desktop/src/app/shell/hooks/use-statusbar-items.tsx` | Kontingent-Chip raus |
| `apps/desktop/src/app/settings/{toolset-config-panel,stt-provider-field,live-voice-access,constants}.ts*` | Nous-Zeilen und -Modi raus |
| `apps/desktop/src/app/capabilities/connectors/*` | Portal-Links raus |
| `apps/desktop/src/lib/upstream-release.ts`, `src/components/upstream-release.tsx` | neu (Update-Hinweis) |
| `apps/desktop/src/components/free-tier/` | im Fork gelöscht — löscht Upstream neu hinzugekommene Dateien dort wieder mit |

Bei Konflikten gilt: die Absicht des Forks gewinnt (Fläche weg), die Struktur von Upstream bleibt
(neue Props, neue Hooks). Danach `npx tsc --build tsconfig.json` und die betroffenen Suiten laufen
lassen:

```sh
cd apps/desktop
npx tsc --build tsconfig.json --pretty false
npx vitest run src/app/settings src/app/shell src/app/capabilities/connectors
```

### Wenn der Rebase zu unübersichtlich wird

Das Patch-Set als Datei sichern und auf den neuen Stand anwenden:

```sh
cd ~/hermes-custom
base=$(git merge-base custom/no-nous origin/main)
git format-patch --stdout "$base"..custom/no-nous > /tmp/hermes-custom.patch

git checkout -B custom/no-nous <sha-aus-schritt-2>
git apply --3way /tmp/hermes-custom.patch   # Konflikte wie oben lösen
```

## Windows

Auf dem Windows-Rechner läuft normalerweise **nur das Backend**. Der Fork ändert ausschließlich die
Desktop-Oberfläche, das Backend ist Upstream-Code — ohne Desktop-App gibt es dort nichts zu rebasen
und nichts zu bauen.

| | |
|---|---|
| Backend | `%USERPROFILE%\.hermes` — offizielles Hermes, Kanal frei wählbar |
| Oberflächen dort | `hermes` (CLI), `hermes --tui`, `hermes dashboard` im Browser |
| Hintergrundbetrieb | `hermes gateway install` → Scheduled Task, Start beim Login optional, kein Admin |
| Brain-Chip | nur mit UI-Client (Desktop-App oder Webapp) — siehe Desktop-Build unten |

### Backend einrichten

```powershell
iex (irm https://hermesagent.com/install.ps1)        # Hermes: Backend, Node, pnpm, Python
hermes update --set-channel canary ; hermes update   # optional: derselbe Kanal wie auf dem Mac
hermes gateway install                               # läuft beim Login, Routines und Messenger inklusive
```

Ein Kanalwechsel ist hier folgenlos für den Mac: die Paarung Fork-Commit ↔ Backend-Commit gilt nur
auf Rechnern, auf denen die Fork-UI läuft.

### hermes-brain

```powershell
git clone https://github.com/eugendun/hermes-brain-plugin.git "$env:USERPROFILE\.hermes\plugins\hermes-brain"
git clone https://github.com/eugendun/hermes-brain.git "$env:USERPROFILE\hermes-brain"

hermes plugins enable hermes-brain
hermes tools enable memory
hermes config set memory.provider hermes-brain
```

Damit sind `brain_sync`, `brain_context`, `brain_write`, `brain_capture`, `brain_recall`,
`brain_remember`, der `/brain`-Slash-Command und der Memory-Provider aktiv; der Session-Open-Hook
zieht beim Start. Nur der Status-Chip braucht einen UI-Client, die `desktop-plugins`-Kopie entfällt im
CLI-Betrieb.

`%USERPROFILE%\hermes-brain` ist der Default-Pfad des Plugins, `HERMES_BRAIN` ist nicht nötig. Vor
dem ersten Sync Git-Zugang einrichten (`gh auth login` oder Git Credential Manager), sonst scheitert
nur der Push-Teil.

### Mac-App gegen den Windows-Backend (optional)

Statt dort eine App zu installieren, kann die Fork-UI vom Mac den Windows-Agenten fahren:
Settings → Machines → **Add connection** → **Remote machine**, URL (LAN, Tailscale Serve oder
Cloudflare Tunnel; Standard-Port `9120`) und den Session-Token aus `hermes dashboard`. Danach hast du
die ent-Nous-te Oberfläche mit den Windows-Tools und -Pfaden — für Builds dort meist der bessere
Weg als eine zweite App-Installation.

### Desktop-Build auf Windows (optional)

Nur nötig, wenn die Fork-UI direkt auf dem Rechner laufen soll. Kein MSIX: `dist:win` baut ein
signatur- und vertrauenspflichtiges Paket — für den Eigengebrauch läuft der Build aus seinem
entpackten Ordner.

| | |
|---|---|
| Fork-Checkout | `%USERPROFILE%\hermes-custom` — Worktree des Install-Baums `%USERPROFILE%\.hermes\hermes-agent` |
| Installiert als | `%LOCALAPPDATA%\Programs\Hermes Custom\Hermes Custom.exe` + Startmenü- und Desktop-Verknüpfung |
| UI-State | `%APPDATA%\HermesCustom` (eigener userData, eigener Single-Instance-Lock) |
| Backend | gemeinsam mit dem Original: `%USERPROFILE%\.hermes` |
| Build | `.\scripts\build-custom-win.ps1` — `-NoInstall` baut nur, `-NoShortcuts` legt keine Verknüpfungen an |

```powershell
$repo = "$env:USERPROFILE\.hermes\hermes-agent"
git -C $repo remote add fork https://github.com/eugendun/hermes-custom.git
git -C $repo fetch fork
git -C $repo worktree add "$env:USERPROFILE\hermes-custom" -b custom/no-nous fork/custom/no-nous

cd "$env:USERPROFILE\hermes-custom"
.\scripts\build-custom-win.ps1
```

Der Worktree hält den Fork automatisch auf dem Commit des lokalen Backends. Was das Skript macht:
`pnpm install --frozen-lockfile`, `pnpm --dir apps\desktop run pack` (Ergebnis
`apps\desktop\release\win-unpacked`), beendet eine laufende Instanz über ihren Pfad, spiegelt den
Ordner mit `robocopy /MIR` nach `%LOCALAPPDATA%\Programs\Hermes Custom` und legt Startmenü- und
Desktop-Verknüpfung an. `pnpm` nimmt es von PATH oder aus `%USERPROFILE%\.hermes\tools`,
`HERMES_PYTHON` aus `...\tools\python-*`.

Scheitert der Build an nativen Modulen (better-sqlite3 & Co.), fehlen die nativen
Build-Abhängigkeiten — das Repo bringt dafür `scripts\windows-build-deps.ps1` mit.

Update in dieser Variante wie beim Mac: `hermes update --yes --no-gateway-restart`, `git rebase` auf
den neuen Install-Commit, `.\scripts\build-custom-win.ps1`, `hermes gateway restart`. Läuft der
Rechner auf `stable` statt `canary`, ist der Fork-Commit älter als das Backend — dann genau so auf den
Install-Commit rebasen.

### Fallstricke

- `config.yaml` nicht mit Notepad speichern: UTF-8-BOM führt zu HTTP 400 „No models provided".
- CRLF-Warnungen von Git ignorieren — `.gitattributes` normalisiert die Zeilenenden.
- Beide Rechner syncen dasselbe Brain-Repo: `brain_sync` pullt `--ff-only`, also nicht gleichzeitig
  auf beiden schreiben, ohne vorher zu syncen.
- Nur im Desktop-Build relevant: die offizielle App und dieser Build haben getrennte userData
  (`Hermes` vs. `HermesCustom`) und laufen parallel; der Single-Instance-Lock gilt je userData.
- Für den Remote-Zugriff vom Mac muss der Gateway erreichbar sein: `127.0.0.1` reicht nur lokal, für
  den Rechner im LAN/über das Internet braucht es Tailscale Serve oder Cloudflare Tunnel (HTTPS).

## Nächtliche Routine

Ein Hermes-Cronjob aktualisiert den ganzen Stapel jede Nacht um 03:00 — Backend, Rebase, Build,
Installation — ohne Modell und ohne Tokens (`no_agent`, nur ein Shell-Skript).

| | |
|---|---|
| Job | `hermes-custom nightly`, ID `5013873c1e04`, `0 3 * * *` Europe/Berlin |
| Skript | `~/.hermes/scripts/custom-nightly.sh` (Wrapper) → `scripts/custom-nightly.sh` (Logik, im Fork) |
| Bericht | Bot-Chat in der App + `~/.hermes/cron/output/5013873c1e04/` |
| Log | `~/.hermes/logs/custom-nightly.log` |

### Ablauf und Guards

1. **Vorbedingungen** — Arbeitsbaum muss sauber sein, Branch muss `custom/no-nous` sein. Sonst
   Abbruch mit Meldung, ohne Änderung.
2. **Backend** — `hermes update --yes --no-gateway-restart` (der Neustart würde den Cron-Worker
   selbst abschießen; die App übernimmt ihn beim nächsten Start).
3. **Rebase** — nur *vorwärts*: die Basis steht in `refs/custom-base`. Ist der Install-Commit neuer,
   wird darauf rebased; ist er gleich, passiert nichts; ist er älter (Kanalwechsel nach unten), wird
   gemeldet statt angewandt. Bei Konflikten: `git rebase --abort`, alter Stand bleibt installiert.
4. **Typecheck** — rotes `tsc` verwirft den Rebase (`reset --hard` auf den Stand davor), damit keine
   kaputte UI gebaut wird.
5. **Build** — `scripts/build-custom-mac.sh`. Ohne Codeänderung wird nicht gebaut, sonst würde die
   App jeden Abend grundlos neu starten.
6. **App** — nach dem Build wird sie 20 s später neu gestartet (der Build beendet sie). Die
   Verzögerung stellt sicher, dass der Bericht vorher rausgeht.

Vor jedem Rebase wird ein Tag `backup/nightly-<stamp>` gesetzt; `refs/custom-base` ist die Wahrheit
für die Paarung. Beides plus das Log sind der Rückweg, wenn ein Lauf schiefgeht.

### Bedienung

```sh
hermes cron list                      # Status, nächster Lauf
hermes cron run 5013873c1e04          # sofort ausführen (auch zum Testen)
hermes cron pause  5013873c1e04       # aussetzen
hermes cron resume 5013873c1e04       # wieder scharf machen
./scripts/custom-nightly.sh --dry-run # gefahrlos prüfen: nur Bericht, keine Änderung
./scripts/custom-nightly.sh --no-build # Backend + Rebase ohne Build
```

Der Lauf beendet die laufende App und startet sie neu — nachts stört das nicht. Schläft der Mac um
03:00, holt die Routine den Lauf beim Aufwachen nach (Standard `cron.catch_up_missed: true`, Fenster
zwei Stunden): dann schließt sich die App kurz nach dem Aufklappen und kommt 20 s später neu hoch.
Wer das nicht will, pausiert den Job oder verschiebt ihn:
`hermes cron edit 5013873c1e04 --schedule "0 5 * * *"`.

Die Lieferung geht in den Bot-Chat, damit du den Bericht in der App siehst; der Bot antwortet
darauf. Soll der Lauf still sein: `hermes cron edit 5013873c1e04 --deliver local` (dann bleibt nur
Log, Ausgabedatei und die macOS-Benachrichtigung des Skripts).

## Rollback

```sh
cd ~/hermes-custom
git log --oneline -5            # letzten guten Commit wählen
git reset --hard <commit>
./scripts/build-custom-mac.sh   # baut und installiert diesen Stand
```

Komplett entfernen:

```sh
rm -rf "/Applications/Hermes Custom.app"
rm -rf ~/Library/Application\ Support/HermesCustom
```

## Update-Schutz (warum hier kein Update-Knopf mehr ist)

Der Build darf sich nicht selbst aktualisieren. Grund: ein Update aus dem Quellbaum führt
`hermes update` aus und **ersetzt danach das Bundle, aus dem die App gestartet wurde** — bei einem
privaten Build also `/Applications/Hermes Custom.app` durch die offizielle App. Der fehlende
Release-Feed (`channel: null`) half nicht, weil dieser Pfad gar keinen Feed liest.

Deshalb an drei Stellen zu:

| Ort | Wirkung |
|---|---|
| `apps/desktop/src/lib/build-flags.ts` | `SELF_UPDATES_DISABLED = true` |
| `apps/desktop/src/store/updates.ts` | `checkUpdates`, `checkBackendUpdates`, `startActiveUpdate` kehren sofort zurück |
| `apps/desktop/electron/updater/self-update-guard.ts` | `hermes:updates:apply` verweigert jede appId außer `com.nousresearch.hermes` |
| `apps/desktop/src/app/settings/about-settings.tsx` | Update-Karten und Kanal-Zeilen werden nicht gerendert |

Sichtbar bleibt nur die Zeile „Official Hermes" (`lib/upstream-release.ts`): sie meldet, dass
upstream weiter ist, und installiert nichts. Wer den Schutz aufheben will, muss ihn bewusst
entfernen — und weiß dann, was passiert.

## Troubleshooting

**„another Hermes Desktop instance holds the single-instance lock"**
Es läuft noch eine Instanz mit demselben userData — die offizielle App beenden oder den Build aus
`release/` statt aus `/Applications` starten.

**macOS sagt „beschädigt" oder startet nicht**
Das Skript entfernt Quarantäne und signiert ad-hoc neu. Manuell:
`xattr -dr com.apple.quarantine "/Applications/Hermes Custom.app"` und
`codesign --force --deep --sign - "/Applications/Hermes Custom.app"`.

**`Set HERMES_PYTHON to the prepared build interpreter`**
Der Paketierer braucht einen Python ≥ 3.11. Das Skript nimmt automatisch den Interpreter aus
`~/.hermes/tools/python-*`; ohne Hermes-Installation muss `HERMES_PYTHON` gesetzt werden.

**UI wirkt veraltet gegenüber dem Backend**
Der Fork ist auf einem älteren Commit als das Backend. Rebase auf den Install-Commit und neu bauen.

**Commit scheitert am lefthook-Lint**
Unbenutzte Importe nach dem Entfernen von Code: `cd apps/desktop && pnpm exec oxlint --fix src`.

**DMG statt .app**
`pnpm run dist:mac` braucht `dmgbuild` (Python) und ist für den Eigengebrauch unnötig — das Skript
baut direkt die `.app`.

## Was der Fork bewusst nicht kann

- sich selbst aktualisieren (kein Feed) — er meldet nur, dass Upstream weiter ist
- Nous-Abo, Hermes Cloud, Portal-Anmeldung
- den Nous-Provider im Model-Picker ausblenden: der kommt aus dem Backend-Katalog, nicht aus der
  Desktop-Oberfläche
