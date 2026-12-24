# User Story: US-001 — Nous-Provider im Model-Picker ausblenden

**Status:** Geplant (nicht umgesetzt)
**Erstellt:** 2026-12-24
**Betrifft:** Hermes Custom (privater Desktop-Build, Branch `custom/no-nous`)

Als Betreiber meines privaten Hermes-Custom-Builds
möchte ich den Nous-Provider nicht im Model-Picker angeboten bekommen,
damit ich ausschließlich die Provider sehe, die ich tatsächlich nutze (OpenRouter), und nicht
versehentlich in einen Nous-Pfad abrutsche.

## Akzeptanzkriterien

- **Szenario: Picker öffnen**
  - **Gegeben sei** der Build läuft mit meinem eigenen Provider-Setup
  - **Wenn** ich den Model-Picker öffne
  - **Dann** enthält die Provider-Liste keinen Eintrag „Nous Portal"/„Nous"
  - **Und** alle anderen Provider erscheinen unverändert in gewohnter Reihenfolge

- **Szenario: Suche im Picker**
  - **Gegeben sei** der Picker ist offen
  - **Wenn** ich „nous" oder „portal" in die Suche tippe
  - **Dann** erscheinen keine Nous-Modelle
  - **Und** die Suche meldet keinen Fehler, sondern ein leeres Ergebnis

- **Szenario: Settings-Modellliste**
  - **Gegeben sei** ich öffne Settings ▸ Model
  - **Wenn** die Provider-Liste aufgebaut wird
  - **Dann** fehlt Nous auch dort
  - **Und** mein aktives Modell bleibt unverändert ausgewählt

- **Szenario: Bestehende Session**
  - **Gegeben sei** eine Session läuft bereits auf einem Modell eines anderen Providers
  - **Wenn** ich den Picker öffne und wieder schließe
  - **Dann** bleibt die Session auf ihrem Modell
  - **Und** es entsteht keine Fehlermeldung über einen unbekannten Provider

## Fachliche Regeln

- **R1 — Ausblenden ist nicht Entfernen.** Backend und CLI kennen den Provider weiterhin; die
  Oberfläche bietet ihn nur nicht mehr an. Nichts wird gelöscht, nichts migriert.
- **R2 — Die Änderung gehört in den Fork.** Nur dort überlebt sie `hermes update`. Ein Patch am
  Install-Baum (`~/.hermes/hermes-agent`) wird beim nächsten Update überschrieben.
- **R3 — Es gibt keinen Schalter dafür.** Weder `providers.*` noch `disabled_providers`/
  `hidden_providers` existieren; das ist geprüft, nicht vermutet.
- **R4 — OpenRouter bleibt unberührt.** Filter greift ausschließlich auf den Nous-Eintrag.

## Nicht Teil dieser Story

- Nous aus dem Backend-Katalog entfernen (`hermes_cli/providers.py`)
- Nous-Credentials, Sessions oder Config-Werte aufräumen
- Andere Provider ausblenden (z. B. leere/unbenutzte)
- Eine allgemeine „Provider ausblenden"-Einstellung für Nutzer

## Technische Hinweise (für die Umsetzung)

Der Picker bekommt seine Provider an einer Stelle: `usePickerUsage(modelOptions.data?.providers, …)`
in `apps/desktop/src/app/shell/model-catalog-menu.tsx` (Zeile ~415). Dort `slug !== 'nous'` filtern.
Zweite Fläche: die Modellliste unter `apps/desktop/src/app/settings/model-settings*.tsx`.

Dazu ein Test, der prüft, dass ein Nous-Provider im Payload nicht gerendert wird und die übrigen
Provider vollständig bleiben. Danach `npx tsc --build tsconfig.json`, die betroffenen Suiten und
`./scripts/build-custom-mac.sh`.

Bewusst offen gelassen: ob der Filter auch die Favoriten/zuletzt genutzten Modelle bereinigt, falls
dort je ein Nous-Modell gespeichert wurde (bisher nie genutzt, daher nicht nötig).
