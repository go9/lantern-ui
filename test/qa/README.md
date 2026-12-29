# Browser QA

The control sizing consistency kitchen sink runs in headless Chrome/Brave with `puppeteer-core`:

```sh
MIX_ENV=test PORT=4013 mix run --no-halt test/qa/server.exs &
BASE=http://127.0.0.1:4013 CHROME_PATH=/path/to/chrome node test/qa/run.mjs --consistency
```

The gate checks standard sizing, mixed toolbar heights (the Filters trigger is the sm exception in the md chrome row), horizontal overflow, and clipped control labels/icons at 1440px and 390px in light and dark themes. CI also runs the shell matrix, which checks the legacy control token against a consumer override and verifies it does not break strip/sidebar row alignment.

Set `QA_REPORT_DIR` to save screenshots and JSON measurements. Mutation evidence is recorded in [control-scale-mutation.md](evidence/control-scale-mutation.md).

`run.mjs` without an option (every floating panel in every layout), `patch.mjs`, `rubric/axe_all.mjs` and `rubric/phone_all.mjs` run in WebKit and Firefox too, with the versions that `playwright-core` in `package.json` pins:

```sh
npx playwright-core install webkit firefox
BROWSER=webkit BASE=http://127.0.0.1:4013 node test/qa/run.mjs
BROWSER=firefox node rubric/phone_all.mjs http://localhost:4071
```

`phone_all.mjs` opens every page of the demo at 390px with touch: nothing wider than the screen or cut off, every control within reach of a finger, every opener opens on a tap. WebKit on a computer is not an iPhone: the bars of Safari, the keyboard on the screen, its zoom into small fields, momentum scrolling and VoiceOver need a real one.

`foundation.mjs` covers what the hooks share: patches against open panels and focus, controlled values, Escape order, OS dark. Add a name to run part of it (`node test/qa/foundation.mjs Escape`).

`patch.mjs` opens each component on `/patch`, then sends a server patch and drops the socket, and checks that each is still open, keeps its selection and has focus where it was. It does the patch again with components that came while LiveView had their parent locked (`late`). `QA_WORKERS=1` uses one browser instead of three. Known failures are in `test/known_failures/patch.txt`.

`forms.mjs` takes the same steps on `/forms` and on `/forms?plain`, which has plain HTML fields in the same forms, and checks that both show, post and focus the same after every step: edits, patches, reset, a dropped socket, and rows without ids.
`prompt_bar.mjs` writes in the prompt bar on `/prompt_bar` during slow answers, uploads and lost connections, and checks that no message is lost or sent twice.
`table_parts.mjs` measures the rows, columns, picker and phone view of a `data_table` on `/table_parts`.
`page_parts.mjs` opens the forms, the question and the secret in the page on `/page_parts`, checks where the focus goes, and measures the settings table, steps, meter and list of a select at 1440 and 390px.
`time_parts.mjs` drags over the `time_strip` on `/time_parts`, presses and tabs through its steps, and measures the bars of `log_line`, `meter` and the legend of `gantt` at 1440 and 390px.
`work_parts.mjs` settles, opens and folds rows of `gantt` on `/work_parts`, checks where the focus goes, filters with a `stat_grid` strip, and measures both and the select for the range at 1440 and 390px.
`file_parts.mjs` uploads files on `/file_parts`, stops one, and checks the row that arrives, the pictures of `radio`, the column names of `flow_canvas` and the size of `file_preview` at 1440 and 390px.
`ember.mjs` puts the preset `ember` on a part of a page, in and around light and dark, and measures the contrast of the tick and of a waiting step. It also checks which boxes a settings section keeps.
`focus.mjs` opens each dialog from a button and closes it on `/focus`, and checks where the focus is. The dialogs have a field with `autofocus`.
`navigation.mjs` measures the app shell on a phone (every control in the bar can be tapped at its centre), split panes and settings pages on `/navigation`. Set `QA_NAV_SHOTS` to save screenshots.

The floating-layer first-frame check samples every animation frame from first
visibility through 300ms later, measuring the positioner so popover fade+scale
does not count as a jump. It covers table Filters and View,
date range, the workspace switcher, and the action-bar More
menu at 1440px and 1100px:

```sh
MIX_ENV=test PORT=4020 mix run --no-halt test/qa/server.exs &
BASE=http://127.0.0.1:4020 CHROME_PATH="/Applications/Brave Browser.app/Contents/MacOS/Brave Browser" \
  QA_STABILITY_SHOTS=/tmp/lantern-position-stability node test/qa/position_stability.mjs
```
