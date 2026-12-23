# lantern-ui — contributor and agent guide

LanternUI is a Phoenix LiveView component library (HEEx components, server-rendered
SVG charts, small JS hooks). It is published to Hex as `lantern_ui`. Consumers read
`llms.txt` / `priv/AGENTS.md`; this file is for people and agents working **on** the
library.

## Layout

- `lib/lantern_ui/components/*.ex` — one module per component. `lib/lantern_ui.ex` is the registry (`use LanternUI`).
- `assets/js/lantern_ui_hooks.js` — hooks. `assets/js/zag/*` and `assets/js/hooks/*` load when a page first needs them. `priv/static/` holds the **committed** bundles; rebuild with `npm run build` and commit them.
- `priv/static/lantern_ui.css`, `lantern_ui_theme.css` — all styling (`lui-*` classes, `--lantern-*` tokens).
- `docs/` — recipes, behaviours, scale. `skills/` — agent skills for consumers. `eval/` — the AI-reliability eval harness.
- `test/` — ExUnit; `test/js/` — jsdom hook tests (`npm test`).

## Commands

```bash
mix deps.get && npm ci
mix test                              # ExUnit
npm test                              # JS hook tests
mix format --check-formatted          # CI runs Elixir 1.20 / OTP 28; before 1.19 HEEx is formatted differently
mix lantern.lint                      # banned patterns / unknown components
mix lantern.llms --check              # llms.txt must be regenerated when component docs change
npm run build                         # rebuild committed bundles
rubric/grade.sh button                # grade one component; the other checks are in rubric/README.md
# floating-panel matrix (needs Chrome + puppeteer-core): see header of test/qa/run.mjs
# MIX_ENV=test PORT=4013 mix run test/qa/server.exs & ; BASE=http://127.0.0.1:4013 node test/qa/run.mjs
# chart interaction matrix (Brave + puppeteer-core installed outside the repo):
# MIX_ENV=test PORT=4013 mix run --no-halt test/qa/server.exs
BASE=http://127.0.0.1:4013 PUPPETEER_CORE=/tmp/lantern-chart-qa/node_modules/puppeteer-core CHROME_PATH="/Applications/Brave Browser.app/Contents/MacOS/Brave Browser" node test/qa/run.mjs --charts
# control consistency kitchen sink (Brave + puppeteer-core installed outside the repo):
# MIX_ENV=test PORT=4013 mix run --no-halt test/qa/server.exs
# git show origin/main:priv/static/lantern_ui.css > /tmp/lantern-ui-pre-scale.css
BASE=http://127.0.0.1:4013 CHROME_PATH="/Applications/Brave Browser.app/Contents/MacOS/Brave Browser" QA_BASELINE_CSS=/tmp/lantern-ui-pre-scale.css node test/qa/run.mjs --consistency --consistency-legacy
```

## Rules

- Public attrs and slots are API. Before 1.0 they may go without a deprecation step: Phoenix warns about an unknown one at compile time. Each removal and rename needs a line in `docs/UPGRADING.md` that says what to write instead, and one in `CHANGELOG.md`.
- In a widget that Lantern draws itself, a value that changes on the server always wins; until then, what the person did stays. No `controlled` attr for that. Native fields work as in HTML.
- Style with `lui-*` classes and `--lantern-*` tokens. No hardcoded colours, no arbitrary pixel values.
- Grouped lists / group headers are banned. Lists are flat: a status column on each row, filter chips with counts.
- Hooks must be safe to destroy at any time (`destroyed()` runs on every LiveView redirect, even if `mounted()` returned early).
- Server-rendered `hidden` / `aria-*` state must be owned by exactly one side (server or hook); test visibility, not only internal state.
- Every behaviour change needs a test; UI changes need a screenshot.
- Keep it small: reuse before adding, delete before extending.

## Releasing

Version in `mix.exs`, dated section in `CHANGELOG.md`, then the maintainer runs `mix hex.publish` and tags `vX.Y.Z`. Agents prepare the release PR but never publish.
