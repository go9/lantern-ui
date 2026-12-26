# lantern-ui — contributor and agent guide

LanternUI is a Phoenix LiveView component library (HEEx components, server-rendered
SVG charts, small JS hooks). It is published to Hex as `lantern_ui`. Consumers read
`llms.txt` / `priv/AGENTS.md`; this file is for people and agents working **on** the
library.

## Layout

- `lib/lantern_ui/components/*.ex` — one module per component. `lib/lantern_ui.ex` is the registry (`use LanternUI`).
- `assets/js/lantern_ui_hooks.js` — hooks. `assets/js/zag/*` and `assets/js/hooks/*` load when a page first needs them. `priv/static/` holds the **committed** bundles; rebuild with `npm run build` and commit them.
- `assets/css/lantern_ui.css`, `lantern_ui_theme.css` — all styling (`lui-*` classes, `--lantern-*` tokens). `npm run build` makes the shipped files in `priv/static/`, minified; never edit those. The Tailwind and preset files are only in `priv/static/`.
- `lib/lantern_ui/agent/*.ex` and `assets/agent/` — `LanternUI.Agent`, an optional part with its own registry (`lib/lantern_ui/agent.ex`) and bundles. Read `assets/agent/README.md` first.
- `docs/` — recipes, behaviours, scale. `skills/lantern-page` — how an app builds a page; `mix lantern.install_skills` copies it there, and `llms.txt` starts with its `references/pages.md`. `priv/templates/` — the pages of `mix lantern.gen.page`. `eval/` — the AI-reliability eval harness.
- `test/` — ExUnit; `test/js/` — jsdom hook tests (`npm test`).

## Commands

```bash
mix deps.get && npm ci
mix test                              # ExUnit
npm test                              # JS hook tests
mix format --check-formatted          # CI runs Elixir 1.20 / OTP 28; before 1.19 HEEx is formatted differently
mix lantern.lint                      # banned patterns / unknown components / how a page is put together
mix lantern.llms --check              # llms.txt must be regenerated when component docs or the lantern-page skill change
MIX_ENV=test mix run -e "LanternUI.Words.write()"  # priv/gettext/lantern_ui.pot, when a text in `Shared.translate` changes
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
- In a widget that Lantern draws itself, a value that changes on the server always wins; until then, what the person did stays. No `controlled` attr for that.
- A native form field behaves like a plain HTML field in LiveView, no better and no worse. No hook holds its value. `test/qa/forms.mjs` compares the two.
- An `id` is the caller's, else the form field's, else a generated one (`Shared.put_id`). Never build it from `name`: two controls may share one.
- An optional attr that is `nil` means its default.
- One name for one thing. `test/lantern_ui/names_test.exs` keeps the old names out:

  | Name | What it is |
  |---|---|
  | `description` | A line under a title or a label, or a few words at the end of an option |
  | `help_text` | A line under a control. An error takes its place |
  | `hint` | An explanation behind an "i" |
  | `sublabel` | Quiet text beside a label |
  | `flush` | No frame: no border and no fill of its own. For `card`, no padding around the body |
  | `open`, `open_ids` | What shows its content, never `expanded` or `collapsed`. Two are not about that: `collapsed` of `app_shell` (the rail stays) and `expanded` of `data_table` (the whole window) |
  | `<name>_label` | The text of a button, such as `submit_label` |
  | `:actions` | A slot for controls. `:action` only where each entry is one control with its own attributes, like `:col` |
  | `empty` | What shows when there is nothing: a text, or a slot |
  | `no_results_text` | What shows when a search finds nothing. Without it: `No results` |
  | `errors`, `error` | The list of messages of a form field; one sentence from the app |

- Style with `lui-*` classes and `--lantern-*` tokens. No hardcoded colours, no arbitrary pixel values.
- The guidance for apps gives one answer to each question. These three are the same words in the skill, `priv/AGENTS.md` and `docs/recipes.md`, and a test compares them:
  - The title of a page is in its header, once: `title` of `page_shell`. Nothing in the body repeats it.
  - A list is flat: status is a column and a filter, never a heading above rows. Only rows that the reader pinned get a band, with `group` of `data_table`.
  - Tabs switch between views of one thing, and the address holds the open tab. Different things are different pages. What fits on one page has no tabs.
- When a page that follows the guidance is not good, fix the guidance or the component, not the page.
- Hooks must be safe to destroy at any time (`destroyed()` runs on every LiveView redirect, even if `mounted()` returned early).
- Server-rendered `hidden` / `aria-*` state must be owned by exactly one side (server or hook); test visibility, not only internal state.
- Every behaviour change needs a test; UI changes need a screenshot.
- Keep it small: reuse before adding, delete before extending.

## Releasing

Version in `mix.exs`, dated section in `CHANGELOG.md`, then the maintainer runs `mix hex.publish` and tags `vX.Y.Z`. Agents prepare the release PR but never publish.
