# Changelog

All notable changes to this project are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com), and the project adheres to
[Semantic Versioning](https://semver.org).

## [Unreleased]

### Added
- `diagram`: a flow or sequence chart written as text (such as Mermaid), drawn by a renderer the app gives with `setDiagramRenderer`, shown as an image, and as code until then.
- `breadcrumb`: a `:menu` slot, a small button beside a step that switches it to another one. A menu for a step that is not there raises.
- Recipes "Editor page" and "Request log".
- `side_panel`: `on_close`, for a panel that shows the open row of a list. Escape closes it, it takes the focus when it opens, and the row gets it back.
- `button`: `saved` lets a button that saves say so itself: a ring when it takes longer, then a check mark and "Saved" for two seconds. `settings_form` uses it.
- `input`: `type="code"` has six boxes for a code from an app or a message. It is one field, so pasting and the phone's suggestion work, and the last digit sends the form.
- `prose`: `<ol data-steps>` shows the numbers of instructions in circles on a line.
- `toc`: the headings of a long page beside its text, with a mark where people read. On a phone it is one closed row above the text. A title in `:title` stands beside the list, which then keeps its place from the first screen on.
- `carousel`: a few cards in one row that people scroll sideways, with buttons when there is more than fits. The arrow keys and dragging move it too. With `autoplay={6}` it goes on by itself, waits while people point at it, touch it or are in it, and has a button that stops it.
- `gallery`: screenshots one at a time with the next ones standing behind, and each one large on the whole screen. Swipe, arrow keys and a strip of small pictures. `thumb_src` is a smaller version for the strip and for phones, pictures load when they are near, and with `width` and `height` they have their place before that.
- `picture_wall`: rows of pictures that drift past each other behind the opening of a page and fade out at its edges, with a button that stops them.
- `cover`: the wide strip at the top of a profile or a project: a picture, or slow colors made from the name.
- `tilt`: a card that leans toward the pointer and catches light at its edge.
- `post_card`: `wide` lays an entry out as one row: date, title and summary, label and tags.
- `rise`: content that comes in when people scroll to it. No script.
- `post_card`: one entry in a list of articles: label, heading link, summary, author and day, tags.
- `gantt` and `board_column`: `loading` holds the place of rows or cards while they are read, with the rest of the chart or column already there.
- `activity_feed` with `follow` starts at its newest line, also before the script is there (in browsers that know `scroll-initial-target`).
- `skeleton` is seen after 150ms and holds its place before that, so what loads quickly has no flash before it.
- `button`: `kbd` also shows on a button with text. It did nothing there.
- `button`: `popovertarget`, `popovertargetaction`, `command`, `commandfor`, `formaction`, `formnovalidate` and `replace` are accepted without a warning.
- `button`: every variant gets a shade darker (lighter in dark mode) while the mouse is down.
- Tokens `--lantern-danger-fg` (now also per mode) and `--lantern-info-fg`: the text on a solid fill.
- `stat_card` and `stat_grid`: `navigate`, `patch` and global attributes.
- `alert`: `closable` shows the close button, which is 24px and has a focus ring.
- `loading`: `variant="dots"`.
- `time_series_chart` draws every chart: `line`, `area`, `stacked_area`, `bar`, `stacked_bar` and `points`. A click in the legend hides a series, a stack says its total, and annotations are in the table for screen readers.
- `chart_card`: a `:heading` slot, for a title that is not an `h2`.
- Token `--lantern-promo`, the violet of a `promo` badge, alert and stat.
- Dates: order, separators and clock for the whole app (`config :lantern_ui, date_format: "dd.mm.yyyy 24h"`) or for one field (`format`). Names of months and days can be translated.
- `date_range_picker`: one calendar for both days, two months wide when there is room, with the days between marked.
- `calendar`: lists of months and years. The arrows stop at `min` and `max`.
- Date and time fields accept a pasted date or time, in ISO 8601 or as the field shows it.
- `modal`: `title`. `dropdown_button` and the other items of a menu: `color="danger"`.
- `config :lantern_ui, :translate` for the words that Lantern writes itself, such as "Close".
- `data_table`: a filter for a range of dates, Shift-click to select a range of rows, and checkboxes on cards and lists too.
- `data_table`: the header and the bar of the selected rows stay in view, sortable columns show it, and the rows fade while the server works.
- `data_table`: every selection event has the id of its table as `table`.
- `command` without `on_search` filters its own items while people type.
- `select` and `autocomplete`: `required` works.
- `textarea`: `max_rows` lets it grow with its text.
- `color_input`: the color can be typed, and the whole field opens the picker.
- `config :lantern_ui, :translate_error` for the errors of a changeset, such as with Gettext.
- Every form field takes `errors` and says its description, help and errors to a screen reader.
- `sortable`: moves by touch and by keyboard, and says each move to a screen reader.
- `log_view`: `follow` stays with new lines, and `copy` copies them all. `log_line` takes its `text`.
- `diff_viewer` marks the words that changed, and folded parts open.
- `LanternUI.Agent`, an optional part for apps with AI agents, with its own CSS and script: `use LanternUI.Agent`. An app that does not use it loads nothing more, and the script of a component loads when a page shows it.
- Agent: `loading_state` and `thinking` show what goes on, with the texts `shimmer`, `entity_chip` and `pill`.
- Agent: `approval_card`, `choices`, `approval_expired`, `agent_ask`, `agent_asks` and `credential_setup` ask a person for an answer, a permission or a key.
- Agent: `task_rows`, `task_plan`, `tool_chips` and `agent_screen` show the work of an agent, and `agent_avatar` gives it a face. A person can change a plan, start it, stop it and answer its questions.
- Agent: `streaming_text` types an answer out while it is written, with its sources and what to ask next. What a person selected or opened in it stays. `citation` and `sent_message` go with it.
- Agent: `code_block`, `context_cards` and `recommendation_card` show code or a change in it, the passages behind an answer, and what the agent suggests.
- Agent: `selection_actions` hands a selected passage to the agent, and `selected_text` marks it.
- Agent: `diff_table`, `filter_table`, `records_table` and `insight_cards` show what an agent wants to change, what it found, and what it means.
- The preset `beautiful` for a whole app, light and dark: `data-lantern-theme="beautiful"`. It is in the CSS of `LanternUI.Agent`.
- 21 variables for the look of buttons, fields, panels, navigation and labels, such as `--lui-button-radius`. See `docs/theming.md`.
- `flow_canvas`: boxes with lines between them, and people join two by dragging, by touch or with the keyboard. Your server decides what may be joined, and the layout is done for you.
- `copy_button` and `copy_field`: copy an icon, a text, a command or a secret, also on a page without HTTPS.
- `relative_time`: "5 minutes ago", kept right in the browser.
- `file_upload`: a drop area and a row for each file, with progress, cancel and try again.
- `tags_input`: Enter or a comma adds a tag, Backspace removes one, and a paste splits.
- `toggle_group`: buttons that are on or off, one or several.
- `collapsible`: one section that opens and closes, and can remember it.
- `shortcut`: a key that counts only while nobody types and nothing lies on top.
- `setting`: a row that saves by itself and says so.
- `alert_dialog`: `confirm` asks people to type a text before the action unlocks.
- `sheet`: `modal={false}` leaves the page in use.
- `tabs`: tabs that close, and tabs that the browser switches without the server.
- `dropdown`: items that hold a choice (`checked`, `radio`), and `keep_open`.
- `progress`: named parts in one bar.
- `button`, items of a `dropdown` and `switch`: `disabled_reason` says why it is off.
- `checkbox`: a dash when only some of its list is on.
- `data-lantern-list-nav="page"`: `j` and `k` work from anywhere on the page.
- `mix lantern.gen.page` writes a page to start from, with a test: a list, a detail page, settings or a dashboard.
- `mix lantern.inventory` lists the components of your app and those of Lantern in `COMPONENTS.md`, and prints one in full. `--check` is for CI.
- `mix lantern.lint` finds a title that is there twice, a card in a card, two solid buttons in one view, a form without an `id`, and a click that only shows or hides something.
- Agent: `prompt_bar`: `size="sm"` is one line whose `:tools` come when people write, for the foot of a chat. What people type is as large as an answer.
- Agent: a source of `streaming_text` takes a `number`, for a text that cites by `[2]`. A source without an icon shows its number or first letter instead of a globe, and the marks spread out on hover.
- Agent: `streaming_text`: long source numbers, titles and hosts stay readable, links in an answer have more contrast, and the Tab key reaches wide code in Safari too.
- `meter`: `shape="ring"`, a small circle that is grey until the value is not good. `tooltip`: around what is no control, a tap shows it too.
- `status_glyph`: `working` (the only one that moves), `waiting` and `failed`, for what runs by itself, and `size="lg"`.
- Agent: `thinking` takes `started_at` and `finished_at`, so one folded line can name the work of the moment and say how long it took.
- Agent: `agent_ask` and `approval_card`: `undo` is a button beside the line that an answer leaves, and a long line wraps.

### Changed
- Agent: `thinking`, `task_plan` and `task_row` show their states with `status_glyph`. `thinking` has it in place of the star, with a cross when the run `failed` or its last step did. A `rank` of `task_row` is a ring only until the task starts.
- Agent: answers and messages in a chat are 15px, set by `--lantern-answer-text`. They were 13px.
- `button`: `color` shows in every variant. An `outline` or `ghost` `danger` button has red text, and the outline a red border; it looked like a neutral one.
- `button`: `info` is blue. It used the accent color.
- `button`: a pressed toggle has a tinted background in every variant. It was only colored text, unreadable on `solid`.
- Text on a solid `danger` button or badge is dark on a dark theme (3.8:1 before, 5.3:1 now), also in the `shadcn` preset.
- `button`: a disabled link has no `href`, so a screen reader cannot follow it either. It has `role="link"` instead of `tabindex="-1"`.
- `button`: `href` is typed `:string`, like `navigate` and `patch`.
- `button` and form fields have five heights: `xs` 24px, `sm` 28px, `md` 32px, `lg` 36px, `xl` 40px. `xs` was as tall as `sm` and `xl` as `lg`. New tokens `--lui-control-h-xl`, `--lui-control-px-xl`; `--lui-control-h-xs` and `--lui-control-px-xs` have a value now.
- `button` no longer sets `data-part="button"`.
- Colors: subtle text (times, row numbers, placeholders, calendar weekdays) is a step stronger: `#696972` in light, `#8e8e97` in dark. It reaches 4.5:1 on hovered and selected rows too.
- Colors: text in its own color on a tint is mixed towards the text color: soft `badge`, active `navlink`, selected-row count, drop zone, failed log line, tree item and matrix cell. The tints and solid fills are the same.
- `shadcn` preset: `--muted-foreground` and `--destructive` are a step stronger than shadcn's own, which miss 4.5:1 on `--muted`.
- The theme sets `color-scheme`, so scrollbars and native controls are dark on a dark page.
- Removed CSS of the old table toolbar that no component renders: `.lui-dt-toolbar`, `-chrome`, `-tabsrow`, `-viewtoggle`, `-filter`, `-clearfilters`, `-resetfilters`, `-viewrow`, `-savedviews`, `.lui-vt*`, `.lui-td-empty` and `.lui-date-range-popover`.
- `alert` has `role="alert"` only for `danger`, and `role="status"` for the rest.
- `stat_card` and `stat_grid`: `color` replaces `tone`, and tints the card.
- `badge`: `info` is blue, and `outline` shows its color. `promo` is the same violet on badges, alerts and stats.
- `kbd` is 22px high (`size="md"`) and in the font of the page, `outline` or `ghost`.
- `empty_state`: an `error` has a red icon.
- An optional attribute that is `nil` has its default, in the basic components and in charts.
- Charts: the six colors are easier to tell apart, and an area has the color of its series instead of green or red. Labels are short and say the year or the time when they need it. One new value sends its row and its series, not the whole chart.
- `time_series_chart` raises for a `y` that is not a number and for an unknown `type`, and says which. It drew nothing, or a line.
- `sparkline` keeps the place of a `nil` and breaks the line there.
- The scripts for charts and for dates load when a page has one, from `priv/static/hooks`.
- The calendar button of a date picker is a tab stop, and larger on a phone.
- `open` on `modal`, `sheet` and `popover` follows the server whenever it changes. Until then, what the person did stays.
- `popover` is at most 24rem wide, and a side `sheet` at most 85% of the screen.
- `LanternUI.close_dialog` also closes a popover.
- The highlighted item of a menu is easier to see.
- `data_table`: the toolbar has only what the page asks for. The button for columns needs `column_settings`, and checkboxes show when there is a `:bulk_action`.
- `data_table`: selecting one of 500 rows sends 0.3 KB instead of 21 KB, and the rows can be a stream.
- `table_placeholder_row`: `kbd` shows the key and no longer binds it, because it fired while people typed.
- `select` with several choices shows their names, and "3 selected" only when they do not fit. Tab takes the marked option along.
- `command` marks its first item when it opens, so Enter runs it.
- `select` and `autocomplete` follow a `value` that changes on the server, without `controlled`.
- `switch`, `radio` and `slider` are plain HTML fields: `phx-change` on the form, a value of the server always arrives, and no script holds their state.
- A `checkbox` in a list (`name="tags[]"`) posts its own value, and nothing when it is off.
- `color_input` without a value posts `""`, not `"#000000"`.
- Text fields have 16px text on touch screens, so iOS does not zoom in.
- `sortable` moves a card at once, and the order that the server renders wins.
- `tree`: `:empty` shows only when there are no items, so it needs no `:if`.
- `progress` takes fractions, and works without a value.
- `config :lantern_ui, :translate` gets every text that a component writes itself, also those of tables, logs and comparisons.
- `app_shell` keeps the sidebar's scroll position, its open groups and its folded state when people go to another page or reload, from the first paint.
- `accordion` with a `value`, and tabs, follow a change on the server and keep what people did until then, without `controlled`.
- `breadcrumb` puts the middle of a long path in a menu.
- `pagination` works without JavaScript, and shows "3 of 20" on a phone.
- `settings_form` needs an `id`.
- The shipped CSS is minified, a third smaller. A patch that searches its text no longer finds it.
- `page_shell` has one solid row by default. `layout="stacked"` keeps the two rows.
- One skill, `lantern-page`, replaces `phoenix-page-design` and `lantern-recipes`. `mix lantern.install_skills` installs it for Claude and for other agents.
- `llms.txt` starts with how to choose a page and its parts. The attributes of every component are in `llms-full.txt`.
- `data_table`: a `:tab` replaces only the filters on the fields that the tabs use, and the others stay.
- `action_bar` and `page_shell` with one action have no "…" menu.
- `settings_page` needs no `title`, because `page_shell` shows it.
- The words that a component writes itself are no longer the default of an attribute, so the translator gets every one of them.
- `side_panel` starts open; `open={false}` hides it. `side_panel_section` replaces the inspector.
- `thumbnail` has `size="md"` by default.
- `action_bar` measures its own width with CSS, so its buttons are right before the script runs. A notice that a person closed stays closed.
- `navlist` marks the current page with `aria-current` alone.

### Deprecated
- `area_chart` and `line_chart`: use `time_series_chart`. `alert` `hide_close`, `stat_card` `href` inside the app, `sparkline` `color` and the chart's `select_event` and `hover_event` also warn; `docs/UPGRADING.md` says what to write.
- `menu`: use `dropdown`, which takes the same items. `controlled` and `on_change` on `popover` and `sheet`, `toggle_class` on `dropdown`, and `aria_label` and `aria_labelledby` on `modal` warn too.
- `select`: `controlled`, `include_hidden` and `search_threshold`.
- `sortable` `event`: use `on_drop`. `message` `tone`: use `color`. Atoms where a string is documented.
- `page_heading`: use the title of `page_shell`. `mix lantern_ui.install_skills`: use `mix lantern.install_skills`; the old name goes in 0.14.
- `media_tile`: `href` to a page of your app. Use `navigate`.

### Removed
- `bar_chart`, `chart_settings`, `kbd_group`, and the hooks `ChartHover` and `LineHover`. See `docs/UPGRADING.md`.
- Attributes and slots of the date fields and the popups that did nothing or have a shorter way now, and the hook `LanternMenu`. See `docs/UPGRADING.md`.
- Saved views, `hidden_columns`, `info_modal_id`, `bordered` and the labels of the buttons of `data_table`. See `docs/UPGRADING.md`.
- Attributes and slots of `select`, `autocomplete` and `command` that had no effect or a simpler way. See `docs/UPGRADING.md`.
- `controlled`, `on_change` and `on_change_client` on `switch`, `radio` and `slider`, and their `set` events. See `docs/UPGRADING.md`.
- `<.input>` with the types `switch`, `radio` and `slider`, which rendered a text box, raises.
- `completed` and `scope` on `progress`, `label_position` on `timeline_item`, and `optimistic` on `sortable`. See `docs/UPGRADING.md`.
- `controlled` on `accordion` and `tabs_list`, `animation_duration`, and the hook `LanternPagination`. See `docs/UPGRADING.md`.
- `docs/page-recipes.md`, and the dashboard, index, detail and settings blocks. See `docs/UPGRADING.md`.
- Parts that no app we know of used: badges, glyphs and rails for one product, `icon_button`, `segmented`, `progress_ring`, `property_row`, `resource_list`, `matrix_table`, `topology_svg`, `date_range_popover`, `price_grid`, `inspector`, `scroll_area` and others. `docs/UPGRADING.md` says what to write for each.

### Fixed
- `data_table`, `log_line` and `select` show a change of the page's own text inside their slots.
- Agent: `streaming_text`: a source without an address lined up its mark and its title below each other, and the list of sources had no room around it.
- `popover` and the `:menu` of a `breadcrumb` keep the focus when something is added in front of them while they are open.
- `data_table` with `data-lantern-list-nav`: a row that Enter opens keeps the focus, and a row is one Tab stop, not two.
- `data_table` ignores a filter in the address that is not one, such as `filters[0]=x`. It crashed.
- `side_panel` after a `data_table` with `fill` takes the place of the table where there is no room for both.
- `setting` with `disabled`, and every disabled `<fieldset>`: switches, checkboxes, radios, buttons and fields in it look disabled.
- `log_view` without times and channels has no empty space for them.
- `page_section`: a long title without spaces wraps.
- The count in the open tab is dark enough to read (4.49:1 before).
- `breadcrumb`: a step that is an `:item` slot shows its new text when only the text changes on the server.
- `copy_button`: a caller can place it with `absolute` or `fixed`. Its own position won before.
- `alert`: a message with a link or code in it stays one text, instead of a column of its parts.
- `data_table`: with `fill` and no rows, the empty text is below the header and not at the bottom of the page.
- `button`: text on a `soft` button, and on a hovered one of any variant, reaches 4.5:1.
- `button`: text in a `span` ends in "…" when there is no room, instead of running out of its container.
- `button`: a disabled link drops `phx-*` and `on*` attributes, so a scripted click does nothing either.
- `button_group` joins icon buttons, dropdowns and popovers. They kept their round corners.
- Text and icon buttons side by side in running text line up.
- A `tooltip` around a button or link is one tab stop, not two.
- `dropdown` opened by an icon button always announces its menu on the button. Depending on load order the tooltip around it got the attributes.
- The Apply button of `data_table` and the empty `media_tile` read colors that only the Tailwind file declares.
- Long words wrap in `card`, `stat_card`, `separator`, `description_list`, `empty_state` and `chart_card` instead of widening the page. A long `badge` ends in "…".
- `avatar`: a photo fills the shape.
- `skeleton`: a circle stays round in a row.
- `card`: actions are centered on the title, and two of them leave room for it.
- `separator`: a vertical one has a height anywhere, and a screen reader reads the label.
- `icon` sits on the line of the text beside it.
- `loading` says its label once.
- Escape in a chart inside a dialog closes the values, not also the dialog.
- Date fields: February 29 can be typed over a date of another year. The form got February 28.
- Date fields: a second click on a part no longer mixes old and new digits, and deleting one part keeps the others.
- Date fields: `1430` is half past two in the afternoon, also on a clock of 12 hours. Home and End work.
- `calendar` shows no day for a value it cannot read, instead of raising.
- `dropdown`: items with an id no longer go blank after a patch, a disabled one can be enabled again, and a disabled link does nothing.
- The button that opens a `dropdown` or `popover` no longer submits the form around it.
- Closing a popup leaves the one around it open, and gives the focus back.
- `modal`, `sheet` and `popover` have a name for screen readers. `tooltip` describes its control, and does not open without text.
- `alert_dialog` on a phone keeps its answers in view.
- `data_table` inside a form: Enter in the search or a filter no longer submits the form.
- `data_table`: clearing the search keeps another filter on the same field, a tab is on only when its operators match, and Enter in a filter applies only its own panel.
- `select`, `autocomplete` and `command`: Enter that ends a composed word, as in Japanese, no longer chooses.
- `autocomplete`: a choice survives a patch and a reconnect, Enter waits for the results, and the list opens in full again after a choice.
- `select` and `autocomplete` show what the form will send after a reset.
- `command`: Tab stays inside, and with two palettes on a page the hotkey opens one.
- `switch`, `radio` and `slider` showed an old value, and could save it, after the server had changed it.
- The thumb of `switch` fits its track, and long words wrap in every field.
- `sortable`: `phx-target` works in a LiveComponent.
- `diff_viewer`: a long text takes a fraction of a second, not half a minute. It stops after 1,000 changed lines and says how many are left.
- `tree`: a patch leaves the focus on a button inside an item.
- `log_line` and `timeline_item`: an open detail no longer moves to another item when one is added.
- Toasts can be clicked above a dialog, which stays open.
- `app_shell`: the links under the sidebar, such as Sign out, stay on the folded one. A sidebar folded by the server is not saved as the person's choice, and a group stays open when its badge changes.
- `app_shell` on a phone: controls in the top bar never cover each other, and the brand shows its mark alone when space is short.
- `settings_form` keeps what was typed after a lost connection.
- `split_pane` fills its box without running over it.
- `tabs` with links no longer reload the page, and each tab is tied to its panel.
- `data-lantern-list-nav`: Enter on a button in a row presses that button.
- A remembered `<details>` keeps its state after a reload.
- `media_tile` keeps its picture after a patch, and its buttons can be clicked.
- `top_shell` fits a narrow screen.
- `price_cell` and `waterfall`: small text reaches 4.5:1.
- `list_row`: on a phone a row that opens keeps its chevron beside the title when its button goes under it.
- `agent_ask`: a question with one line to write has its buttons beside the field where there is room.
- `tabs`: the name of a tab that closes is no longer cut at the bottom of its letters.
- `select`: a click on an option with content of its own, shown on the button, always opens the list.
- `message_scroller`: a transcript that opens stays at its newest message when the page around it takes room at the same moment.
- `tabs`: a number in a narrow tab stays whole, and the name gets shorter instead.
- `prompt_bar`: a `select` with `variant="text"` in `tools` shows its arrow.

## [0.12.0] - 2026-12-22

### Changed
- **Breaking:** `tree` hands its state to the items: write `<.tree :let={t}>` and `tree={t}` on every `<.tree_item>`, at any depth. Without it the compiler warns and the item raises. Expanding one item of 400 now sends 3 KB instead of 119 KB.
- Generated ids are stable across patches, not everywhere: give a component an `id` when it sits in a stream, when you pass it attributes with `{...}`, or when its open state must survive a reconnect.
- Floating panels start transparent instead of `visibility: hidden` until they are placed.
- `theme` needs `document.adoptedStyleSheets` (Safari 16.4, Chrome 73, Firefox 101). An older browser ignores the overrides.
- The files in `priv/static/chunks` have new names. Import `lantern_ui_hooks.js`, never a chunk; if you copy files, copy the folder again.
- Tailwind token layer rewritten on Lantern's own theme tokens; colors may shift slightly. It is now `lantern_ui_tailwind.css`; `lantern_ui_compat.css` is deprecated and only imports it.
- Requires LiveView 1.1. The components already used APIs that 1.0 lacks.
- `icon_button`, `segmented`, `progress_ring` and `property_row` go away in 1.0. The warnings said 0.9.0, which is out.
- A sheet that the server closes disappears at once instead of sliding out. Closing it in the browser still animates.
- Generated ids start with `lui-` everywhere (accordion ids did not), and a `command_group` names itself with `aria-label`.
- Solid success and warning buttons and solid badges take their text color from tokens (new: `--lantern-success-fg`, `--lantern-warning-fg`), so it is dark on a dark theme. It was always white.

### Fixed
- `select`: the first pick on an empty select stayed empty when its form had no `phx-change`, and a multi-select lost the `[]` in its name. 0.9.0 and 0.10.0 have this bug; in 0.9.0 it hits every form.
- `menubar` opens again (broken since 0.9.0).
- `radio`, `slider`, `accordion`, `tabs` and `pagination` with `controlled` follow the server.
- Components without an `id` keep their generated one, so an open popover, menu or accordion survives a patch.
- A patch no longer takes focus from a slider thumb, a radio or an open dropdown, and no longer closes an open date picker or menubar menu.
- Escape closes only the top layer: a picker, autocomplete or select inside a modal, sheet or command palette closes before its container. The last one opened is on top; a hidden one does not count.
- Select and menus take keyboard focus when they open, and Escape returns it to the control.
- Two `tree`s on a page keep their own state, and a tree follows a change to only `current_id` or `expanded_ids`.
- A tree or Zag component no longer blocks patches to look-alike elements elsewhere on the page.
- Preset `shadcn` stays readable when the OS is dark and the page has no `.dark` class.
- Dialogs, sheets and the command palette fit a phone without a host `box-sizing` reset.
- Pressed buttons fill only the bookmark icon.
- Charts escape every value in the hover layer, survive emptied data and clean up on destroy. `theme` removes its listener and no longer injects a `<style>`.
- A labelled `slider` keeps its accessible name; `radio` and `select` no longer point at a label that does not exist.
- The hidden data table of `time_series_chart` no longer adds blank page below the chart.
- The `line_chart` tooltip lists only the series that have a point at the time it shows.
- `command` highlights the first result of a typed search, so Enter picks it.
- `select multiple`: a `name` that already ends in `[]` posts one list, also when `searchable`.
- `select`: an option with an empty value ("All …") can be picked with the mouse.
- The Hex package ships `LICENSE` and `THIRD_PARTY_NOTICES.md`.

## [0.11.0] - 2026-11-30

### Added
- `<.input type="money">`: a text input that groups the amount as the user types (`4,000` → `40,000` → `400,000`), with a `$` prefix (`currency`, `false` hides it), `decimals` (0 or 2), `separator` / `decimal_mark`, `max_digits`, and a caret that stays put through mid-string typing, backspace over a separator, select-all and paste (`$4,000,000.00`). Posts the formatted string by default; `submit="raw"` adds a hidden input so the field posts the plain number. New `LanternMoney` hook (rebuild/import the hooks bundle) and `LanternUI.Money.format/2` / `parse/2`.
- `agent_rail` `total`: the toggle's number when given (e.g. what needs the person), else the agent count.
- Epic loop pieces: `status_trail`, `step_glyph`, `evidence_badge`, `decision_row` (form and pointer variants), `passage`, `agent_rail`; `data_table` expandable rows (`row_toggle`, `row_expanded`, `:row_detail`); `message` `:quote` slot.
- Page recipes (`docs/page-recipes.md`): `page_container`, `page_heading`, `page_section`, `index_toolbar`, `detail_layout`, `settings_page layout="stacked"` with `:nav` and `settings_form` (one dirty-aware Save per form), `form_group`, `form_actions`, and `empty_state kind=` (`first_use`, `no_match`, `error`, `restricted`). Gate: `test/qa/recipe_pages.mjs`.
- Theme preset `shadcn-app` (`<Theme.theme preset="shadcn-app">`, or `data-lantern-theme="shadcn" data-lantern-preset="app"`): the dense, warm-accent shadcn look (Inter + Space Grotesk, 13.5px table rows, 224px sidebar, 42px bar, 7px/5.6px radii, no resting table shadow) set through tokens only. Import `lantern_ui_preset_app.css`; see `docs/shadcn-preset.md`.
- New component tokens, defaults unchanged: `--lui-table-radius|bg|shadow|font|leading|cell-px|cell-py|head-h|head-font|head-bg`, `--lui-control-h-xs|font-xs|px-xs`.
- `page_shell layout="bare"`: no trail row, for a single-topbar shell with the breadcrumb in `app_shell`'s `:header` slot.
- Contract test: lantern component markup may not size text with literals (`text-[..]`, `font-size:<number>`); chart empty states now use `--lantern-text`.
- `matrix_table/1`, `matrix_row/1`, `matrix_cell/1`: environment-by-component state grid with a pinned row head, indented fork children, present/degraded/failed/in_rule/absent cells (dot plus words), links or a named `+` add button per cell. Composes the table family; static, no JS.
- `topology_svg/1`: server-rendered dependency graph (columned nodes, labelled edges, selectable node buttons, dashed/dimmed absent nodes, degraded/failed in words) in a focusable scroll region. No JS or drag-pan; the caller owns the environment lens and the detail panel.
- `diff_viewer/1`: server-rendered line diff of two texts, unified or side by side, with collapsed unchanged runs, line numbers, sign + screen-reader words (not colour alone) and a focusable scroll region. No JS, no syntax highlighting; callers own actions and secret masking.
- `cockpit_dock/1`: collapsible right conversation dock built on `side_panel/1` (header, list, one open thread; host-owned `open`/`view`, both views stay mounted). Static, no new hook.
- `provenance_badge/1`: shared origin (own/inherited/override) and temporal evidence (current/historical/unknown) labels, composed from `badge/1`, with an optional caller-owned revert slot for overrides. Unknown never falls back to Current.
- `host_badge/1`: noninteractive host identity with an optional, visibly labelled Coming soon state; reuses the small neutral badge.
- `split_pane/1`: two resizable columns with pointer/keyboard resizing, opt-in scoped width persistence, and a server-controlled mobile list-or-detail view.
- `cite_chip/1`: inline optionally numbered evidence button for file, ticket, and memory references, with an accessible source label and server-owned preview selection. Reuses button keyboard/focus behavior; no JS.
- `stage_strip/1`: compact ordered workflow pips with done/active/waiting/pending/skipped/failed states and a generated accessible summary. Static, server-owned state; no JS or workflow policy.
- `funnel_line/1`: counted stage filters with server-owned selection, native keyboard buttons, horizontal overflow, and optional non-empty overflow stages (selected empty stages remain visible). Reuses `button/1`; no new hook.
- `data_table` ordered `group` row bands in table/cards (empty groups omitted, single-group labels hidden), with named rowgroups/lists. Non-table views get a compact Sort select and direction button from sortable columns, using the same sort parameters as table headers.
- Index primitives: `sync_glyph` adds queued, paused, stale, blocked and off; `button` adds optional `pressed` and `reveal`, with a built-in bookmark icon. Pressed inline icons fill, and pinned nav actions stay visible. No version bump.
- `top_shell/1`, `top_nav_item/1` and `command_trigger/1` (`LanternUI.Components.TopShell`): a top-navigation app shell with no sidebar, for consumer-facing tools. A sticky bar (brand, primary nav as a named `nav` landmark with `aria-current="page"`, a centred search slot, actions), an optional sticky `:subheader` toolbar row, and a content column capped by `width` (`prose` / `wide` / `full`). The bar height is published as `--lantern-top-shell-h` for sticky rails. Below ~48rem the nav moves into a disclosure panel behind a menu button (`aria-expanded` / `aria-controls`, Escape and a link click close it), with plain `Phoenix.LiveView.JS` and no hook. `command_trigger/1` is a search-field look-alike button that opens a `command/1` palette and shows its hotkey hint. Additive: `app_shell/1` is unchanged.

### Added
- Conversation and run-trace recipes: compose existing avatar/message/scroller/list_row/card and timeline/log_view. Chat Kit follow/jump-to-latest, a pending/rejected draft kept in the composer, action-card buttons with stable ids, timeline disclosures that keep their open state across patches, and live/paused/done as a text badge (spinner is extra; already static under reduced motion). No new chat/trace components and no textarea autosize/Enter-to-send.
- `timeline_item/1` and `log_line/1` native disclosures: after mount the browser owns `open` (`JS.ignore_attributes`), so appending later events does not collapse a detail the reader opened.

### Fixed
- Compact `app_shell` bar: the in-bar breadcrumb clips and truncates the current page instead of running under the actions, and below 40rem keeps only home and the current page.
- `.lui-table-wrap` is positioned, so absolutely placed cell content (sr-only labels) is clipped by the scroller instead of widening the page when a table scrolls sideways.
- Default theme text fallbacks now reach WCAG AA 4.5:1 on their surfaces (light: muted `#71717a`->`#666670`, subtle `#a1a1aa`->`#6f6f78`, accent `oklch(0.637 0.192 38)`->`oklch(0.566 0.192 38)`, danger `#dc2626`->`#d92323`, success `#16a34a`->`#008229`, warning `#d97706`->`#b45500`, info L 0.62->0.548; dark: subtle `#71717a`->`#808089`, accent-fg `#ffffff`->`#09090b`). Host tokens (`--primary`, `--warning`, `--foreground-softest`, …) still win through the chain and stay the host's to keep at 4.5:1. Contract: `test/js/theme_contrast_test.mjs`.
- Menu/dropdown: Escape returns focus to the trigger control instead of `<body>`.
- `pagination/1`: a disabled previous/next exposes its name as sr-only text instead of `aria-label` on a span.
- `dropdown/1` with a custom `:toggle` slot no longer puts `aria-haspopup`/`aria-expanded`/`aria-controls` on its role-less `data-part="trigger"` wrapper (axe `aria-allowed-attr`, critical); the machine now sets them on the first focusable control inside.
- `command_trigger/1` label and kbd hint derive their colour from `--lantern-fg` instead of a host's soft `--lantern-fg-muted`, which measured about 3:1 (axe `color-contrast`).
- Active sidebar items (`.lui-nav-item-active`) use `--lantern-fg` for the label, not the brand accent on its 12% tint (that pair was ~3.3:1). The orange stays as a left marker plus the existing tint, so the label meets WCAG AA in light and dark.
- Inset `app_shell` chrome: muted nav text meets AA against `--lantern-chrome` (light was ~4.4:1). The mix is computed on a parent `--lantern-nav-muted-inset` token so it is not a same-element `--lantern-fg-muted: … var(--lantern-fg-muted)` cycle (that declaration is invalid CSS and fell back to full foreground). Dark chrome now uses the dark sunken fallback (`#18181b`) instead of staying light grey.
- `menu/1`: the trigger's role-less wrapper `<span data-part="trigger">` no longer carries `aria-haspopup` / `aria-expanded` / `aria-controls` (axe critical `aria-allowed-attr`). The inner trigger `<button>` keeps all three and is the only element that changes state. `LanternMenu` (and the `dropdown` toggle wrapper) also stops the menu machine from spreading them onto a wrapper that has no role but contains an `[aria-haspopup]` button. If a consumer selects on the span's `aria-expanded`, it should select on the button instead.
- Sidebar group labels (`.lui-nav-group-label`) use `--lantern-fg-muted` instead of `--lantern-fg-subtle`, which meets WCAG AA (4.5:1) in light and dark (axe serious `color-contrast`). The labels are slightly darker.
- A closed `:subnav` panel is `visibility: hidden`, so its links are out of the tab order and the accessibility tree (they were reachable while invisible).
- `LanternSidebar` no longer throws on mount when localStorage is blocked.
- Chat Kit guide: install from Hex (`~> 0.9`); the git-ref instructions for an unpublished 0.8 were stale.
- Searchable `select/1` (legacy hook) re-reads its parts on every LiveView update, so a patch that replaces the panel no longer leaves the toggle driving a detached panel (the select stopped opening); an open panel stays open with its search text.

### Added
- `tree/1` and `tree_item/1` (`LanternUI.Components.Tree`, `LanternTree` hook): an APG treeview with controlled `current_id` / `expanded_ids`, connector tokens (`--lantern-tree-indent`, `--lantern-tree-connector`), and keyboard arrows/Home/End/typeahead. Current (`aria-current`) is the node the app is showing; selected (`aria-selected`) follows roving focus. No drag-and-drop or multi-select.
- `table_placeholder_row/1` and `data_table` `:placeholder`: a subdued full-width add/intent row. It is a real button (optional `kbd` binds the same `phx-click` as a window shortcut), not a fake disabled record. Multi-row matrix headers remain reserved.
- `nav_item/1` `:action` slot: a trailing icon button on the row (e.g. pin), a sibling of the link, with a required `label` and optional `pressed` (`aria-pressed`). It shows on hover/focus and always on touch screens, keeps the mobile drawer open, and gets a stable id (`<item id>-action-<n>`). When the action removes its own row, `LanternSidebar` moves focus to the action now in its place; when a patch only reorders the row, focus stays on it.
- `nav_item/1` with a `:subnav` **and** a `navigate`/`patch`/`href` splits into independent controls: the label links to the item, and a separate chevron button (`disclosure_label`, default "Toggle <label>") opens the subnav, with `aria-controls` when the item has an `id`. Before, the link target was ignored and the whole row was the toggle.
- `nav_item/1` `storage_key`: the subnav open state persists in localStorage (`lui-nav:<key>`) via `LanternSidebar`; `expanded` is the default until the user chooses. Compose the key server-side from trusted ids (user/org/group). Malformed values and blocked storage are ignored. When a patch changes the key on the same row (another user/org/group), the row takes the new key's stored state, or the server's `expanded` default (rendered as `data-default-expanded`); it never keeps the previous key's state.
- `app_shell/1` `nav_label` (default "Navigation") names the sidebar, and its mobile drawer is now a modal sheet: `role="dialog"` + `aria-modal` while open, a close button inside it, focus moved in, trapped and returned to the hamburger, the main column and the rest of the bar `inert`, and Escape left to a menu or dialog open on top of it. The page scroll lock is CSS (`:has`) instead of an inline `body` style, so it cannot leak.
- `message_scroller/1` `on_seen`: pushes `%{"message_id" => id}` for the last item once the reader has it in view (at the bottom, page visible, and the item itself rendered and inside both the scroll viewport and the window), so a host can advance a read cursor without acknowledging messages appended while the reader was scrolled up or the transcript was hidden. An id counts as reported only after the push succeeds: a push rejected while disconnected is retried on `reconnected`.
- `select/1` searchable: an option map's optional `keywords` list adds hidden search terms (e.g. a printed barcode), and Enter on an exact keyword picks that option over the first match, so a wedge scan into the search box selects it.
- `app_shell/1` `inset` (opt-in): the top bar and sidebar share one chrome colour, `--lantern-chrome` (from the host's `--background-chrome`, falling back to the sunken surface), and main becomes one rounded, bordered content panel on it. Hover inside the chrome steps to the border colour.
- A `data_table` inside a `card` drops its own border, radius and shadow (no card-in-card).
- `settings_page/1`, `settings_section/1`, `danger_zone/1`, `danger_zone_item/1` (`LanternUI.Components.Settings`): a settings page with a title, subtitle and optional `:tabs` (a `tabs_list`, so patch tabs such as `?tab=connection` keep state in the URL); two-column sections (title + description beside the fields, a right-aligned `:actions` Save) split by dividers (also when each section is wrapped in its own `<.form>`) and stacking below 48rem; and a bordered danger-zone list of destructive actions.
- `navlink/1` `:item` slot: child links make the navlink a collapsible `<details>` group, rendered open when `expanded` or a child is `active`. After mount the browser owns the open state, so a patch does not re-open a group the user closed.
- App-scale type tokens `text-micro` (10px), `text-footnote` (13px), `text-subhead` (15px), `text-headline` (17px), `text-display` (38px), each backed by a `--lantern-text-*` variable a host can override.
- `list_row/1` `subtitle`: an optional muted second line under the title; the row grows to two lines (`data-lines="2"`).
- `sortable/1` + `drop_zone/1` (`LanternUI.Components.Sortable`, `LanternSortable` hook): drag rows between lists of the same group (multi-select drags every `data-selected` row), drop on the landing area to append or between rows (`reorder`) to insert; pushes `%{ids, from, to, before_id}`. `drop_zone variant="target"` keeps the dashed drop shape with an accent border and fill.
- `price_grid/1` row headers stay pinned while the grade columns scroll; set `--lui-price-grid-bg` to the surface behind the grid.
- `price_cell/1`, `price_cell_group/1` and `price_grid/1` (`LanternUI.Components.PriceGrid`): priced, selectable permutation cells, a captioned wrapping row of them, and a rows x columns table (e.g. grading companies x grades). Selected cells take the accent fill and `aria-pressed="true"`.
- `row_menu/1`: the standard data-table row menu, a ⋮ trigger named "Row actions" with a 40px hit target that keeps a 32px row footprint. `ellipsis-vertical` icon.
- `:col` `hide_below` ("sm" 40rem, "md" 48rem, "lg" 64rem): drop a column when the table itself is narrower than the breakpoint.
- `lui-thumbnail-cell-text` / `lui-thumbnail-cell-sub`: the row-thumbnail recipe stacks a title and subtitle beside a fixed thumbnail slot.
- `time_series_chart` `variant={:hero}`: the headline chart look — full-bleed plot, no grid/axes/legend, a 2px line over a top-to-bottom gradient fill, a padded y-domain with run-off below the series, and a one-line value · date readout pinned above the plot. Single-series line/area charts keep the signed green/red split when no color is given.

### Fixed
- Native `select` keeps room for its caret at every `size` (the control-scale padding had removed it, so the caret overlapped the selected text in a narrow `size="sm"` select).
- Data-table overview stats no longer sit flush against the card edge and under the "Overview" header (the stats' negative margin assumed a padded body).
- Tables wider than their container fade the edge that hides more columns (scroll-driven; no fade when the table fits).
- The table empty state renders outside the horizontal scroll area, so it centres on the visible width on a phone.
- `:row_action` renders on each card in cards view, as it already did in list view.
- A thumbnail whose image fails to load shows the same placeholder as a missing image, and opens no preview.
- `data_table` `row_click` no longer crashes the LiveView in apps whose JSON library is not Jason: the command renders through `Phoenix.HTML.Safe` instead of `Jason.encode!`.
- Page strip: the actions keep room for one action and the More menu, so a long last crumb ellipsizes instead of running under the buttons on a phone.
- Show one chart-card empty message/action in place of its value, chart, and footer; keep time-series data tables screen-reader accessible without a visible disclosure by default. Add caller-controlled `baseline`/`y_min` and single-point line markers.
- Highlight the hovered bar without a vertical crosshair in bar, grouped bar, and stacked bar charts, including horizontal orientation; replace distorted SVG tooltip text with a clamped, token-styled HTML overlay.
- Fit time-series plots to measured container width at a fixed requested height, preserve native text size during resize, and skip colliding axis ticks.
- `use LanternUI` imports only documented function components. Public helpers remain available through their module names and no longer conflict with consumer-local functions such as `parse_date/1`.
- Align the app sidebar workspace header with the sticky page strip, use a shared page gutter and 28/32/36px control scale, and position expanded data tables below the token-sized strip at every viewport width.
- Exclude checkbox, radio, range, file, and hidden inputs from table-chrome control sizing so selection and native controls keep their expected dimensions.
- Align flush data-table edges with the surrounding page gutter; retain first- and last-cell padding inside those shared edges.
- Let users reopen the sidebar during expanded-table mode, keep that choice through LiveView patches, and restore it when leaving Expand. Collapsed-rail hover and keyboard-focus tooltips cover every nav item and the sidebar header slot.

### Visual changes
- Data-table Filters uses the small control scale (28px height, 14px icon) instead of the medium toolbar size; the control-size kitchen sink treats that trigger as sm inside the otherwise-md chrome row. Popovers fade+scale from the trigger over `--lantern-duration` (skipped under `prefers-reduced-motion`). First-frame stability measures the positioner, not the animating panel.
- The breadcrumb home crumb uses the outline house icon at the sidebar nav icon size (1.15rem) instead of the solid glyph.
- Segmented tabs now keep the active pill evenly inset inside the control at the 28/32/36px sizes, with quieter active chrome and consistent hover, focus, and disabled states.
- Data tables now keep table, list, and card views inside a single bordered card by default, with `bordered={false}` and the existing `flush` option for embedding. Added arbitrary collapsible `:overview` content while preserving `:stat`, and moved Expand to a labeled icon-only toolbar control.
- Floating panels stay hidden through their first Zag positioning pass, so popovers and menus appear anchored without a visible jump. Data-table filters now move from a short field list into a compact one-action editor; toolbar controls share the same quiet outline treatment. Expand is one icon-only control at the toolbar end.
- Data-table chrome now uses separate, quieter Filters, Display, and Views controls. Display supports column visibility and row density; filter fields are searchable; named views keep the existing LiveView event contract. Removed the active-filter count badge and the All-tab total when they repeat the visible chips or result count.
- Data-table saved views are supplied through `:view` slots; `available_views` continues to select layout modes, and the legacy string-valued `view` remains accepted for the active layout.
- Compact app-shell gutters now use the responsive `--lui-page-gutter` token for content, breadcrumb padding, and expanded tables, keeping those edges aligned at narrow widths.
- Standardize controls on shared 28/32/36px `--lui-control-h-*` sizes. Buttons map `xs`/`sm` to 28px, `md` to 32px, and `lg`/`xl` to 36px; icon buttons become square, with 10/12/14px horizontal padding, 14/16/18px icons, and 8px gaps. Fields, native and custom selects, comboboxes, textareas, chart settings, and table filters use shared font, padding, and 6px control-radius tokens; textarea padding is 10/12/14px. Small and medium tabs map to 28/32px with 4px segmented gaps and tighter inner radii. Switch rows gain 28/32/36px minimum heights and tracks become 16/18/20px. Badges retain their compact 18/20/24px component heights. Standalone table search, filter actions, expand controls, and chips use the 28px small-control scale; controls inside page-action, bulk-action, and table-toolbar rows use the 32px medium scale; pagination buttons become 32px square. Action-bar gaps and more triggers follow the shared tokens. Keycaps map to the 28/32/36px scale. Listed focusable controls change from the prior box-shadow ring to a 2px outline with 2px offset. Hosts can set `data-lui-control-scale="legacy"` on an ancestor to restore pre-scale metrics.
- Page-strip actions and table-chrome controls now use the 32px medium control height; narrow table toolbars wrap into rows, and bulk-action controls share that height. These defaults apply to every page strip and data table toolbar.
- An app-shell sidebar header now matches the page-strip row height when the slot is used. Expanded data tables sit below the app bar and strip, and flush table rows no longer extend past the page gutter.
- `data-lui-control-scale="legacy"` maps the new strip and table control sizing through the existing legacy control tokens. It preserves the shared strip/sidebar row alignment while restoring legacy control metrics.

### Added
- `<.page_shell home="/path" home_label="…" home_title="…">` and `<.breadcrumb home_label home_title>`: the leading home-icon crumb gets an accessible name and a native tooltip, and in `layout="strip"` it stays visible when the trail folds into the `…` menu.
- Standalone `<.kbd>` keycap badge primitive (`LanternUI.Components.Kbd.kbd/1`) and `<.kbd_group>` with `size` (`xs`, `sm`, `md`, `lg`), `variant` (`outline`, `subtle`, `solid`, `ghost`), `keys` list/string support with symbol mapping (`⌘`, `⇧`, `⌥`, `⌃`, `Esc`, etc.), and full theme token styling.
- Print styles for app-shell and table pages: hide interactive chrome and restore tables to natural document flow.
- Data table active-filter chips and an accessible Zag `Filters & view` popover. Popover filter changes stage until Apply; Reset and Clear filters are caller-labelable. Optional saved-view actions emit generic consumer events without adding persistence policy.
- Opt-in URL-owned expanded data tables (`expandable` / `expanded`) with query-preserving patches, Shift+E / Escape shortcuts, and a transient app-shell sidebar rail that leaves the saved collapse preference intact.
- Server-owned data-table all-matching selection via `all_matching?` and `excluded_ids`, with caller-translatable selection, select-all, and clear labels.
- Generic `<.media_tile>` container cell primitive with configurable aspect ratios, banner, overlay, caption, and footer slots, selectable/overlay hooks, skeleton loading and empty states, and `<.media_tile_grid>` companion (flicker #3669).
- Additive `<:sparkline>` slot and `data-tone` variant support to `<.stat_card>` and `<.stat_grid>`, reusing the existing `sparkline/1` primitive with semantic tone tinting.
- Generic `<.date_range_popover>` anchored popover component with standard presets (`7D`, `30D`, `90D`, `MTD`, `QTD`, `YTD`, `custom`), server-owned form change events (`date_range[preset]`, `date_range[start_date]`, `date_range[end_date]`, `date_range[compare_previous]`), comparison period toggle, validation error state, and date calculation/validation helper functions (`preset_range/2`, `comparison_range/2`, `validate_range/3`).
- Additive `time_series_chart/1` with signed line, area, points, stacked area, vertical/horizontal bar, grouped bar, comparison, and annotation geometry.
- `chart_card/1` composition slots and `chart_settings/1` native LiveView controls over the existing Popover.
- Shared-x chart interaction with a clamped tooltip, keyboard Home/End/Escape, an accessible data-table caption, and keyboard-only live announcements.
- Optional `time_series_chart/1` select and debounced hover events with raw x/series values, plus token-styled dashed reference lines for bar charts and accessible table text.

## [0.10.1] - 2026-10-08

### Added
- `page_shell` `layout="strip"` (opt-in). One solid row under the app bar: the
  breadcrumb trail on the left, the dismissible notice and the page actions on the
  right. It is sticky at the shell offset and hidden in print. Below ~40rem the
  trail keeps its last two crumbs and folds the rest into a `…` menu
  (`more_breadcrumbs_label`). The action tiers match the floating row. New token:
  `--lui-strip-h`.
- `app_shell` `:sidebar_header` slot (opt-in). Content above the nav groups, for an
  org or workspace switcher. On the icon rail it stays visible, so it should
  collapse to an avatar; style it with `.lui-app[data-collapsed]`.

### Upgrading from 0.10.x
Both additions are opt-in. Without `layout="strip"` and without `:sidebar_header`,
`page_shell` and `app_shell` render the same markup and behaviour as 0.10.0.

## [0.10.0] - 2026-10-08

### Upgrading from 0.9.x
Everything in this release is opt-in. Pages that do not use `page_shell`,
`action_bar`, `compact`, or the `promo` tone render as they did in 0.9.
- **Move pages to `<.page_shell>`, and pass ancestors only.** A 0.9
  `breadcrumb` list ends with the current page (`path: nil`). `page_shell` appends
  its `title` as the current crumb, so a reused list renders the current page
  twice. Pass the home and parent crumbs as `breadcrumbs` and the page name as
  `title`. Each crumb is a map with `label` and one of `navigate`, `patch`, or
  `href`; `path` is accepted as an alias of `href`. Page actions are `actions`
  descriptors. `docs/recipes.md` Block 1 is the full page. The sign-in page (Block 7)
  is not an app route and has no shell.
- **Tone backgrounds are opt-in.** `alert/1` keeps its 0.9 backgrounds. Pass
  `tone_slots` to use the `--lantern-tone-*-bg` slots, which apps define in their
  own theme. The action bar's notice always opts in, so apps that set these slots
  see them there. The `promo` tone is new in 0.10, so it always uses
  `--lantern-tone-promo-bg` and needs no opt-in.
- **`<.page_header>` warns at compile time.** It is marked `@deprecated`, so every
  call site gets a compiler warning. Builds with `--warnings-as-errors` fail until
  those calls move to `page_shell`. At runtime it also logs a deprecation warning
  once per node. Removal is planned for 1.0.
- **New lint rules can fail an app's lint CI.** Run `mix lantern.lint` and fix or
  baseline what it reports:
  - `hand_input` flags raw `<input>`, `<textarea>`, and `<select>`. Use `input/1`,
    `textarea/1`, and `select/1`. Hidden inputs are exempt (`type="hidden"` or
    `type={"hidden"}`).
  - `single_page_shell` flags repeated shells in one route region. Shells are
    separated by a branch when the text between them has a `case`, `cond`, `if`, or
    `unless` block, an `else`, a HEEx control tag, or a case arm. Two conditional
    shells (`:if=`) alone are read as an if/else pair. Other conditional shells,
    and shells in different files, are not compared.
  - Both rules read source text, not the AST. They do not follow a branch they
    cannot see, so a shell chosen by computed data is still one region.
  - To baseline existing code, list its files under `allow_rules` in
    `.lantern-lint.json`, for example
    `{"allow_rules": {"hand_input": ["lib/my_app_web/legacy/**"]}}`, or mark a line
    with a `lantern-lint:ignore` comment.
  - `page_header` is reported as `deprecated_component`.

### Added
- `page_shell/1`: one page identity per route. It renders the breadcrumb row
  (the last crumb is the current page), one visually hidden `h1`, the action
  row, and the page content. Its `data-page-*` attributes are the QA contract.
- `action_bar/1`: a floating, transparent action row. Every action renders twice,
  as an inline button and as an item in a "More" menu on the Zag menu, so the menu
  always lists everything. The `LanternActionBar` hook sets `data-promoted`
  (3, 2, or 1 by the bar's width), and CSS hides the inline copies past that count
  (container queries do the same without the hook). Nothing moves in the DOM. See
  `docs/behaviours.md`, "Action bar promotion".
- Optional dismissible notice on the action row: `notice`, `dismissed`, and
  `on_dismiss`. Dismissal sends `on_dismiss` with `%{"id" => notice_id}`; the
  server owns the state. Without `on_dismiss` the hook keeps it in localStorage.
- `app_shell` `compact` attr: opts the app chrome into the slim topline. The
  default layout is unchanged.
- Shell height tokens `--lui-topline-h`, `--lui-actionbar-h`, and `--lui-shell-h`
  (their sum). Component CSS uses them instead of literal pixels.
- `promo` tone on `badge` and `alert` (`data-tone` on alerts), with the semantic
  slots `--lantern-tone-*-bg` and `--lantern-accent-text`. No palette is shipped.
  The other tones' backgrounds apply only with `tone_slots` (see Upgrading).
- An empty page shell (no actions, no notice) renders no action row.
- Lint rules `single_page_shell` and `hand_input`. `.lantern-lint.json`
  `allow_rules` accepts `hand_input`.
- `test/qa/run.mjs` page-contract assertions for `ctx=page_shell` and
  `ctx=action_bar` in `LanternUI.QA.MatrixLive`.

### Changed
- `docs/recipes.md` blocks and recipes, the `lantern-recipes` and
  `phoenix-page-design` skills, and the consumer guide use `page_shell` instead of
  `breadcrumb_bar` plus `page_header`. The sign-in block is a card with a title.
- `LanternUI.Deprecated.warn/3` takes the version the component is removed in.
  `warn/2` keeps the 0.9.0 default. `llms.txt` names each deprecated entry's
  removal version.

### Deprecated
- `<.page_header>` is deprecated since 0.10; use `<.page_shell>`. Removal is planned for 1.0.
- `icon_button`, `segmented`, `progress_ring`, and `property_row` have been deprecated since 0.8.2. No removal is scheduled. Their runtime warnings still read "removed in 0.9.0", a stale wording tracked as a follow-up.

### Fixed
- `DeprecatedTest` no longer fails when another test's deprecation warning lands
  in its log capture (#3426). The assertion counts only the component under test.
- Select changes now update LiveView forms reliably when Zag renders the hidden control before its change callback, including controls associated with a form from overlay content. Client and controlled value changes emit `input` and `change` events.

## [0.9.0] - 2026-10-05

### Upgrading from 0.8.x
- **Breaking: grouped lists are gone.** `group_band`, `list_row group=` and the
  collapse behaviour are removed. Use one flat list with a status column and
  filter chips (see the "Grouped list" recipe, now a flat `data_table`). Run
  `mix lantern.lint`: it flags any remaining use.
- **Zag widgets load on demand.** Tooltip, popover, switch, radio group, dialog
  family (modal, alert dialog, sheet), menu/dropdown, accordion, slider, tabs,
  pagination and select now run on Zag state machines, loaded as separate chunks.
  Apps must serve the chunk files: either build with esbuild `--format=esm
  --splitting` and `<script type="module">` (flicker/skusync also need target
  es2020+), or serve `deps/lantern_ui/priv/static` `zag/` and `chunks/` with
  `Plug.Static`. The single-file `lantern_ui_hooks.standalone.js` still works with
  everything bundled. Details: `docs/behaviours.md`, "On-demand Zag chunk".
- **Look changes:** the `info` color is now blue (it used to follow the brand
  accent, so an info alert could look like an error); floating panels, dialogs,
  the command palette and the toast stack render in the browser top layer.
- **New, opt-in:** `shadcn` theme preset (`<Theme.theme preset="shadcn" />`),
  eight page blocks (`docs/recipes.md`), `stack/1`, `data_table` row links
  (`row_navigate`, `row_patch`, `row_click`), `llms.txt`, `mix lantern_ui.install_skills`.
- Apps pinned to a git ref of lantern-ui can switch back to `~> 0.9`.

### Added (Zag widget rollout)
- **Tooltip, popover, switch, radio group, dialog family, menu/dropdown,
  accordion, slider, tabs and pagination run on Zag** (flicker #3416, step 2A),
  in client mode and in server-driven (controlled) mode, with unchanged public
  attrs, native form contracts and the existing `open_dialog`/`lantern:dialog:*`
  events. Tabs arrow keys follow the manual-activation model (Enter/Space/click
  activate); the menubar stays on the legacy implementation.

### Fixed
- **Floating panels are no longer clipped, covered, or stranded** (flicker #3480).
  Select, searchable select, dropdown, menu, user menu, popover, tooltip,
  autocomplete, date picker, command palette, modal and sheet were clipped by a
  parent `overflow: hidden` / scroller / sticky bar, hidden under a dialog (their
  `z-index` 50 sat below the modal's 60), left behind by `transform` ancestors, or
  opened off-screen at the viewport edge. Root causes: Zag's popper defaulted to
  `position: absolute` inside the clipping ancestor; legacy hook panels had no
  size cap and a stale `min-width`; the Zag tooltip content was a second `fixed`
  box inside its positioner, leaving the positioned box 0x0 so flip/shift never
  saw its size; and every overlay stacked on bare page z-indexes. Now every panel
  lives in the browser top layer (`popover="manual"`, shown/hidden by the new
  `layer.js`), is positioned `fixed` against the viewport with flip + shift,
  gutter and viewport padding, is capped to the room on screen
  (`--available-height` / `--available-width`, scrolling inside), and follows its
  trigger on scroll, resize and LiveView patches. A panel opened from a dialog is
  above the dialog and does not close it; toasts are re-raised above panels.
  Dialogs themselves also enter the top layer, so a modal inside a `transform`ed
  or clipped ancestor still covers the viewport. Where the Popover API is missing
  the panels stay `position: fixed` on the new z-index ladder.
- `test/qa/run.mjs` re-runs the whole matrix (10 components x 16 layout contexts x
  1440/390 wide, real mouse events, `elementFromPoint` clip checks) against
  `test/qa/server.exs`; see the header of `run.mjs`.
- **Dialogs (`modal`, `alert_dialog`, `sheet`) no longer close on server patches,
  `phx-submit`, or the click after a patch** (flicker #3453). Three causes, all fixed:
  the hook closed a client-opened dialog whenever a patch arrived without
  `data-open` (and a controlled dialog dropped its `open` prop and emitted
  `on_change(open=false)`); it now follows the server only when `data-open` /
  `data-value` actually changed across the patch. LiveView replaced the Zag anatomy
  nodes on every patch (the server markup lacked Zag's ids), so the panel Zag's
  dismissable layer tracked was gone and the next click inside counted as outside
  and focus loss closed the dialog; the parts now render `dialog:<id>:<part>` ids
  so the nodes survive. Focus leaving the panel (LiveView blurs the field on submit)
  is no longer a dismissal; backdrop pointerdown and Escape still are. Forms with
  `phx-change` and `phx-submit` work with inline validation errors.
- **Select listbox matches its trigger.** The Zag listbox was `position: fixed`
  inside the positioner, so it shrank to its content (~100px under a 256px trigger)
  instead of taking the trigger's width and start edge.
- **`data_table` search no longer drops the other active filters.** A filter
  whose field also has a panel control (a status chip plus a status select) was
  rebuilt from the select alone, so a chip value the select could not show vanished
  on the first keystroke. The server now hands every non-search filter back to the
  chrome hook (`data-keep-filters`, each flagged `owned` when a panel control
  exists) and the hook drops one only when the reader changed or cleared its own
  control, or pressed Clear filters.
- **`mix lantern.lint` no longer reports `unknown_component` for the app's own
  components.** `<.name>` now resolves against sibling modules' `attr`/`slot`-declared
  functions, any function in a Phoenix.Component / LiveView / `use MyAppWeb, :html`
  module, and loaded `import`ed modules, as well as same-file defs. True unknowns still
  report with did-you-mean, deprecated lantern components still report, and
  `lantern-lint:ignore` works as before.
- **Hook `destroyed()` no longer throws when `mounted()` returned early.** A LiveView
  redirect destroys every hook; `LanternOverlay` (and the other hooks that keep a
  `cleanup`/`timers` list) iterated a list that was never created on roots without
  a trigger/panel, so the TypeError aborted the navigation and every `<.link navigate>`
  (e.g. sidebar items) did nothing. Cleanup lists are now optional-chained.

### Added
- Layering tokens in `lantern_ui_theme.css`: `--lantern-z-sticky`, `-sidebar`,
  `-appbar`, `-dropdown`, `-modal`, `-sheet`, `-popover`, `-tooltip`, `-toast`
  (low to high). Every `lui-*` `z-index` reads them.
- **`data_table` row links: `row_navigate`, `row_patch`, `row_click`.** Each takes a
  `row -> value` fn. `row_navigate`/`row_patch` (path) stretch one real anchor over every
  row in list and table views, so Enter, middle-click and open-in-new-tab work and
  checkboxes, buttons, menus and links inside the row keep their own clicks.
  `row_click` (a `Phoenix.LiveView.JS` command) is the non-link fallback, driven by the
  new `LanternRowClick` hook (ignores clicks on interactive children; Enter on the
  focused row). Block 3 of `docs/recipes.md` uses `row_navigate`.
- **Page blocks: 8 shadcn-style recipes** (flicker #3420, step 2). Whole pages
  that look finished, copied as one HEEx block built only from existing lantern
  components: app shell + sidebar nav + breadcrumb header, dashboard (stat
  cards, area chart, recent activity), flat index table (filter chips with
  counts, search, pagination, row click, empty state), detail with right
  inspector panel, settings (one form + save row per section card),
  create/edit form with validation errors, login, and confirm-destructive
  dialog plus empty/loading/error states. Recipe index at the top of
  `docs/recipes.md`, shared source in `test/support/blocks/`, render tests in
  `test/lantern_ui/blocks_test.exs`, `skills/lantern-recipes` points at the
  index, and every block renders in the default theme and the shadcn preset
  with light + dark screenshots in `test/fixtures/blocks_gallery/` (32 HTML +
  32 JPEG, full-page at 1000px wide).

- **Vertical-rhythm pass over the blocks** (flicker #3420, step 2 review).
  New `stack/1` layout primitive (`.lui-stack`, sm/md/lg gaps) so pages never
  depend on margin collapsing or host utilities for rhythm — the blocks use it
  for field groups, sections, and page columns. Also fixed: link-rendered
  `.lui-btn` no longer underlines, `.lui-list-row-leading` and
  `.lui-property-value` get their missing inner gaps, `.lui-card-foot` lays
  status text and actions on one row, and new `.lui-list-row-status` keeps
  status names in a fixed-width muted column. The blocks gallery fixture sets
  the host body font (`var(--lantern-font)`) so screenshots are truthful.

### Removed
- **BREAKING (`group_band` banned, removed in 0.9.0): grouped lists are gone.**
  `LanternUI.Components.GroupBand` and its registry entry, `list_row`
  `group=`, the `data-lantern-collapse` / `data-lantern-group` client collapse
  behaviour (and `data-lantern-collapse-scope`), the `.lui-group-band` CSS,
  and every mention in `docs/` and `skills/` are removed. The "Grouped list
  with toolbar" recipe is rewritten as one flat `data_table` with a status
  column and filter chips. Rule going forward: grouped tables and group
  headers are banned — one flat list, a status column on each row, rows
  ordered by status then recency, and counts preserved per row or in the
  filter chips.

### Added
- **Opt-in `shadcn` theme preset** (flicker #3420, step 1).
  `data-lantern-theme="shadcn"` on `<html>` (or via
  `<Theme.theme preset="shadcn" />`) maps lantern tokens onto shadcn's neutral
  vocabulary (background/foreground, card, popover, primary, secondary, muted,
  accent, destructive, border, input, ring, radius, chart-1..5, sidebar-*)
  light + dark, and moves proportions to the shadcn scale (h-9 default
  controls, h-8 sm, rounded-xl card, rounded-md badge, headerless table head).
  The default theme is unchanged. Gallery baseline (4 HTML + 4 screenshots,
  default/shadcn × light/dark) lives in `test/fixtures/shadcn_gallery/`.

- **Zag-driven select prototype** (flicker #3416, step 1). The non-searchable
  rich `<.select>` now runs a `@zag-js/select` state machine behind the same
  `LanternSelect` hook and `lui-*` styling: Zag owns open state, keyboard,
  type-ahead, and ARIA via `data-scope="select"` anatomy, shielded from morphs
  by `JS.ignore_attributes`. Client mode (default) keeps the hidden-`<select>`
  + `phx-change` form contract; `controlled` makes the server value truth;
  `on_change` / `on_change_client` fan value changes out. The Zag runtime ships
  as   `priv/static/zag/select.js`, loaded on demand — pages without a Zag select
  load no Zag code. `native` and `searchable` paths are unchanged (searchable
  stays on the legacy hook).
- **AI legibility package** (flicker #3415, step 2).
  `llms.txt` + `llms-full.txt` generated from the component registry, docs,
  and recipes (`mix lantern.llms`; CI fails when stale via `--check`),
  shipped in the Hex package and linked from the README. `priv/AGENTS.md`
  consumer rules template with starters per page type. New
  `mix lantern_ui.install_skills` copies `skills/` plus the rules block
  (catalog rendered from the live registry) into a consuming app —
  idempotent, `--force` to overwrite skill edits. `mix lantern.lint` now
  also fails on grouped-list markup, hand-rolled tables/buttons, deprecated
  components, and unknown component/attr names with did-you-mean hints
  (backed by `LanternUI.Deprecated`, the single source for overlaps with
  eval evidence). Rule-scoped `allow_rules` config for component internals.
  Eval prompts/inventory aligned to the non-deprecated APIs (no history
  rewrite: `eval/results/baseline-2026-10-03.md` stands).
- **Split, minified JS bundle with shared floating-ui.** `npm run build` now
  emits minified `lantern_ui_hooks.js` + `chunks/` (floating-ui, imported by
  both entries — no longer duplicated) + `zag/select.js` (+86KB raw / +28KB
  gzip, fetched only on `data-zag` pages). `lantern_ui_hooks.standalone.js`
  (~184KB / ~54KB) keeps the single-file fallback with everything inlined.
  Apps get the lazy behaviour by building `esm` + `--splitting` and serving
  `app.js` as `type="module"` (see docs/behaviours.md); `iife` apps keep
  working with Zag inlined until they switch.

## [0.8.7] - 2026-09-30

### Added
- **Stacked toast deck and Phoenix flash bridge** (`toast_group`, `send_toast/4`).
  Toasts expand on hover or focus, pause timers while expanded or the document is
  hidden, support an optional LiveView action, and render `:info`/`:error` flashes.

### Fixed
- **`area_chart` and `line_chart` value axes start at zero for non-negative
  data and use whole-number ticks for integer series.** A series of zero counts
  drew a `-1..1` axis with fractional ticks; it now draws `0..1`. An area's
  baseline is zero unless the data goes below it. `Geometry.nice_ticks/4` takes
  an `integer: true` option, and a flat non-negative range no longer widens
  below zero.

## [0.8.6] - 2026-09-21

### Changed
- **`data_table` list/cards no longer require `:col`.** A page that only
  supplies `:list_item` or `:card` compiles and renders that view. `:col`
  remains how the table view is declared.
- **`.lui-dt-viewtoggle` only renders when two or more views are available.**
  No `:col` means table is not a view, so a list-only page has no switcher.
  Pass `views={["list"]}` to pin a page that still declares `:col`. When both
  `:list_item` and `:card` are present, table still drops out so the switcher
  stays two-way. (flicker #2913)

## [0.8.5] - 2026-09-21

### Fixed
- **`data_table fill` pins pagination in list and cards views.** Fill previously
  only made `.lui-table-wrap` the scroll region, so a grouped list (`group_band`
  + `:list_item`) grew and pushed pagination below the fold. `.lui-dt-list` and
  `.lui-dt-cards` now take the remaining height and scroll internally; chrome
  and pagination stay pinned. `app_shell` also drops the 4rem main gutter when a
  fill table is nested (not only a direct child). (flicker #2912)
- **`data_table` cards view honours `:empty`.** List and table already rendered
  the slot; cards always fell through to "Nothing here yet", so an index that
  defaults to cards dropped its empty-state CTA. (flicker #2911)

## [0.8.4] - 2026-09-21

### Fixed
- **`group_band` collapse hides `data_table` list-item wrappers.** Collapse
  used to walk only the band's parent `children`, so a `list_row` inside
  `data_table`'s `:list_item` wrapper hid just the head row and left the rest
  of the group painted. The hook now queries `[data-lantern-group]` inside
  the closest `data-lantern-collapse-scope` (else `.lui-dt-list`, else the
  parent) and hides each match's outermost wrapper that does not contain the
  band. `.lui-dt-list-row[hidden] { display: none }` so author `display: flex`
  cannot beat UA `[hidden]` (flicker #2895).

## [0.8.3] - 2026-09-20

### Fixed
- **`group_band` collapse actually hides its rows.** `LanternCollapse` sets
  `hidden` on each `list_row` in the group, but `.lui-list-row { display: flex }`
  out-specified the UA `[hidden]` rule, so collapsed rows stayed painted.
  `.lui-list-row[hidden] { display: none }` (flicker #2894, found via
  lantern-demo#2).

## [0.8.2] - 2026-09-20

### Changed
- **Dense-app primitives fold into existing components (flicker #2890).**
  Five 0.8.0 names were reskins of library components that already existed.
  The old functions remain as deprecated aliases for this release and are
  removed in 0.9.0. Each alias logs a one-per-node warning.

  | Before | After |
  |---|---|
  | `<.icon_button label="Filter" kbd="F">` | `<.button size="icon" variant="ghost" label="Filter" kbd="F">` |
  | `<.progress_ring value={7} max={19}>` | `<.progress shape="ring" value={7} max={19}>` |
  | `<.segmented id="scope" value={@scope}><:segment>` | `<.tabs_list id="scope" variant="segmented" active_tab={@scope}><:tab>` |
  | `<.property_row label="Repo">` | `<.description_list layout="dense"><:item label="Repo">` |

  `button` gains `label` / `kbd` (tooltip wrap on `icon-*` sizes). `progress`
  gains `shape="ring"` (value/max, completed/scope, thicker value stroke and
  `border-strong` track). `tabs_list variant="segmented"` gains the pill
  border, optional `id` + `LanternTabs` arrow keys (`LanternSegmented` is the
  same hook), and `role="radiogroup"` when passed. `description_list` gains
  `layout="dense"` for the inspector rail. `side_panel_toggle` is implemented
  through `button/1`. Docs, recipes, and skills use the consolidated names.

### Added
- **`group_band` client-side collapse** via `group=` and the
  `data-lantern-collapse` behaviour. Click / Enter / Space toggles
  `data-collapsed` on the band and `hidden` on siblings with matching
  `data-lantern-group` (`list_row` `group=`). Compose with
  `data-lantern-persist` using the same key so the collapsed set survives
  LiveView patches. CSS rotates the down chevron when collapsed. (flicker #2888)

### Deprecated
- `icon_button/1`, `progress_ring/1`, `segmented/1`, and `property_row/1`.
  Use the after column above. Removed in 0.9.0.

### Fixed
- **`icon_button` tooltips rendered open.** `.lui-icon-btn-tip .lui-tooltip`
  (`display: inline-flex`) out-specified `.lui-tooltip[hidden]`, so every
  icon-button tip was visible on load. The override is now scoped to
  `:not([hidden])`. (flicker #2889)

## [0.8.1] - 2026-09-20

### Added
- **`state_glyph` `kind="sync"` and `kind="source"`** — sync states
  (`syncing`, `live`, `failed`, `empty`) and source kinds (`repo`, `doc`,
  `ticket_memory`, `upload`), plus flicker-shaped `sync_glyph/1` (`state=`)
  and `source_glyph/1` (`source=`). Unknown sync values draw `empty`;
  unknown source values draw `doc`. (flicker #2882)
- **`state_glyph` `kind="run"`** — a generic CI/pipeline set (`queued`,
  `claiming_env`, `running`, `verifying`, `passed`, `failed`, `blocked`) plus
  a flicker-shaped `run_glyph/1` alias (`state=`). Unknown values draw
  `queued`. Token-tinted like the status and priority sets.
- **Recipes page + `lantern-recipes` skill.** Kitchen-sink copyable HEEx for
  Linear-shaped pages — list row, grouped list, record rail, 3-column inbox,
  project overview, icon toolbar, capacity strip — built only from lantern
  components and sourced from flicker #1404 / #1407 / #1408. Showcase:
  [docs/recipes.md](docs/recipes.md).

## [0.8.0] - 2026-09-20

Dense-app primitives, compact type/grey scale, and the esbuild hooks
pipeline land together. The old zero-dependency unbundled-hooks goal is
retired (`@floating-ui/dom` is inlined in the committed bundle; consumers
still import `priv/static/lantern_ui_hooks.js` with no JS toolchain).
`text-foreground-softer` is a deprecated alias of `-soft`.

### Added
- **Dense-app primitives — Linear-shaped rows, rails, and glyphs (flicker #2861).**
  Eight components extracted from the flicker tickets/suggestions/hub pages:
  `list_row/1`, `group_band/1`, `inspector/1` + `property_row/1`,
  `icon_button/1`, `segmented/1`, `state_glyph/1` (with flicker-shaped
  `status_glyph/1` / `priority_glyph/1` aliases), `progress_ring/1`, and
  `side_panel/1` + `side_panel_toggle/1`. The progress ring keeps a visible
  muted track and a thicker value stroke, so 7/19 no longer reads as an empty
  circle. `LanternSidePanel` persists open/closed in localStorage (default
  open ≥1280px); `LanternSegmented` handles arrow-key activation. Showcase:
  [docs/dense-app.md](docs/dense-app.md).
- **esbuild hooks bundle + data-attribute behaviours.** `lantern_ui_hooks.js` is
  authored in `assets/js/` and bundled to `priv/static/` (`npm run build`).
  `@floating-ui/dom` is the first JS dependency and is inlined, so the consumer
  import path is unchanged. Markup-only behaviours: `data-lantern-list-nav`
  (j/k, arrows, Home/End, Enter) and `data-lantern-persist="<key>"`
  (localStorage open/collapsed, failures swallowed). See `docs/behaviours.md`.
  The old “zero JS dependencies / unbundled ESM” goal is retired; consumers
  still do not need a JS toolchain.
- **Compact type scale + four grey roles, with `mix lantern.lint`.** Dense UI
  now has named sizes (`text-meta` 11px, `text-caption` 12px, `text-mono-meta`)
  instead of `text-[11px]`. Grey roles are `text-foreground` (primary),
  `-soft` (labels), `-softest` (timestamps and ids), and `text-muted-foreground`
  (disabled / placeholder). `text-foreground-softer` is a deprecated alias of
  `-soft` so existing markup keeps compiling. `mix lantern.lint` fails
  arbitrary `text-[Npx]` / `w-[Npx]` / palette colors / page-local hex greys
  in consuming apps; allowlist via `.lantern-lint.json` or
  `lantern-lint:ignore`. See `docs/scale.md`.
- **`--lui-waterfall-active` token — the color of in-flight waterfall bars.**
  Defaults to `--lantern-accent`, so nothing changes for existing hosts. A host
  whose accent resolves near danger red (flicker's orange-red) overrides it so
  a healthy running phase never renders in the failure color at a glance.
- **`waterfall/1` + `waterfall_lane/1` — horizontal spans on one shared axis.**
  Rail column, a ruler drawn once, and lanes whose bars are positioned by
  caller-supplied percentages of a common axis. This is deliberately NOT a mode
  of `timeline/1`: that component is a vertical sequence sized by content, and
  a waterfall is horizontal and sized by duration, so one component holding
  both would have to choose which of the two its status, spacing and rail
  meant. Gridlines are one layer under the lanes rather than per-lane copies —
  an earlier cut inherited ticks through process state and, because HEEx defers
  slot evaluation, a second waterfall on the same page drew its axis over the
  first one's lanes. A lane with no position on the axis is `queued` and
  renders dashed at the right edge; it is never given a fabricated `left`. The
  lane glyph is a `:icon` SLOT rather than an icon name: the first cut rendered
  a name through the library's own curated set, and flicker — which has its own
  heroicon pipeline — crashed on `Map.fetch!` for a name that set does not
  carry. A shared component does not get to dictate the host's icon vocabulary.
- **`log_view/1` + `log_line/1` — command output with a timestamp gutter.**
  Monospace lines with a `channel`, per-line severity banding on a colored left
  edge, trailing `meta`, and an optional `:detail` disclosure. The scroll box is
  the root, so a long line scrolls inside the component instead of pushing the
  document sideways, and cells are placed by explicit `grid-column` so a line
  missing its timestamp does not slide its body out of the column. Severity is
  also announced via an sr-only word, so it is never carried by color alone;
  `:neutral` announces nothing, because labelling every ordinary line is noise
  in a 400-line log. This exists because build and job output kept landing in
  read-only code *editors* across the portfolio, which offer a caret and a
  selection model for content nobody can edit.

- **Public agent skills.** Added canonical skills for authoring LanternUI
  components, migrating Phoenix applications onto LanternUI, and designing
  consistent LiveView pages without private portfolio paths or policy.

### Fixed
- **An unknown `<.icon>` name no longer 500s the page.** `icon/1` used
  `Map.fetch!/2`, so a typo'd or renamed key raised a `KeyError` and took the
  whole page down. The `values:` attr check does not cover this — it is a
  compile-time check on literal names, and a dynamic `name={@var}` reached the
  lookup unchecked. It now renders the `<svg>` with no path (the layout keeps
  its box) and logs a warning naming the offending key, so a content mistake
  degrades instead of becoming an outage. (flicker #1345)
- `log_view/1` and `waterfall/1` now contain their absolutely-positioned
  `.lui-sr-only` labels (`position: relative`). Without it those labels resolve
  against the initial containing block, and a scrolled log inflated the
  DOCUMENT scroll height — the host app grew a second scrollbar that dragged
  its sidebar and header off screen.
- **Sortable data-table headers now expose `aria-sort`.** The sort state was
  carried only by a `↑`/`↓` glyph, so a screen-reader user could not tell which
  column was sorted or in which direction. The `<th>` — the cell, as ARIA
  requires, not the inner sort link — now carries `aria-sort="ascending"`,
  `"descending"`, or `"none"`, derived from the component's existing sort state.
  Non-sortable columns carry no `aria-sort` at all.
- **`<.button navigate={...} disabled>` is now actually disabled.** An `<a>` has
  no `disabled` attribute, so the link branch rendered a `data-disabled` that
  nothing consumed: the control stayed clickable, focusable, and announced as a
  perfectly ordinary link. It now also carries `aria-disabled="true"` and
  `tabindex="-1"`, and `.lui-btn[data-disabled]` gets the same dimming plus
  `pointer-events: none` as `.lui-btn[disabled]`.
- **Sheet dismissal now runs `on_close` JS commands (flicker #1357).** Close
  button, backdrop, Escape, and programmatic dismissal all execute the command.
- **The app shell breadcrumb bar now sits flush under the appbar.** Removed
  extra top padding above the sticky breadcrumb bar when it is the first element
  of the main column; the bar's own padding is retained.
- **A menu item can now be a link (flicker #1331).** `menu_item/1` renders a
  `<button>` unless given `navigate`, `patch` or `href`, in which case it
  renders a `<.link>`. Both keep `role="menuitem"` and `tabindex="-1"`, which is
  what the hooks' roving-focus model selects on, so the keyboard contract is
  unchanged. `disabled` on the link variant becomes `data-disabled` +
  `aria-disabled`, since anchors have no `disabled` attribute — the hooks' item
  query already skips both.

  `breadcrumb_bar/1` and `app_shell/1`'s action slots forward `navigate` /
  `patch` / `href` to the folded item. **This closes a silent failure:** a
  folded entry renders from the slot ATTRS, not the slot body, and the slot
  carried no destination — so an action whose inline button navigated became a
  menu item with no click target. It rendered, it was clickable, and nothing
  happened. Reported in flicker as "none of the items in the action dropdown are
  opening"; it affected every navigating entry past `:max_inline`.

### Added
- **Chat kit components (flicker #1358).** Added `avatar/1`, `message/1`, and
  follow-aware `message_scroller/1` with `message_scroller_item/1`, including
  token-only styling and the `LanternMessageScroller` hook.
- **`data_table/1` gains a `list` view (flicker #1202).** Third view alongside
  `table` and `cards`: a headerless index row for resource lists (projects,
  apps, databases). Opt-in via a `:list_item` slot (mirrors `:card`); the
  toolbar, search, filters, sort controls, and pagination stay. Each row
  places slot content left and optional `:row_action` trailing right without
  wrapping the row in an anchor so actions stay independently clickable.
  View toggle shows a list option only when `:list_item` is given. Callers
  without `:list_item` render as before.
- **`resource_list/1` + `resource_list_item/1` — simple resource index
  (flicker #1202).** Compound list for pages that show a handful of resources
  (projects, apps, databases, buckets) without data-table machinery. `layout`
  is `:list` (full-width rows, hairline separators between items) or `:grid`
  (auto-fill card grid). Optional `navigate`/`patch`/`href` makes the whole
  row the link hit target; trailing slot holds badges/meta. Host owns any
  list/grid toggle; no search, sort, pagination, or JS. No Fluxon equivalent.
- **`timeline/1` + `timeline_item/1` — vertical event sequence with a marker
  rail (flicker #1202).** Ordered list of steps: status dot (or optional
  icon), title, state label, preformatted `at` timestamp, and optional body.
  `status` paints the marker via `data-status` (`done`/`active`/`pending`/
  `danger`/`neutral`); the state `label` always renders as text so items stay
  legible in grayscale. Connector lines between markers hide on the last item
  via CSS `:last-child`. Pure presentational CSS, no JS. No Fluxon equivalent.
  Additive shapes: `:detail` slot wraps title/label/at in a native
  `<details>`/`<summary>` disclosure (`open` for initial state); 
  `label_position={:leading}` (set on `timeline/1`, overridable per item)
  places `at` in a fixed-width column left of the rail (`--lui-timeline-label-w`);
  `:marker` slot replaces the dot/icon (e.g. avatar). Unused options leave
  existing markup unchanged.
- **`breadcrumb_bar/1` gains an `:actions` slot (Linear action bar, flicker #1202).**
  Trail left, actions right-aligned on the same sticky chrome. The first
  `:max_inline` entries (default 2) render as quick buttons; everything after
  that folds into a More menu built on the existing APG `menu/1` (no new JS).
  The cap is fixed rather than width-based, because a responsive cap has to hide
  an inline button that is not in the menu, which makes that action unreachable
  at narrow widths. Without `:actions`, markup is unchanged. `app_shell/1`
  exposes the same region through optional `:breadcrumb_actions` so the slot
  chrome stays consistent with `breadcrumb_bar/1`.
- **`command/1` — command palette (⌘K dialog).** Modal combobox over a listbox,
  modelled on shadcn's Base UI `command` and built on the same dialog runtime as
  `modal/1` (`LanternUI.open_dialog/1` / `close_dialog/1`, focus trap, scroll
  lock, Escape/backdrop dismissal), plus a global Meta/Ctrl+`hotkey`. Parts:
  `command_group/1`, `command_item/1` (with `:icon` / `:description` /
  `:shortcut` slots), `command_empty/1`, `command_separator/1`,
  `command_shortcut/1`. Keyboard: ↑/↓/Home/End move the highlight, Enter
  activates, Escape closes; focus stays in the input and the highlight is
  published with `aria-activedescendant`.

  **Filtering is the consumer's.** The component renders exactly the items it is
  handed and pushes the query upward, so a LiveView can answer from a database
  or a search index — there are no client-side match knobs.

  **Safe to mount globally.** The `LanternCommand` hook pushes `on_search`
  (`%{"query" => query}`, debounced) and `on_select` (`%{"value" => value}`)
  itself, so the palette renders no `<form>` and carries no `phx-change` /
  `phx-submit`; event names default to the `command_*` namespace. A global
  component with a generic `phx-change="search"` makes a host app's own
  `element("form")` and `form[phx-change="search"]` test selectors ambiguous —
  this one cannot. An item that carries its own `phx-click` does not also push
  `on_select`, so per-item bindings are never double-fired. No Fluxon
  equivalent.
- **Skeleton variants + labeled status.** `skeleton/1` gains
  `variant="block|text|circle"` (rendered as `data-variant`) and an opt-in
  `label` that wraps the placeholder in a polite `role="status"` region with a
  visually hidden label. Bare `<.skeleton />` renders as before; reduced motion
  still disables the pulse. (flicker #1026)
- **`scroll_area/1` — themed scrollbar wrapper (flicker #1024).** Pure CSS over
  native overflow scrolling (no JS hook): `scrollbar-width`/`scrollbar-color`
  plus `::-webkit-scrollbar`, themed via `--lantern-scrollbar-thumb`/`-track`/
  `-size` with token fallbacks. `orientation` picks the scroll axis; `label`
  renders a focusable, keyboard-scrollable `role="region"` per the WAI-ARIA
  guidance for scrollable containers. No Fluxon equivalent.
- **`slider/1`** — single-thumb slider on the WAI-ARIA APG slider pattern
  (flicker #1023). `field`/`name`/`value` form surface like the other form
  controls, with the value in a hidden input so `phx-change`/submit behave
  natively. The `LanternSlider` hook owns pointer drag plus Arrow/Home/End/
  PageUp/PageDown stepping on the `role="slider"` thumb; `value_text` templates
  `aria-valuetext` (e.g. `"{value}%"`). No Fluxon equivalent.
- **`menu/1` + `menubar/1` — the WAI-ARIA APG menu-button and menubar
  patterns** (`menu_item`, `menu_separator`, `menubar_menu`; no Fluxon
  equivalent). Clean-room from the APG: the component owns the trigger button
  so `aria-haspopup`/`aria-expanded`/`aria-controls` are always wired, the
  popup is a trigger-labelled `role="menu"`, and the `LanternMenu` /
  `LanternMenubar` hooks run the full keyboard model on the shared overlay
  primitives — wrapping ArrowUp/Down, Home/End, roving tabindex, Escape back
  to the trigger, and horizontal ArrowLeft/Right across menubar entries that
  carries an open submenu along.
- **jsdom-backed hook tests (`npm test`).** `test/js/helpers/dom.mjs` mounts a
  hook from `priv/static/lantern_ui_hooks.js` against a real DOM with spies for
  `pushEvent`/`pushEventTo`, so client behaviour can be asserted directly
  instead of inferred from rendered HTML. `test/js/command_hook_test.mjs` covers
  the palette end to end: visibility across LiveView patches, event targeting,
  the keyboard model, the debounce, and the empty state. `mix test` and
  `npm test` are both run by CI. jsdom is a devDependency of a private
  `package.json`; the Hex package is unchanged and still ships a
  dependency-free hooks module.

### Fixed
- **`command`: search and selection were completely broken (stack overflow).**
  `LanternCommand` defined `push` twice. JavaScript keeps only the last
  definition in an object literal, so the `pushEvent`/`pushEventTo` router added
  for LiveComponent support was silently unreachable and the surviving method
  recursed into itself — every keystroke past the debounce threw
  `RangeError: Maximum call stack size exceeded`, and `on_select` never
  reached the server either. The router is now `pushTo/2` and the search push
  is `pushSearch/0`. A bundle-wide test fails on any duplicated hook method,
  since nothing else — not `node --check`, not the compiler, not a render
  test — reports one.

### Changed
- **Breadcrumb + page_header density cut ~3×.** Trail is 0.6875rem with 0.75rem
  icons and a ~1.35rem sticky bar; page title is 0.9375rem with minimal margins.
  `app_shell` main drops top padding when a breadcrumb strip is present. Saves
  vertical real estate without changing the goprint home/chevron structure.
- **Breadcrumb matches goprint chrome.** Leading optional `home` link (house
  icon), chevron separators by default (text `separator` still available),
  compact 0.8125rem labels. Sticky `breadcrumb_bar` no longer uses a negative
  top margin under `app_shell` (that was clipping titles). `page_header` title
  is body font at 1.125rem with normal casing — not brand-display caps.

### Changed
- **Breadcrumb chrome is layout-owned and compact.** `app_shell` gains a
  `:breadcrumb` slot that renders a sticky `lui-app-breadcrumb` region under
  the appbar (goprint-style density). New `breadcrumb_bar/1` exposes the same
  chrome for hosts that still own their outer shell; `page_header/1` is the
  matching compact title row. `<.breadcrumb>` now also accepts an `items`
  list of `%{label:, path:}` maps (product app chrome) in addition to the
  existing `:item` slots, and the trail defaults to a tighter separator/`sm`
  type size.

### Added
- **`meter`** (flicker #1025) — semantic `role="meter"` for scalar measurements
  within a known range (APG Meter pattern), distinct from `progress` (task
  completion). `aria-valuenow/min/max`, optional `aria-valuetext`, sizes, and
  optional `low`/`high`/`optimum` thresholds that color the fill via
  `data-state` (optimal/suboptimal/critical). Pure CSS, no JS. No Fluxon
  equivalent.
- **`nav_item` now nests (Fluxon-parity expandable nav) via a `:subnav` slot.**
  Pass a `:subnav` of nested `nav_item`s and the item becomes a toggle with a
  chevron over a `grid-rows`-based slide panel, opened/closed client-side with
  `JS.toggle_attribute` on `data-expanded` — the same expandable pattern Fluxon's
  `navlink` used, now built into `app_shell`'s `nav_item`. `expanded` sets the
  initial open state (e.g. `expanded={@in_this_section?}`); the subnav is hidden
  on the collapsed icon rail.

### Fixed
- **`app_shell/1` gets a real mobile navigation drawer.** Below 768px the
  sidebar used to flatten into a horizontal scrolling strip under the app bar,
  which is unusable once the nav has more than a handful of items — group labels
  were dropped and everything else had to be side-scrolled through a ~3-item
  window. It is now an off-canvas drawer behind a hamburger in the bar, over a
  scrim, with the full grouped nav and labels. It closes on scrim click, Escape,
  widening past the breakpoint, and on tapping a nav item — so a `navigate` link
  no longer leaves the drawer covering the page it just went to. The collapsed
  icon-rail rules are now scoped to `min-width: 769px`, so a persisted
  `data-collapsed` no longer strips the labels (or the `:subnav` chevrons) out
  of the mobile drawer.

- **`app_shell`: a full-height `data_table fill` no longer leaves a ~4rem dead
  band at the bottom.** `.lui-app-main`'s 4rem bottom gutter is sized for
  scrolling content; under a `.lui-datatable-fill` panel it sat *below* the table
  so the pinned pagination stopped ~64px short of the viewport. When main directly
  holds a fill table, the bottom gutter now matches the sides (1.5rem), so the
  table reaches the bottom with a balanced inset.

### Added
- **`accordion/1` + `accordion_item/1` — a headless-driven, WAI-ARIA APG
  accordion with the Fluxon 2.3.1 public API.** A Fluxon call migrates by
  changing only `use Fluxon` to `use LanternUI`: container `multiple`,
  `prevent_all_closed`, and `animation_duration` options; item `expanded` and
  `icon` options; required `header`/`panel` slots with slot classes; optional
  generated ids; and global attrs are supported. The namespaced
  `LanternAccordion` hook owns open/close and the APG keyboard model
  (`Enter`/`Space` toggle, `ArrowUp`/`ArrowDown`/`Home`/`End` between headers).
  Nested accordions are isolated; client state and focused headers survive
  generated-id LiveView patches/reconnects; the sole required-open trigger is
  exposed as `aria-disabled`. Panels stay in the DOM (`hidden`) so ARIA idrefs
  always resolve and collapsed content leaves the tab order + a11y tree. The
  chevron respects both `animation_duration` and `prefers-reduced-motion`. Passes the ARIA conformance
  gate. Implemented **clean-room** from the public Fluxon API facts and W3C
  WAI-ARIA APG; no commercial Fluxon or Chelekom expression copied (see
  `docs/upstreams/chelekom.md`, flicker #921).
- **`skeleton`** (flicker #1029) — a standalone CSS-only decorative loading
  placeholder with class/style/global attribute passthrough, token-driven
  color and radius, a visible default geometry, and reduced-motion-safe pulse.
- **`stat_card` / `stat_grid`** (flicker #1009) — standalone, responsive KPI
  summaries extracted from DataTable's existing overview stat renderer. Cards
  support label/value plus optional subtitle, host heroicon, navigation target,
  and merged classes; unlinked cards use non-interactive semantics and long
  values wrap safely. An empty slot-driven grid emits no wrapper. DataTable now
  delegates its `:stat` structure and appearance to the same renderer.

### Changed
- **`nav_item` icons accept host heroicons (`hero-*`), not just lantern's icon
  set.** `icon="chart-bar"` still renders a lantern inline SVG, but `icon="hero-home"`
  now renders as the host's CSS-mask span (the same convention Phoenix apps use for
  `<.icon name="hero-…">`) so an app can migrate its hand-rolled sidebar onto
  `app_shell` + `nav_group`/`nav_item` while keeping its own heroicons — lantern
  doesn't have to own every glyph (it has no `home`/`cog`). The mask span is
  constrained to lantern's icon size via a marker class that out-specifies the
  `.hero-*` size regardless of stylesheet order. Requires the host's heroicons CSS
  to be loaded (already true in the target apps).
- **`app_shell` main is now a bounded, independently-scrolling region on desktop
  — so `data_table fill` works inside it.** Previously `.lui-app` was
  `min-height: 100vh` (whole-page scroll) and `.lui-app-main` had no height/flex,
  so a `.lui-datatable-fill` child had no bounded parent to fill: full-height
  tables with pinned header/overview/pagination silently didn't fill. Now, at
  `min-width: 769px`, `.lui-app` is viewport-height with `overflow: hidden` and
  `.lui-app-main` is a `box-sizing: border-box` flex column of height
  `calc(100vh - appbar)` with `overflow-y: auto`. Normal pages scroll inside main
  exactly as before (the bar is already `position: fixed`); a fill table now fills
  the height and pins its chrome. Mobile (≤768px, sidebar becomes a strip) keeps
  natural page scroll. This unblocks migrating apps off hand-rolled shells onto
  `app_shell` without losing full-height tables.

### Fixed
- **`data_table fill` now pins the column header.** In fill mode the table body
  is the scroll region, but nothing in `lantern_ui.css` was sticky — so on any
  list taller than the viewport the `<thead>` scrolled away with the rows and
  you lost the column labels (and the sort controls) exactly when a long list
  makes them matter most. The header/chrome/overview/pagination already stayed
  pinned; only the column header was lost. `.lui-th` is now `position: sticky`
  inside a fill-mode scroll region. Because `.lui-table` uses
  `border-collapse: collapse` the border belongs to the table rather than the
  cell — a sticky `th` therefore drops its `border-bottom` on scroll — so the
  hairline is redrawn as an inset shadow. Scoped to fill mode; default tables
  are unchanged.
- **`lantern_ui_compat.css` now defines the `--lantern-*` component tokens.**
  The file's docs said to import it *instead of* `lantern_ui_theme.css` and that
  it "themes LanternUI for free", but it only defined the Fluxon host tokens —
  never the `--lantern-*` values the components actually read. Following the
  documented path left every `--lantern-*` undefined, so components rendered
  with square corners (no `--lantern-radius`), no surfaces/backgrounds (no
  `--lantern-surface`), and broken dropdowns. Every migrating app hit this and
  had to hand-vendor the bridge (flicker did; enventory/skusync/goprint/foodfeed
  forgot and shipped broken styling). compat.css now carries the bridge, so
  `import compat` alone themes the components. Backward compatible — an app's own
  `--lantern-*` overrides declared after the import still win.

### Changed
- **`use LanternUI, only:/except:`** now accepts Fluxon-style `function: arity`
  pairs in addition to component-key atoms — so a host can drop a single
  colliding function (`use LanternUI, except: [icon: 1]`) instead of a whole
  module. Enables clean drop-in over apps that already define `icon`, etc.

### Added
- **`alert_dialog`** (flicker #1028) — semantic destructive confirmation composed
  on the existing `LanternModal` runtime. Requires title, description, cancel,
  and action slots; wires `alertdialog` label/description idrefs, focuses the
  cancel control first, ignores outside clicks, and retains Escape dismissal,
  focus trapping, and trigger-focus restoration.
- **`progress`** (flicker) — determinate + indeterminate progress bar / meter (sizes, semantic colors, optional shimmer), pure CSS.
- **`color_input`** — native color picker (Fluxon parity): a real
  `<input type="color">` styled as a swatch plus a read-only hex readout,
  no JS. Standard field chrome (label/sublabel/description/help/errors),
  FormField-aware, `size` xs–xl. Accepts the `name`/`value`/`label` surface
  the playground theme editor already uses.
- **`autocomplete`** (flicker #892, #1027) — static and async typeahead (Fluxon
  2.3.1 public API parity): local contains/starts-with/exact matching or debounced
  LiveView `on_search`, loading and custom empty states, nested option groups,
  rich option/header/footer/affix slots, clear/open-on-focus modes, and
  active-descendant keyboard/ARIA behavior. FormField-aware over a hidden value
  input; selected labels and focus survive result patches. `LanternAutocomplete`
  hook.

### Added
- **`navlist` / `navheading` / `navlink`** (flicker #890) — standalone
  structured nav (Fluxon parity): navlist with optional heading, navlink that
  renders a link (navigate/patch/href) or button, active state + optional icon.
- **`loading`** (flicker #891) — spinner (Fluxon parity): variants
  `ring` / `dots-bounce` / `dots-fade` / `dots-scale`, sizes xs–xl,
  `role="status"` + sr-only label, reduced-motion aware.

### Added
- **`sheet`** (flicker #883) — slide-over/drawer panel mirroring Fluxon's
  `sheet/1`. Shares the dialog runtime with `modal` (`open_dialog`/`close_dialog`),
  slides from `left`/`right`/`top`/`bottom` with enter+exit animation, focus
  trap, scroll lock, Escape/backdrop dismiss, optional header title + sticky
  footer slot. `LanternSheet` hook; `[hidden]` display guard.

### Changed
- **Fluxon token compatibility** (flicker #882): every `--lantern-*` color now
  chains through the matching Fluxon semantic token (`--primary`,
  `--foreground`, `--foreground-soft/softer`, `--foreground-primary`,
  `--background-base/accent`, `--surface`, `--border-base`,
  `--danger/success/warning/info`) before its hard fallback. A flicker/Fluxon
  theme — defined in exactly those names — now flows straight into lantern-ui
  with no bridge and no component changes; standalone keeps the shadcn
  monochrome look via the fallbacks. Non-destructive: only the theme file
  gained the mapping layer. Under a theme, `--lantern-primary`/`--lantern-accent`
  both pick up the brand `--primary` (matches flicker's single-brand look).

### Changed
- **`toast_group` placement** now supports all six positions — `top-left`,
  `top-center`, `top-right`, `bottom-left`, `bottom-center`, `bottom-right`
  (was three). Toasts enter from the nearest screen edge (slide down from the
  top, up from the bottom) and the newest stays closest to the edge.

## [0.7.0] - 2026-07-11

### Added
- **data_table closure primitives** (flicker #874) — five standalone components:
  - `badge` — status pill (Fluxon-API: color × variant × size)
  - `table` / `table_head` / `table_body` / `table_row` — presentational table
    family (Fluxon-API), the substrate the upcoming `data_table` composes
  - `tabs` / `tabs_list` / `tabs_panel` — segmented or underline tabs
    (Fluxon-API), server-driven; tabs given `patch`/`navigate` render as links
    so tab state can live in the URL
  - `select` — FormField-aware select (Fluxon-API): rich listbox path
    (`LanternSelect` hook — positioning, keyboard nav, type-ahead) over a
    hidden input, plus a `native` fallback; `searchable`/`multiple` accepted
    for compatibility, implemented later
  - `pagination` — pager + page-size control (lantern extension; replaces
    flop_phoenix's pager). Duck-typed against `Flop.Meta`'s shape, so no flop
    dependency; all navigation is patch-based
- `Form.translate_error/1` is now public.
- **`data_table`** (flicker #867) — the admin table that replaces the per-app
  `admin_table` copies. API mirrors the enventory/skusync baseline (col/
  bulk_action/row_action/toolbar/header_action/empty slots, selected_ids,
  toggle_select / select_all_page / clear_selection events). Flop.Meta
  duck-typed (no flop dep); sorting + pagination are patch navigation that
  preserves existing query params (filters); bulk bar, selected-row styling,
  EmptyState fallback, composed on the new primitives.
- **`data_table` chrome** (flicker #868): collapsible stat-card overview strip
  (`:stat` slots, persisted per-id via the new generic `LanternCollapse`
  hook), patch-link tabs with count badges mapping to Flop filter presets
  (`:tab` slots, active tab detected from current filters), built-in debounced
  search (`search_field`) and typed filter selects (`:filter` slots) that
  build Flop filter params client-side and patch the URL — zero page-level
  handlers (`LanternTableChrome` hook rides LiveView's own patch navigation) —
  and a table ⇄ cards view toggle (`:card` slot + `view` attr).
- **`data_table` toolbar rework** (review): filters moved into a popover
  ("Filters" button with active-count badge + clear-filters), the toolbar is
  one right-aligned row (filters → search → actions), the bulk bar gains
  "Select all N" (emits `select_all_matching` for whole-result-set selection),
  and collapse hooks re-apply their state after LiveView patches (the
  overview/sidebar collapse no longer resets on re-render).
- **`data_table` title section**: `subtitle` attr and `info_modal_id` — an ⓘ
  button beside the title that opens the given modal via
  `LanternUI.open_dialog` (baseline `admin_table` parity).
- **`data_table` card shell + chrome row** (design review): the table renders
  as a contained card (header with title/info, hairline sections, footer
  pagination); tabs ("quick filters") share one chrome row with everything
  else — left-to-right: tabs · quick actions (`toolbar` slot) · search · view
  toggle · settings popover (rightmost). `:filter` slots gain `type`:
  `:select` (default), `:text`, and `:range` (min/max → `>=`/`<=` Flop
  filters).
- **`select`: `multiple` + `searchable` implemented** (Fluxon parity): multi
  keeps the listbox open, maintains one hidden `name[]` input per pick, shows
  a count label, honors `max`; search filters options client-side
  (`search_threshold` auto-enables at N options; `search_input_placeholder` /
  `search_no_results_text` honored). `data_table` `:filter` slots accept
  `multiple`/`searchable` and emit Flop `in` filters with `value[]` lists.

## [0.6.0] - 2026-07-08

### Changed
- **`Layout` reshaped into an app shell** (breaking): `sidebar_layout` →
  `app_shell` — a full-width top bar (`:brand` corner + `:header` inline
  context + `:actions` right) over a fixed collapsible left sidebar, with the
  collapse control at the sidebar foot. Mirrors a typical product app layout so
  a Fluxon layout can migrate onto it. `nav_group`/`nav_item` unchanged.

### Added
- `--lantern-font-brand` token (brand/heading face; defaults to the body font,
  override to e.g. Space Grotesk).
- Icons: cursor-arrow-rays, sparkles, pencil-square, calendar, check-circle,
  window, chevron-up-down, inbox, presentation-chart-line, arrow-trending-up,
  view-columns.

## [0.5.0] - 2026-07-08

### Added
- **App-shell layout** (`LanternUI.Components.Layout`) — the core Fluxon-style
  navigation chrome: `sidebar_layout` (fixed sidebar + main + optional topbar),
  `sidebar_header` (logo corner), `sidebar_nav` / `nav_group` / `nav_item`
  (grouped nav with icons + active state), and `sidebar_toggle` (collapse to an
  icon rail, persisted per-id in localStorage via the new `LanternSidebar`
  hook). Collapses to a horizontal strip on narrow viewports.
- Icons: `bars-3`, `squares-2x2`, `chart-bar`, `circle-stack`, `cloud`.

## [0.4.1] - 2026-07-08

### Changed
- **CSS split into two artifacts** (per the embeddable-core architecture):
  `lantern_ui.css` is now the always-required component styles, and the
  optional default theme (tokens, light/dark, density) moved to
  `lantern_ui_theme.css`. Standalone hosts import both; Fluxon/token-bearing
  hosts import only the component styles and bridge `--lantern-*` onto their
  own tokens (example in the file header). Migration: add
  `lantern_ui_theme.css` next to your existing `lantern_ui.css` import.

## [0.4.0] - 2026-07-08

### Added
- **Modal** (`modal/1` + `LanternUI.open_dialog/1,2` / `close_dialog/1,2`) —
  Fluxon-compatible dialog on the shared overlay runtime: focus trap,
  Escape/outside dismissal, `prevent_closing`, placement, token-driven fade.
- **Dropdown menu** (`dropdown/1` + `dropdown_header/separator/link/button/custom`) —
  Fluxon-compatible family with WAI-ARIA menu keyboard navigation.
- **Checkbox** (`checkbox/1`) — Fluxon-compatible, `FormField`-aware, hidden
  unchecked-value input, label/description/error states.
- **Breadcrumb** (`breadcrumb/1`) — path navigation for file/tree UIs
  (lantern-ui extension).
- **Empty state** (`empty_state/1`) — quiet zero states with icon, title,
  description, and action slot (lantern-ui extension).
- Icons: `folder`, `folder-open`, `document`, `arrow-up-tray`,
  `arrow-down-tray`, `arrow-path`, `trash`.
- Hooks: `LanternModal`, `LanternDropdown`.

## [0.3.3] - 2026-07-08

### Fixed
- Picker panel now carries the popover chrome itself (background, border,
  shadow) — the time pane and footer no longer float transparent below the
  calendar's box.
- Open panels follow their anchor during scroll/resize instead of staying
  pinned to the viewport.
- The panel time pane no longer shows its own `∅` clear glyph (the footer's
  Clear covers it).

### Added
- Explicit `.light` token block, so a subtree can force light mode under a
  dark OS (mirror of `.dark`).

## [0.3.2] - 2026-07-08

### Added
- `date_time_picker` panel now includes a **time pane** — a non-submitting
  segmented time field under the calendar, kept in two-way sync with the
  trigger (new `lantern:set-time` event on the field hook). Picking a time
  with no date yet defaults the date to today.

### Fixed
- Segmented field no longer wraps onto multiple lines in narrow hosts
  (explicit `flex-wrap: nowrap` + overflow guards on `.lui-dtf`).

## [0.3.1] - 2026-07-07

### Fixed
- `date_picker` / `date_time_picker` / `time_picker` now accept a `form`
  attribute and forward it to the hidden value input, so the pickers work as
  editors rendered outside their `<form>` element (e.g. lantern's table cell
  editors, which submit via `form="..."`).

## [0.3.0] - 2026-07-07

### Added
- **Component system foundation**: full design-token set in
  `priv/static/lantern_ui.css` (semantic colors, shadcn-density scale — 32px
  controls / 13px text — monochrome primary + coral accent, light/dark,
  `data-lantern-density` modes), the `use LanternUI` importer with
  Fluxon-compatible `:only`/`:except`, `LanternUI.Class` helpers, and a
  dependency-free JS runtime core (`position`, `trapFocus`, `onDismiss`,
  `LanternOverlay`).
- **Primitives** (Fluxon-compatible API, `lui-*` namespaced CSS, zero build
  step): `button`/`button_group`, `icon` (curated inline Heroicons-outline
  set), `form.input`/`label`/`error`, `calendar` (WAI-ARIA month grid +
  `LanternCalendar` hook with the full APG keyboard model), and the segmented
  `datetime_field` (typeable/steppable segments to millisecond precision,
  hidden canonical input, clear-to-null) with the `LanternDatetimeField` hook.
- **Pickers**: `date_picker`, `date_time_picker` (calendar popover with
  Today/Now · Clear · Done), and `time_picker` (segments-only). Canonical
  values `YYYY-MM-DD` / `HH:MM:SS.mmm` / `YYYY-MM-DDTHH:MM:SS.mmm`; empty =
  null. Accepts Date/Time/NaiveDateTime/DateTime structs or strings.

### Fixed
- `line_chart` crosshair tooltip: size the box to the longest label + value so
  long series names (e.g. Kubernetes pod names) no longer collide with the
  right-aligned value.

### Added
- `LanternUI.Charts.line_chart/1` — multi-series time-series line chart with a
  legend and a shared crosshair tooltip (`LineHover` hook). Accepts
  `%{label, color, points: [{datetime, number}]}` series; 0-based y axis; built
  for resource/monitoring metrics.
- Initial chart set as native Phoenix LiveView function components under
  `LanternUI.Charts`: `area_chart/1`, `sparkline/1`, `bar_chart/1`.
- `LanternUI.Charts.Geometry` — pure scaling, "nice" tick, and SVG path helpers.
- `ChartHover` LiveView JS hook (`priv/static/lantern_ui_hooks.js`) for the
  crosshair + tooltip on `area_chart`.
- Optional standalone theme (`priv/static/lantern_ui.css`); components otherwise
  inherit host CSS variables (Fluxon-compatible).

[Unreleased]: https://github.com/go9/lantern-ui/compare/v0.9.0...HEAD
[0.9.0]: https://github.com/go9/lantern-ui/compare/v0.8.7...v0.9.0
[0.8.0]: https://github.com/go9/lantern-ui/releases/tag/v0.8.0
[0.3.0]: https://github.com/go9/lantern-ui/releases/tag/v0.3.0
