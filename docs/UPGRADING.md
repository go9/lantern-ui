# Upgrade guide

## 0.13 (unreleased)

Needs `phoenix_live_view` 1.1.18 or later. Before that, a change on the server opened again what people had closed.

The compiler warns about each removed attribute or slot, and about a removed value when you
write it as a plain string. What still works until 1.0 warns too.

An optional attribute that is `nil` has its default. The words that Lantern writes itself, such as
"Close", can be translated: see "Other languages" in the `LanternUI` module.

On Hex, 0.13.0 follows 0.10.0: 0.10.1, 0.11 and 0.12 were never published. From 0.10.0, read their
sections below too; some of what they add is gone again (see "Parts that are gone").

### With Tailwind 3

Lantern's CSS is in the layer `components` now, and Tailwind 3 drops every class in that layer that it
does not find in your own files. Nearly all of Lantern would lose its style. Add one line:

```js
// assets/tailwind.config.js
module.exports = {
  safelist: [{ pattern: /^lui-/ }],
  // ...
}
```

Import `lantern_ui_theme.css` and `lantern_ui.css`: `lantern_ui_tailwind.css` is for Tailwind 4, which
needs no setting.

### One name for one thing

The names on the left are gone. This prints each place in your app that still uses one, with its
file and line:

```sh
mix compile --force 2>&1 | grep -E -A5 'undefined (attribute|slot)'
```

It cannot see attributes that you pass as a map, such as `{@attrs}`, or the `options` of a `select`. On the rows with "turns
around", also change the value: `x={true}` becomes `open={false}`, and `x={@y}` becomes
`open={!@y}`.

| Component | Before | Now |
|---|---|---|
| `alert`, `collapsible`, `data_table`, `list_row`, `nav_item`, `settings_page`, `stat_card` | `subtitle` | `description` |
| `:stat` of `data_table` and `stat_grid` | `subtitle` | `description` |
| `setting` | `help` | `description` |
| `search`, `diff_table` | `hint` | `description` |
| `:field` of `credential_setup`, `:option` of `automation_sentence` | `hint` | `description` |
| `options` of `select` | `%{hint: "…"}` | `%{description: "…"}` |
| `agent_ask` | `help` | `help_text` |
| `accordion_item`, `nav_item`, `navlink` | `expanded` | `open` |
| `tree` | `expanded_ids` | `open_ids` |
| `board_column` | `collapsed` | `open`, **turns around** |
| `code_block` | `folded` | `open`, **turns around** |
| `agent_ask`, `approval_card`, `credential_setup` | `submit` | `submit_label` |
| `select` | `search_no_results_text` | `no_results_text` |
| `search` | `empty` | `no_results_text` |
| `time_series_chart`, `area_chart`, `line_chart` | `empty_message` | `empty` |
| `media_tile` | `empty_text` | `empty` |
| `autocomplete` | `<:empty_state>` | `<:empty>` |
| `agent_ask`, `alert_dialog`, `danger_zone_item`, `drop_zone`, `empty_state`, `list_row` | `<:action>` | `<:actions>` |

### Parts that are gone

No app we know of used these, and something else in Lantern does the same. Each one leaves a
smaller library to learn and to download.

| Before | Now |
|---|---|
| `<.evidence_badge kind="ci">` | `<.badge size="sm" color="success">Checked by CI</.badge>` |
| `<.provenance_badge state="inherited" source="Production">` | `<.badge size="sm">Inherited from Production</.badge>`, and your own button next to it |
| `<.cite_chip number={1} label="…" active={@open?}>` | `<.button size="xs" label="…" pressed={@open?}>`, or the citations of an agent's answer |
| `<.stage_strip stages={…}>` | `<.badge>` with the name of the current stage; `<.progress value={3} max={6} label="Decided">` for how far it is; `<.timeline>` for every step |
| `<.status_trail status="in_progress" step="Test">` | `<.timeline>` with one `timeline_item` per step |
| `<.step_glyph step="review" state="done">` | `<.status_glyph status="done" /> Review` |
| `<.agent_rail agents={…}>` | `<.avatar>` with `<.badge>` or `<.status_glyph>` next to it, in your own layout |
| `<.decision_row>` | `<.card>` with a form: `<.input type="radio">` for the options and a `<.button>` |
| `<.passage>` | your own element around the text, with a `<.button size="xs">` for the comments |
| `<.cockpit_dock>` | `<.side_panel>` with `<.tabs>` or a `<.list_row>` list in it |
| `<.scroll_area label="Log">` | `<div role="region" aria-label="Log" tabindex="0" style="overflow: auto">`; leave the first three out when the content itself takes the focus |
| `<.topology_svg>` | `<.flow_canvas>`. Its `edges` take `source` and `target`, `on_select` sends `id`, and a node's state goes in the `:node` slot |
| `<.matrix_table>`, `<.matrix_row>`, `<.matrix_cell>` | `<.table>` with a `<.badge>` in each cell; an empty cell is a `<.button size="icon" variant="ghost" label="Add …">` |
| `<.funnel_line>` with `<:stage>` | `<.tabs_list variant="segmented">` with the count in each tab's text |
| `<.icon_button label="Filter" kbd="F">` | `<.button size="icon" variant="ghost" label="Filter" kbd="F">` |
| `<.segmented value={@scope} label="View">` with `<:segment value="all">` | `<.tabs_list variant="segmented" active_tab={@scope} aria-label="View">` with `<:tab name="all">`; the event has `"tab"` instead of `"segment"` |
| `<.progress_ring value={7} max={19}>` | `<.progress shape="ring" value={7} max={19}>` |
| `<.property_row label="Repo">` | `<.description_list layout="dense">` with `<:item label="Repo">` |
| `<.resource_list>` with `<.resource_list_item title="…">` | `<.list_row title="…">` for each one, in a `<.card flush>` |
| `<.date_range_popover preset="30D">` | `<.date_range_picker start_field={@form[:from]} end_field={@form[:to]}>`; for presets, your own buttons that set the two dates. `preset_range/2`, `comparison_range/2` and the other functions of the module are gone too |
| `<.navheading>Admin</.navheading>` in a `<.navlist>` | a second `<.navlist heading="Admin">` |
| `<.price_grid rows={…} columns={…}>` | your own `<table>` with a `<.price_cell>` in each `<td>`. If you wrote `lui-price-grid`, `lui-price-grid-scroll` or `lui-price-cell-compact` in your own markup, copy their rules from the old `lantern_ui.css` first |
| `LanternUI.Components.PriceGrid`, `only: [:price_grid, :price_cell_group]` | `LanternUI.Components.PriceCell`, `only: [:price_cell]` |
| `<.inspector>`, `<.inspector_section title="…">` | `<.side_panel id="…">`, `<.side_panel_section title="…">`; take the inspector out if it was already in a side panel |
| `<.side_panel_toggle panel_id="p" open={@open}>` and its `set_panel` event | `<.button size="icon" label="…" pressed={@open} aria-controls="p" phx-click="…">`, and `<.shortcut key="]" phx-click="…" />` for its key. To remember the choice in the browser, use [`data-lantern-persist`](behaviours.md) |
| `<.side_panel id="p">` starts closed | It starts open; `open={false}` hides it |
| `.lui-inspector-list`, `.lui-property-row`, `-label`, `-value` | `.lui-dl-dense` with `.lui-dl-row`, `-label`, `-value` |
| `<.run_glyph>`, `<.sync_glyph>`, `<.source_glyph>`, `<.state_glyph kind="…">` | `<.badge>` or `<.icon>` with the word next to it |
| `<.status_glyph status="selected_for_dev">` | `<.status_glyph status="todo">`, which looks the same |
| `LanternUI.Components.StateGlyph`, `only: [:state_glyph]`, `.lui-state-glyph` | `LanternUI.Components.StatusGlyph`, `only: [:status_glyph]`, `.lui-status-glyph` and `.lui-priority-glyph` |

### Pages, and what agents read

| Before | Now |
|---|---|
| `lantern_ui.install_skills` | `mix lantern.install_skills`. The old name works in 0.13 and warns, then it goes. It installs one skill, `lantern-page`, in `.claude/skills` and `.agents/skills`, and fails when your `AGENTS.md` or `CLAUDE.md` names a skill that is not there |
| the skills `phoenix-page-design` and `lantern-recipes` | `lantern-page`. Delete the two folders |
| the table of all components in `AGENTS.md` | `mix lantern.inventory` writes `COMPONENTS.md`: your own components, then those of Lantern |
| `docs/page-recipes.md`, and the dashboard, index, detail and settings blocks | `mix lantern.gen.page` writes these pages |
| `<.page_heading title="Orders">` | nothing: `title` of `page_shell` is the title. It still works and warns until 1.0 |
| `<.page_shell>` without `layout` has two rows, the trail and a floating row of actions | it has one solid row, with the trail on the left and the actions on the right (`layout="strip"`, which you can now leave out). Write `layout="stacked"` to keep the old header |
| `title` of `settings_page` | optional. Leave it out when `page_shell` has the same title |
| a `:tab` of `data_table` replaces every filter | it replaces the filters on the fields that the tabs use. The others stay, and the open tab has no chip that repeats it |
| an `action_bar` or `page_shell` with one action has a "…" menu | it has none; the action is always there |
| Lantern's CSS in no layer: a Tailwind class on a component often did nothing | it is in the layer `components`, and the class wins. So does every rule of yours that is in no layer, also `h1 { … }` or `button { … }`: put those in `@layer base`. Look for classes that did nothing until now |
| `on_change` of `select` sends `"id" => "role-select"` | it sends the id that you gave: `"role"`. `lantern:select:set-value` takes that one too |
| the "…" menu of an `action_bar` or `page_shell` repeats every action | it has only those without a button beside it, and it is gone when all have one |
| `<Layouts.flash_group>` for the notice about a lost connection | `toast_group` has it. Keep only one of the two |
| `<.toast_group>` without an `id` had `lantern-toasts` | it has a generated one, so two groups do not clash. Write `id="toasts"` in your layout: then toasts stay when the page connects again |
| `data-confirm` inside `alert_dialog confirm=` | `data-answer`. The old name opened the browser's own question on every click |
| `mix lantern.lint` | it also finds a title that is there twice, a card in a card, two solid buttons, a form without an `id`, and a click that only shows or hides something. `allow_rules` in `.lantern-lint.json` turns a rule off for a file |

### Badges, alerts, cards and the other basics

| Before | Now |
|---|---|
| `<.button phx-click="cancel">` in a form also submitted the form | it only runs its click: the `type` is `button`. Where it has to do both, write `type="submit"`. A `type` you write always wins |
| `<.stat_card tone="danger">`, `<:stat tone="danger">` | `color="danger"` |
| `<.stat_card href="/orders">` for a page of your app | `navigate="/orders"`. `href` still navigates and warns until 1.0; then it loads the page. With `download` or `target` it is a plain link already |
| `<.alert hide_close={false}>` | `<.alert closable>`. The old one still works and warns until 1.0 |
| `<.alert>` with `role="alert"` for every color | `role="alert"` only for `danger`, `role="status"` for the rest. Write `role="alert"` where another color has to interrupt |
| `<.loading variant="dots-bounce">`, `dots-fade`, `dots-scale` | `variant="dots"` |
| `<.kbd_group>` around single keys | `<.kbd keys={[:command, "K"]} />`; there is no `+` between keys |
| `<.kbd variant="solid">`, `variant="subtle"` | `variant="outline"`, or `ghost` inside another control |
| `<.kbd>` with the default size `sm` | The default is `md`, 22px high. Write `size="sm"` for the smaller one |

CSS and tests that look inside:

- `[data-tone]` on `.lui-alert` and `.lui-dt-stat` is `[data-color]`, `--lui-stat-tone-c` is `--lui-stat-c`, and `.lui-kbd-sep` is gone.
- An `alert` with `:actions` and no `title` is one line, with the buttons at its end.
- `promo` is violet (`--lantern-promo`) on badges, alerts and stat cards, unless you set `--lantern-accent-text`.

### Charts

`time_series_chart/1` draws every chart, with a new structure of its HTML and new class names inside it.
CSS and tests of an app that reach inside a chart have to follow.

| Before | Now |
|---|---|
| `<.area_chart>`, `<.line_chart>` | still work and warn: `<.time_series_chart type="area">`, `<.time_series_chart>` |
| `<.bar_chart>` | removed: `<.time_series_chart type="bar">`, with `on_select` instead of an `href` per bar |
| `<.chart_settings>`, and the card slots `tabs` and `settings_trigger` | removed: put your own controls in `<:actions>` |
| `empty` and `<:empty_action>` of `<.chart_card>` | removed: `empty` of the chart (a text), or `<.empty_state>` |
| `<:range_controls>` | still works and warns: `<:actions>` |
| `type={:bar}` and other atoms | still work, with a warning when you compile: `type="bar"` |
| `type={:grouped_bar}` | still works: `type="bar"` |
| `select_event`, `hover_event` | still work and warn: `on_select`, `on_hover` |
| `color` of `<.sparkline>` | still works and warns: `style="color: ..."`. For a gain or a loss: `style={if @up?, do: "color: var(--lantern-success)", else: "color: var(--lantern-danger)"}` |
| `width` of `<.time_series_chart>` | does nothing and warns: a chart fills its container, so give that a width |
| `y_min` of `<.time_series_chart>` | does nothing and warns: `baseline="auto"` fits the axis to the values |
| `legend` of `<.line_chart>` | does nothing and warns: two series have a legend, one has none |
| a `y` that is not a number, or an unknown `type`, is ignored | it raises and says which one. A `y` of nil is still a gap, and a point whose `x` is nil is still skipped |
| a missing `x` breaks the line | a `y` of nil does |
| an area is green when it rises and red when it falls | it has the color of its series, like the legend. Give the series `color: "var(--lantern-danger)"` for a loss |
| hooks `ChartHover`, `LineHover` | removed: `ChartInteraction` is the only one. It loads from `hooks/charts.js` when a page has a chart |

### Dates

| Before | Now |
|---|---|
| `display_format` on `date_picker`, `date_time_picker` and `date_range_picker` | `format="dd.mm.yyyy"`, or `config :lantern_ui, date_format: "dd.mm.yyyy 24h"` for the whole app |
| `time_format` on `date_time_picker` | `format="24h"` |
| `precision={:second}` and other atoms | still work, with a warning when you compile: `precision="second"` |
| `nullable` on `datetime_field` | Nothing. A field can always be cleared; `required` refuses an empty one |
| `navigation` on `date_range_picker` | Nothing. The calendar has lists of months and years |
| `placeholder` on `date_range_picker` | Nothing. The fields show their format |
| Slots `inner_prefix` and `inner_suffix` on the pickers | `datetime_field` with its `suffix` slot, or text in `label` or `help_text` |
| Slots `outer_prefix` and `outer_suffix` on the pickers | Your own markup before and after the picker |

`date_range_picker` has one calendar for both days, and one button. Without an `id` its root gets
one made from the start field.

### Popups and menus

| Before | Now |
|---|---|
| `<.modal>` is as wide as its content, up to 28rem | always 32rem, or the width of a smaller screen. `size="sm"` makes it 28rem |
| `LanternUI.open_dialog`, `close_dialog` | still work: `LanternUI.open`, `LanternUI.close`, because they also open a popover, a select and an editable |
| `on_open` on `modal`, `sheet` | Put it in the button: `phx-click={LanternUI.open(JS.push("load"), "edit")}` |
| `close_on_esc` on `modal`, `alert_dialog`, `sheet` | `prevent_closing` on `modal` and `sheet`, when Escape may not close it |
| `container_class`, `backdrop_class` on `modal`, `alert_dialog`, `sheet` | CSS on `.lui-modal`, `.lui-modal-backdrop`, `.lui-sheet`, `.lui-sheet-backdrop` |
| `controlled`, `on_change`, `on_change_client` on `modal` | `open` and `on_close`. `on_change` took the name of an event; `on_close` takes a `JS` command, `on_close={JS.push("closed")}`, here and in the rows below. It runs on closing only |
| `initial_focus` on `modal` | `autofocus` on the element |
| `aria_describedby` on `modal` | `aria-describedby` |
| `on_change_client` on `sheet`, `popover` | `on_close` |
| `open_on_hover`, `open_on_focus` on `popover` | `tooltip` |
| `target` on `popover` | Nothing: it had no effect |
| `controlled`, `open`, `on_change`, `on_change_client` on `tooltip` | `popover`, when the server has to open it |
| `arrow` on `tooltip` | Nothing: there is no arrow |
| `controlled`, `open`, `on_change`, `on_change_client` on `dropdown`, `menu` | `popover` with `open` and `on_close` |
| `container_class` on `dropdown`, `menu` | `class` on an element around it |
| `open_on_hover`, `hover_open_delay`, `hover_close_delay` on `dropdown` | Nothing: a click opens it |
| `trigger_class` on `menubar_menu` | CSS on `.lui-menubar-trigger` |
| `animation`, `animation_enter`, `animation_leave` on `modal`, `sheet`, `dropdown` | Nothing: they had no effect |
| `menu` | still works and warns: `dropdown`. It takes the same items; what was in `:trigger` goes in a `button` in `:toggle` |
| `aria_label`, `aria_labelledby` on `modal` | still works and warns: `aria-label`, `aria-labelledby`, or `title` |
| `toggle_class` on `dropdown` | still works and warns: a `button` in `:toggle` |
| `controlled` on `popover` and `sheet` | still works and warns: `open` alone does it |
| `on_change` on `popover` and `sheet` | still works and warns: `on_close` |

What changed without a new attribute:

- `open` on `modal`, `sheet` and `popover` follows the server when it changes. Until then, what the
  person did stays. When people can close it, set `on_close`, so your assign can follow.
- `LanternUI.close` also closes a popover. It replaces the event `lantern:popover:set-open`.
- Selectors: `.lui-menu-panel` and `.lui-menu-item` are `.lui-dropdown-menu` and
  `.lui-dropdown-item`, `.lui-menu` is `.lui-dropdown`, and the menu's `<id>-trigger` and
  `<id>-menu` are `#<id> [data-part=trigger]` and `#<id> [data-part=content]`.
- The hook `LanternMenu` is gone. A list of hooks written by hand can lose it.
- A popover is at most 24rem wide. For a wider one set `max-width` in your own CSS.
- A sheet at the side is at most 85% of the screen wide, so the page stays visible on a phone.
- The button in the `:toggle` slot of a dropdown, or in a popover, never submits the form around it.

### `data_table` and `table`

| Before | Now |
|---|---|
| `:view` slot, `saved_view_event`, `saved_views_label`, `active_saved_view`, `save_view_label`, `load_view_label` | Links or a menu of your own in `:toolbar` |
| `view_label`, `display_event` | `column_settings` for columns, `density` for the row height |
| `hidden_columns` | Leave the `:col` out |
| The hidden columns that a browser had saved | Nothing: people hide them once more |
| `available_views` | `views` |
| `info_modal_id` | A button in `:header_action` |
| `apply_label`, `reset_label`, `clear_filters_label`, `expand_label`, `expanded_label`, `expand_aria_label`, `expanded_aria_label` | `config :lantern_ui, gettext: MyAppWeb.Gettext` |
| `bordered` | `flush` for a table without a border |
| `DataTable.sort_direction/2` | Your own `aria-sort`, in a table of your own |
| The content of `table_placeholder_row` | `label`, `icon` and `kbd` |

Three defaults changed:

- In a frame below 34rem the cells of a row stand below each other instead of scrolling sideways,
  `table` too. Give a number a `label`, mark the buttons with `actions`, and leave out what a phone
  does not need with `hide_below="sm"`. `narrow="scroll"` keeps the columns of a `table`; a
  `data_table` with `hide_below` or `:stacked` stays as it was.
- The button for columns is off. `column_settings` turns it on.
- Checkboxes show when there is a `:bulk_action`. `show_checkboxes` turns them
  on without one, and `show_checkboxes={false}` can go.

What works differently:

- `pagination={nil}` shows the pages; write `pagination={false}` to hide them.
- Cards of the `row` layout and lines of a list have checkboxes too, and a card
  follows `row_navigate`, `row_patch` and `row_click`.
- The bar with the bulk actions is under the rows and stays in view. It is gone
  while no row matches the filters.
- The header of the table stays in view too. Directly in a shell it stops under the
  bars of the page. Deeper in it, set `--lui-table-top` to their height.
- The selection events have the id of the table as `table`. A Shift-click
  sends one `toggle_select` for each row that changes, so a handler stays as it is.
- The search box shows the filter with its field and `search_op` only. Write the
  operator in a link of your own: `filters[0][op]=ilike`.
- A `:tab` is the current one only when the operators match too.

`kbd` on a placeholder row shows the key and no longer binds it, because it also
fired while people typed in a field. Bind the key with `phx-window-keydown` in
your own view.

Selectors: `.lui-dt-card-selected` is `.lui-dt-card.lui-row-selected`,
`.lui-dt-card-check` is `.lui-dt-check`, `.lui-dt-expand` is `[data-part=expand]`, `.lui-dt-applyfilters` is
`[data-part=apply-filters]`, `tr[data-placeholder]` is `tr.lui-tr-placeholder`,
and the panel `<id>-display` (`.lui-dt-displaypanel`) is `<id>-columns`.

### Form fields

Every one of them behaves like the plain HTML field in LiveView now: `phx-change` on the form carries
an edit to the server, the focused field keeps what is typed, and a patch writes the server's value.
A field in a form that does not store its edits can lose them on the next patch, as in HTML.

| Before | Now |
|---|---|
| `controlled` on `switch`, `radio` and `slider` | Nothing: the server's value always arrives |
| `on_change` and `on_change_client` on the same three | `phx-change` on the form, with the form's params. Or `phx-click` on a switch without a form: the event has no `checked` and no `id`. It has `value` when the switch is turned on and none when it is turned off, so read `Map.has_key?(params, "value")`, and add `phx-value-id` if you need an id |
| The events `lantern:switch:set-checked`, `lantern:radio:set-value` and `lantern:slider:set-value` | Assign the new `checked` or `value` |
| The hooks `LanternSwitch` and `LanternRadio` | Nothing: remove them from a list of hooks written by hand |
| `<.input type="switch">`, `type="radio"`, `type="slider"` | `<.switch>`, `<.radio>`, `<.slider>`. These rendered a text box; now they raise |

What works differently:

- A checkbox whose name ends in `[]` posts its value when it is ticked and nothing when it is not.
  Before, it also posted `"false"`. Drop the code that filtered those out, and add
  `<input type="hidden" name="tags[]" value="">` so that the last one can be unticked.
- `<.input type="checkbox" name="ids[]" value={42}>` posts 42, as in HTML. Use `checked` to tick it.
- `color_input` posts its text as it is: `""` with no value, not `"#000000"`. Validate it on the server.
- Without an `id` or a `field`, a money input, slider or switch gets a generated id, and a radio group
  none. Before, the id came from the `name`. Give an `id` where a test or a script looks for one.
- `slider` is one range input, which is `#id` and posts the value. It sends `phx-change` during a drag;
  add `phx-debounce` if that is too often.
- `moneyEdit` is no longer exported by `lantern_ui_hooks.js`.
- Each error of a field has its own id: `<id>-error`, then `<id>-error-2`.

Selectors: `data-zag`, `data-part` and `data-scope` on switch, radio and slider are gone, and so are
`lui-switch-row`, `lui-radio-legend`, `lui-slider-track`, `lui-slider-range`, `lui-slider-thumb`,
`lui-checkbox-desc`, `lui-radio-desc` and `lui-form-group-desc`. The last three are `lui-description`.

### `select`, `autocomplete` and `command`

| Before | Now |
|---|---|
| `controlled` on `select` | still works and warns: leave it out |
| `max` on `select` | Check the count in your changeset, and show the error |
| `animation`, `animation_enter`, `animation_leave` on `autocomplete` | Nothing: they had no effect |
| `open_on_focus` on `autocomplete` | Nothing: a click or an arrow key opens the list |
| `search_mode` on `autocomplete` | `on_search`, and match on the server |
| Slots `:header` and `:footer` of `autocomplete` | `description` or `help_text`; `<:empty>` when nothing matches |
| Slots `:outer_prefix` and `:outer_suffix` of `autocomplete` | Your own markup before and after it |
| `class` on a slot of `autocomplete` | `class` on your own element inside the slot |
| `list_class` on `command` | `class` on the panel |
| `search_on_open` on `command` | Nothing: opening sends `on_search` with an empty query |
| `<.command_shortcut>`, which did not compile | The `:shortcut` slot of an item, or `<.kbd>` |

What works differently:

- A `value` that changes on the server always wins; until then the pick stays. To take a pick back
  while your `value` stays the same, push the old one:
  `push_event(socket, "lantern:select:set-value", %{id: "role", value: ["member"]})`.
- An id is never made from `name`. Without an `id` or a `field` it is a generated one. Give an `id`
  where code, a test or `lantern:select:set-value` names the element: the button is `<id>`, the
  hook's element `<id>-select`.
- `command` with `on_search={nil}` filters its own items while people type. It showed all of them.
  `on_select` and `hotkey` also take `nil` as "none".
- The first item of a `command` is marked as soon as it opens, and Enter runs it.
- A `select` with several choices shows their names, and "3 selected" only when they do not fit.
- Tab in an open `select` takes the marked option along.
- After a search the first result is marked, and Enter takes it. Where a handler replies first and
  sends its results later, an old result is not marked, unless none came in 2 seconds.

Selectors: an option of `autocomplete` and of a searchable `select` has `data-part="item"`, no longer
`data-part="option"`.

### Lists, logs and progress

| Before | Now |
|---|---|
| `completed`, `scope` on `progress` | `value`, `max` |
| `label_position` on `timeline_item` | `label_position` on the `timeline` around it |
| `optimistic` on `sortable` | Nothing: a card moves at once |
| `event` on `sortable` | still works and warns: `on_drop` |
| `tone` on `message` | still works and warns: `color`; `surface` is now `neutral` |
| Atoms, as in `status={:done}` | still work and warn: strings, as in `status="done"` |

What works differently:

- `log_line`: a line written inside the tag no longer keeps its spaces and line breaks. Write
  `<.log_line text={line} />`, which does. Put a stack trace in `:detail` inside a `pre`.
- `log_line` and `timeline_item` with a `:detail`: give each an `id`, or the loop a `:key`.
  Without one, an open detail closes when the server puts another line in its place.
- `sortable`: a card moves at once, and goes back when the server renders another order. To
  refuse a move, change nothing. A drop that changes nothing sends no event. Name each list with
  `aria-label`, for screen readers.
- `tree`: write `:empty` always, also when there are items. It shows only when there are none.
- `diff_viewer`: the page also has the lines of a folded part. A test that counts rows sees them. After 1,000 changed lines it stops, and says how many are left.
- `list_row` with `phx-click` is a `button`, so it cannot hold another button.
### Navigation and layout

| Before | Now |
|---|---|
| `<.accordion controlled>` | removed: `value` alone does it |
| `animation_duration` of `<.accordion>` | removed: write nothing |
| `<.tabs_list controlled>` | removed: `active_tab` alone does it |
| the `LanternPagination` hook, arrow keys in the pager | removed: drop the import. Tab moves through the pager, as in every row of links |
| Save of `settings_form` with the native `disabled` while nothing changed, and your toast after it | It is `aria-disabled` and keeps the focus: look for that in a test. It says "Saved" itself, so take the toast out |
| `<.settings_form>` without an `id` | `id` is required: LiveView finds the form by it after a reconnect. It is on the `form` now, and the section inside is `<id>-section` |
| `<.accordion value={...}>` without `on_change` stays as the server set it | people open and close it, and your next change of `value` wins. So does a change of `open` on `nav_item`, `collapsed` on `app_shell` and `size` on `split_pane` |
| your own code that keeps the sidebar's scroll position and open groups | delete it: `app_shell` does it. It has a second inline script, so a Content-Security-Policy with hashes needs the new one from the `LanternUI.Components.Layout` docs |
| a sidebar that starts open between 769 and 1023px | it starts as the icon rail there, until the person opens it. The first inline script changed with it, and so did its hash in the `LanternUI.Components.Layout` docs |
| a breadcrumb of more than four steps shows them all | the middle ones are in a "…" menu |
| `.lui-navlink-active`, and `active` on a `<.navlink>` with `:item`s | `.lui-navlink[aria-current]`, and `active` on the `:item` |
| `.lui-nav-link-label`, `.lui-nav-link-out` | `.lui-nav-item-label`; the arrow is CSS. The links stay on the folded sidebar |
| code that patches or searches the text of `priv/static/lantern_ui*.css` | those files are minified. Set a variable from `docs/theming.md`, or write a rule of your own |
| `data-state` in the HTML of an accordion item | `data-expanded` |
| `tone` in the `notice` of `<.action_bar>` and `<.page_shell>` | `color`; `tone` still works |
| `data-promoted`, `data-promoted-index` and `data-has-icon` in an action bar | gone: the CSS measures the bar. Only the three buttons that can show are in the page; the rest are in the menu alone |
| `.lui-action-bar-menu-item`, `.lui-action-bar-menu-copy` | `.lui-dropdown-item`, with `data-action-id` |
| `<.waterfall_lane status={:done} state_label="Done">` | `status="done" status_label="Done"`; an atom still works and warns |

### Pictures

| Before | Now |
|---|---|
| `<.media_tile href="/items/1">` for a page of your app | `navigate="/items/1"`. `href` still navigates and warns until 1.0; then it loads the page |
| `<.media_tile loading>` | a `<.skeleton>` of the same size |
| `<.media_tile empty>` | no `image_src` |
| `aspect_ratio="16:9"` | `aspect_ratio="16/9"` |
| `<.media_tile selectable>` without `on_select`, and the `lantern:tile:select` event in the browser | `on_select` with the name of your event |
| the `LanternMediaTile` hook | removed: drop the import |
| `<.thumbnail>` with the default size `sm` | The default is `md`. Write `size="sm"` for the smaller one |
| `data-preview-src`, `data-preview-alt` on `<.thumbnail>` | removed: `src` and `alt` alone do it. The name of the button is `alt`, without "Preview" |

## 0.9.x to 0.10.x

### Breaking changes and required review

- **`page_header/1` now warns at compile time and will be removed in 1.0.** A
  consumer using `mix compile --warnings-as-errors` must migrate every call
  before upgrading. `mix lantern.lint` reports it as `deprecated_component`.
  The other 0.8.2 deprecations (`icon_button`, `segmented`, `progress_ring`,
  and `property_row`) are gone in 0.13: see "Parts that are gone".

  Before:

  ```heex
  <.breadcrumb_bar>
    <.breadcrumb.breadcrumb>
      <:item navigate="/">Home</:item>
      <:item current>Orders</:item>
    </.breadcrumb.breadcrumb>
  </.breadcrumb_bar>
  <.page_header title={@title}>
    <:actions><.button navigate={@new_path}>New</.button></:actions>
  </.page_header>
  ```

  After (pass ancestors only; the shell adds the current title as the final
  breadcrumb):

  ```heex
  <.page_shell
    id="orders-page"
    title={@title}
    breadcrumbs={@ancestor_breadcrumbs}
    actions={[%{id: "new", label: "New", navigate: @new_path}]}
  >
    ...
  </.page_shell>
  ```

  A 0.9 breadcrumb list commonly included the current page with `path: nil`.
  Reusing that list unchanged duplicates the title in the new shell. Each crumb
  should instead carry `label` and one of `navigate`, `patch`, or `href` (`path`
  remains accepted as an `href` alias). `page_shell` renders one visually hidden
  `h1`; do not add a second page title beside it. The sign-in page is not a
  routed app page and should remain outside the shell.

- **`data_table` filter interaction and toolbar markup changed.** When filters
  are configured, the former dropdown is now a Zag `Filters & view` popover.
  Changes made inside it are staged until Apply; Reset affects panel controls,
  while Clear filters removes active filters. Search and quick-filter links
  still update immediately. Update browser tests or callers that assumed an
  immediate filter patch. The table toolbar also adds active filter chips,
  changes view controls, and exposes saved-view hooks. Custom CSS or JS tied to
  old table chrome markup (including `.lui-dt-viewtoggle`) needs a markup review.

- **Run the new lint rules.** `mix lantern.lint` adds `single_page_shell`,
  `hand_input`, and the `deprecated_component` report for `page_header`.
  `hand_input` reports raw `<input>`, `<textarea>`, and `<select>` controls;
  use `input/1`, `textarea/1`, and `select/1` where applicable. Hidden inputs are
  exempt. The rules inspect source text and can require an `allow_rules` entry or
  a `lantern-lint:ignore` comment for intentional legacy code. Lint failures do
  not mean the Elixir API failed to compile, but they can fail an app's lint CI.

- **Visible markup contracts changed on existing table chrome.** Table filter
  and view controls now use Popover/Zag markup, a labeled filter button, and
  additional chips and controls. Consumer selectors, snapshots, and JS queries
  that target component internals must be checked against the new markup.
  Public component attrs/events remain additive except for the `page_header`
  compile warning and the filter interaction change described above.

- **`use LanternUI` imports function components only.** Other public functions,
  including date-range helpers such as `parse_date/1`, remain available through
  their component module names and are not added to the consumer's local import
  namespace. Apps can keep helpers named `parse_date/1`, `format_date/1`, or
  similar without renaming them to avoid a LanternUI import conflict.

There is no new package dependency. The library does not add a Flop dependency. The Zag chunks and ESM loading
requirements were introduced before 0.9.0; apps already using LanternUI's
on-demand Zag widgets should continue serving `priv/static/chunks/` and
`priv/static/zag/` and using an ESM build with splitting (or the standalone
bundle). The chart and table additions do not introduce a new consumer JS
package.

### Additive APIs and opt-in features

- `page_shell/1`, `action_bar/1`, and the `app_shell compact` attr are opt-in.
  Existing pages that do not call them keep their old HEEx structure.
- `alert/1` accepts `tone_slots`; tone-slot backgrounds are opt-in with
  `tone_slots` / `data-tone-slots`. The new `promo` badge/alert tone is new and
  uses the consumer-defined `--lantern-tone-promo-bg` and
  `--lantern-accent-text` tokens when present.
- New shell tokens: `--lui-topline-h`, `--lui-actionbar-h`, and
  `--lui-shell-h`.
- The select hook now dispatches `input` and `change` reliably when values
  change, including form-associated controls in overlays. This is a behavior
  correction for consumers that depended on the old missed change event.

## 0.10.1

`page_shell layout="strip"` and the `app_shell` `:sidebar_header` slot are
opt-in. Without either, the 0.10.0 shell markup and behavior are retained.
Strip adds `--lui-strip-h`, folds ancestor crumbs into a menu at narrow widths,
and is hidden in print. A sidebar header remains visible on the collapsed icon
rail; reduce it to an avatar at that breakpoint.

## 0.11: table chrome and media

Additive features include filter chips and staged filter/view popover, optional
URL-owned expanded tables, server-owned select-all-matching state, print
styles, `media_tile/1` and `media_tile_grid/1`, and optional stat-card tone and
sparkline. Existing data-table pages can still see the changed chrome and
filter interaction listed above without using the new optional attrs. The
table toolbar selector/markup change therefore needs an app review even when
the app does not opt into expanded tables or all-matching selection.

`data_table` now presents column visibility, density, layout choices, and optional
saved views in one **View** popover. The existing `:view` slots,
`saved_view_event`, `active_saved_view`, and save/load event payloads remain
valid. Pages without saved-view assigns get no Saved views section. The public
`view_label` attr still overrides the button label; its default is now `"View"`.
Browser selectors targeting `-views`, `.lui-dt-views-trigger`, or the menu item
markup should target `-display` and its View popover instead.

Expanded tables now omit their overview while `expanded` is true and restore it
when the URL-owned state becomes false.

## 0.12: charts and date ranges

Additive APIs include `time_series_chart/1`, `chart_card/1`,
chart select/hover events, reference lines, `date_range_popover/1` and `kbd/1`.
The chart palette adds `--lantern-chart-1` through
`--lantern-chart-6`; promo styling may use `--lantern-accent-text`. Existing
charts do not gain selection events unless configured.

## Styling changes and how to keep the old look or adopt the new look

### Control sizing (0.12)

Sized controls now share the `--lui-control-h-xs`, `-sm`, `-md`, `-lg` and
`-xl` tokens (24px, 28px, 32px, 36px and 40px). A button is as tall as a form
field of the same size; related controls use matching font, icon, radius,
focus-ring, and gap tokens. Badges keep their
compact component-specific heights. The default metrics and focus outline
change for controls covered by the scale.

To restore their pre-scale metrics inside a subtree, add
`data-lui-control-scale="legacy"` to an ancestor. This opts that subtree out
of the control-scale rules; it does not roll back unrelated styling or markup
changes described in this guide. Remove the attribute to use the shared scale.

The shell changes above are opt-in. Tone-slot alert backgrounds are opt-in.
However, not every visual change is currently selectable. The new print media
rules change the existing `.lui-app` from its fixed-height, overflow-hidden
screen layout to `min-height: 0; height: auto; overflow: visible` for printing.
They hide the app bar/sidebar, table chrome, pagination and row actions; table
rows return to document flow with a repeating header and page-break rules.
These changes affect browser print output without a consumer source change.

At widths up to 40rem, existing data-table chrome now orders quick filters and
chips above search, hides the flex spacer, and puts the filter popover into a
full-width bottom sheet (`.lui-dt-chromerow`, `.lui-dt-search`,
`.lui-dt-spacer`, `.lui-dt-filterpanel`). The underlying filter control is also
new Popover/Zag markup on all widths. These can alter existing table pages
without a consumer source change. Desktop screen geometry for the existing
`.lui-app` root is otherwise unchanged by this diff.

The theme stylesheet adds chart tokens but does not redefine the legacy tone
background slots. `--lantern-accent-text` is a consumer-overridable fallback
used by the new promo tone. New chart colors and promo styling affect pages
only when those new APIs/tones are used. Inspect the app's own token overrides
and custom `.lui-*` selectors as part of upgrade review.

There is no global legacy-style switch for the existing `.lui-app` and
data-table styling changes described above. The control-scale opt-out applies
only to control metrics and focus styles; it does not restore the exact 0.9
appearance. Per-selector overrides can restore individual declarations but
are not a supported complete rollback. Apps choosing the new look can upgrade
to 0.10.x/main and opt in to `page_shell`, `compact`, `strip`, tone slots, and
other new components as needed.

## Deprecations and removal timeline

- `page_header/1`: deprecated in 0.10; migrate to `page_shell/1`. Removal is
  planned for 1.0.
- `icon_button/1`, `segmented/1`, `progress_ring/1`, and `property_row/1`:
  deprecated since 0.8.2, gone in 0.13. Write `<.button size="icon">`,
  `<.tabs_list variant="segmented">`, `<.progress shape="ring">` and
  `<.description_list layout="dense">`; see "Parts that are gone".

## Upgrade verification

For each consumer app, run:

```sh
mix deps.get
mix compile --warnings-as-errors
mix test
mix lantern.lint
```

Then inspect pages using `app_shell`, `data_table`, overlays, alerts, and
custom LanternUI selectors at desktop/mobile sizes in light and dark themes.
Apps with `page_header` will fail a warnings-as-errors compile until migrated.
