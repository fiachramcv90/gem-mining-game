# gem-mining-game

Gem Miner — a Motherload-style gem-digging game for the web (Godot 4.3+,
single-threaded HTML5, installable PWA).

- **`game/`** — the real game (vertical slice in progress). Deployed at the
  root of the Pages site.
- **`wayfinder/`** — the completed planning map; the binding spec is
  [`wayfinder/assets/0014-final-spec.md`](wayfinder/assets/0014-final-spec.md).
- **`CONTEXT.md`** — the domain glossary (ubiquitous language).
- **`prototype/`** — throwaway 0004 dig-feel prototype (served at
  `/prototype/`); the reference implementation the game's controls were
  ported from.
- **`economy-sim/`** — the throwaway 0006 economy simulation
  (`node economy-sim/run.js`).
- **`tools/capture/`** — renders the game headlessly and saves a screenshot
  tour (`tools/capture/capture.sh`); CI uploads it as the `screenshots`
  artifact on every push.

CI (`.github/workflows/deploy-prototype.yml`) builds all web exports on every
push to `main` or a `claude/**` branch, gates on a headless run (script errors
fail the build) and the unit tests (`game/tests/`), captures screenshots, and
deploys to GitHub Pages from `main`.
