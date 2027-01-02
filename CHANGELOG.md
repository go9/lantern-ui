# Changelog

All notable changes to this project are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com), and the project adheres to
[Semantic Versioning](https://semver.org).

## [0.13.0] - Unreleased

`prose_code` copies the original text of plain, highlighted and diff examples.
`prose_table` frames a scrollable HTML table. Charts have stronger lines and
titles, and diagrams in prose fit the text, with pie colors from the theme.

On Hex, 0.13.0 follows 0.10.0. The sections 0.10.1, 0.11.0 and 0.12.0 below were never published.

### Added
- `app_shell`: `:second_sidebar`, a second bar beside the menu. One is open and the other a narrow strip; the button on the strip and `toggle_key` swap them, and the page never moves. On a phone both are one menu. `:sidebar` can be written more than once there.
- `chat_list` with `chat_item`: the chats of an app for that bar, with search, a slot for the settings and a button for a new chat. As a strip each chat is a ring with its letters.
- `chat_ring`: how far a chat is, whether it works and whether it needs somebody, in 14 or 32 px.
- `result_list`: what is known about one thing, a line each: a filled mark for what somebody checked, an open dashed one with `claimed` for what is only said.
- `gantt_row`: it can hold a decision. `:actions` is a button in the row, `:content` opens the row with its question, `on_open` makes the name open it, `:leading` and `:note` stand around the name. `gantt_heading`: `open` and `on_toggle` fold a group.
- `gantt`: a row whose bars all ended before the time on screen says how long ago, and a press goes back to them. On a phone one select has the ranges and the zoom.
- `stat_grid`: `variant="strip"`, one line of equal readings that can filter a list. `stat_card` and its slot: `on_click` and `pressed`, `progress`, `muted`, and `color="primary"`.
- `progress`: `hollow` for a part that was passed over, `value_text` for words instead of numbers, and `size="xs"`, which draws parts as small marks in a line of text.
- `status_glyph`: `skipped`, and `claimed` for what nobody checked.
- `time_strip`: one run in one line: its steps, what it was busy with, and the clock below. With `on_range` people drag over a part of the time or press a step.
- `log_line`: `bar` draws when a line ran, on one time for all lines.
- `gantt`: `timeless` leaves the time out while nothing has run: names over the whole width, and only your own controls.
- `gantt`: `show_legend` keeps what the bars mean in view, below the rows.
- `meter`: `color` and `variant`, for a bar that says what it measures and not how good it is.
- `data_table`: a row for which `row_toggle` returns `nil` has no arrow. Without `row_toggle`, `row_expanded` opens rows that something else opened, and there is no column of arrows. `quick_filters_scroll` keeps the search beside quick filters that do not fit.
- `data_table` and `table`: `align="top"` puts the cells of a row on its first line.
- `file_preview`: what is in a file, on its own page: a picture, the first page of a PDF, a CSV file as a table, Markdown or text.
- `file_upload`: `upload_rows` shows the files on their way as rows of your own table, with a button to stop and one to try again. `list={false}` leaves out the list below the area.
- `table_row`: `arrived` marks a row that was just added with a short tint and a check. `data_table`: `row_arrived` does the same, and `:first_rows` holds rows of your own above the others.
- `flow_canvas`: `column` of a box puts it in the column of that name, with the name above it.
- `radio`: `variant="pictures"`, a picture above each label.
- `time_series_chart`: `highlight`, the `x` whose bar has the main color, such as today.
- `data_table`: `label_lone_group` keeps the label of a band that has all rows of the page. `:filter_icon` puts a mark in front of the choices of a filter. The tools beside the quick filters go to the next line together. `filters_variant="outline"` puts a line around the button of `filter_picker`, as Columns has.
- `filter_bar`: `variant="outline"` for its button.
- `data_table`: with `ember`, Table and Board are two icons at the end of the row.
- `settings_section`: with `ember`, a section with a table, a list or one card is one panel too, with its title in it. Cards beside each other keep their own box.
- The preset `ember` for a whole app, light and dark: a warm main button, dark for what is chosen, round panels. `data-lantern-theme="ember"`, and import `lantern_ui_preset_ember.css` last. See `docs/theming.md`.
- `inline_form`: a short form, or a question, that opens where the button was. With `confirm` people type a name first. It takes the focus and gives it back, and Escape closes it.
- `inline_secret`: a key that is shown once, in the page. `LanternUI.show_secret` fills it, as it fills `secret_dialog`.
- `settings_table` and `setting_row`: settings as a table of name, value and button, with "Saved" or the error in the row that was changed and a form below it. On a phone the name is at the left and the value at the right.
- `steps`: `size="sm"` shows a bar for each step and one word, for a cell of a table. `size="lg"` puts the names beside each other on a page.
- `meter`: `quiet` is grey while all is well, and `target` puts a mark on the bar.
- `table`: `title` of `table_body` names a group of rows, and `:detail` of `table_row` opens below the row.
- `data_table`: `row_indent` sets rows in below the one they belong to, with nothing to fold.
- `status_dot`: `icon` in place of the dot, and `description`, a line below the word.
- `select` and `autocomplete`: an option with `disabled: true` shows, but cannot be picked.
- `select`: with `wide_list` the list may be wider than its button.
- `agent_asks`: `variant="block"` puts the first three questions beside each other at the top of a page. `agent_ask`: `decline={false}` leaves the second button out.
- `data_table`: `loading` holds the place of the rows while they are read, below the titles. `empty_rows` shows faded rows above the words for the first one.
- `data_table`: `:second_line`, a quiet line under the main cell. `:filter_footer` at the foot of the filter panel is the place for the switch that turns it off.
- `data_table`: `filter_picker` applies a filter at one press, with the list of `filter_bar`, and puts what is on on a line of its own with "Clear all".
- `data_table`: `:board`, another view of the results under the same controls.
- `data_table`: `row_selectable` leaves the checkbox away where nothing can be done, with `selectable_count` for the button that selects all. `count_label` says "12 orders" in place of "12 results", in `pagination` too.
- `data_table`: `simple_phone` leaves out the checkboxes and the Columns button on a phone, and makes the controls there 44px high.
- `filter_bar`: `chips={false}`, a `:footer`, and `on_change` can be a function that makes the command of each option.
- `alert`: `variant="quiet"`, a light fill without a border. `board`: `flush`. `status_glyph`: `muted`, grey for every status.
- `list_rows`, `table` and `avatar`: `flush`, as `data_table` has it: no border and no fill. Rows of a list line up with the heading above them and get a fill under the pointer, and `columns={2}` puts two beside each other where there is room. A logo in an `avatar` is not cut off, and an icon or a letter is as large as one.
- `steps`: with a `title` the steps stand below each other, numbered, with their content under it.
- `page_section`: a `:leading` slot for a logo, and `size="lg"` for the name of what the page is about.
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
- `breadcrumb`: a `:menu` slot, a small button beside a step that switches it to another one. A menu for a step that is not there raises.
- Recipes "Editor page" and "Request log".
- `side_panel`: `on_close`, for a panel that shows the open row of a list. Escape closes it, it takes the focus when it opens, and the row gets it back.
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
- `config :lantern_ui, gettext: MyAppWeb.Gettext` for the words that Lantern writes itself, such as "Close", and for the errors of a changeset. All of them are in `priv/gettext/lantern_ui.pot`.
- `data_table`: a filter for a range of dates, Shift-click to select a range of rows, and checkboxes on cards and lists too.
- `data_table`: the header and the bar of the selected rows stay in view, sortable columns show it, and the rows fade while the server works.
- `data_table`: every selection event has the id of its table as `table`.
- `command` without `on_search` filters its own items while people type.
- `select` and `autocomplete`: `required` works.
- `textarea`: `max_rows` lets it grow with its text.
- `color_input`: the color can be typed, and the whole field opens the picker.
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
- The preset `beautiful` for a whole app, light and dark: `data-lantern-theme="beautiful"`, and import `lantern_ui_preset_beautiful.css` after `lantern_ui_agent.css`.
- 21 variables for the look of buttons, fields, panels, navigation and labels, such as `--lui-button-radius`. See `docs/theming.md`.
- `flow_canvas`: boxes with lines between them, and people join two by dragging, by touch or with the keyboard. Your server decides what may be joined, and the layout is done for you.
- `copy_button` and `copy_field`: copy an icon, a text, a command or a secret, also on a page without HTTPS.
- `relative_time`: "5 minutes ago", kept right in the browser.
- `file_upload`: a drop area and a row for each file, with progress, cancel and try again.
- `tags_input`: Enter or a comma adds a tag, Backspace removes one, and a paste splits.
- `toggle_group`: buttons that are on or off, one or several.
- `collapsible`: one section that opens and closes, and can remember it.
- `shortcut`: a key that counts only while nobody types and nothing lies on top.
- `setting`: a row that saves by itself and says so, or shows your `saved` and `error`.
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
- Agent: `prompt_bar` is the field to write to an agent, with files, models, voice, and lists after `/` and `@`. A message is not lost or sent twice when the answer is slow or the connection drops, if your server treats `message_id` as unique.
- Agent: `chat`, `search` and `sidebar_nav` draw the conversation, a search through it, and the list of chats. Thinking, tools, charts, questions and answers can stand together in one `chat_message`.
- Agent: `automation_sentence` lets people change a rule in the sentence that says it, `fine_tune_card` corrects values an agent chose, and `flowchart` draws the steps of a workflow.
- `flow_canvas`: `direction="down"` lays boxes out from top to bottom.
- `select`: an option takes a `description`, a few words at the end of its row.
- `board`: columns of cards that people move with the mouse, by touch or with the keyboard.
- `gantt`: what ran when, on a time axis that people zoom and move. `activity_feed`: what goes on, line by line, with the newest in view. `steps`: how far something is.
- `filter_bar`: a chip for each filter that is on, and a button that adds more. `selection_bar`: what to do with the picked things.
- `list_rows` and `show_more`: a framed list whose rows open, hold buttons or can be picked. `sortable_item` and `move_buttons` for a list that people put in order.
- `editable`: a text that people change in its place. `field_rows`: rows of fields that people add and remove. `env_input`: many `NAME=value` lines, read in the browser.
- `form_status` says "Saved", or why not. `info_tip` explains a word, `status_dot` is a colored dot with a text, and `prose` styles rendered Markdown.
- `secret_dialog`, with `LanternUI.show_secret`: a new secret that people see once. `copy_field`: `on_reveal` asks the server for the value.
- `checkbox_group`, `switch_row` and `avatar_group`. `auth_shell`: a page without the app around it, such as sign in.
- `browser_storage`, with `LanternUI.store`: keeps a small value of a page in the browser.
- `LanternUI.clear_field` empties a field, and `LanternUI.reset_field` puts back a choice that the server refused.
- `table`: sort in the header, rows and cells that link, `:empty`, and a first column that stays in view.
- `data_table`: rows below rows (`row_depth`), and `stacked` for a narrow table.
- `table`: `hide_below` on a column and its cells, `label`, `main` and `actions` on a cell, and `narrow` say how a row looks on a phone. The label of a cell stays whole beside a long text.
- `tree`: checkboxes (`on_check`), rows that link, columns at the end, and `remember` for what was open.
- `select`: groups, and an `:option` slot for content of your own. `select` and `tags_input`: `variant="text"`.
- `input`: `suggestions`. `textarea`: `mono`, and `draft` keeps what was typed. `radio`: `variant="segmented"`. `file_upload`: `variant="button"`, or around a list, and files can go straight to storage.
- `relative_time`: `format` shows the date, the time or how long something takes, and `empty` is the word for `nil`.
- `command`: `:page` shows a page in place of the list, and `keep_open` leaves the palette open after a choice.
- `button`: `count`, `variant="link"` and `color="neutral"`. `badge`: `count`. `page_section`: `size` and `count`. `tabs_list`: `size="xs"`.
- `modal`: `size`, `description` and `:footer`. `alert_dialog`: fields of your own.
- `nav_item`: an icon of your own, a second line, a mark at the end, and a color for the badge. `app_shell`: `toggle_key` folds the sidebar.
- `pagination`: `variant="simple"`. `collapsible`: `variant="quiet"`. `diff_viewer`: `patch` takes the changes of a file as Git writes them.
- Agent: `prompt_bar`: `size="sm"` is one line whose `:tools` come when people write, for the foot of a chat. What people type is as large as an answer.
- Agent: a source of `streaming_text` takes a `number`, for a text that cites by `[2]`. A source without an icon shows its number or first letter instead of a globe, and the marks spread out on hover.
- Agent: `streaming_text`: long source numbers, titles and hosts stay readable, links in an answer have more contrast, and the Tab key reaches wide code in Safari too.
- `meter`: `shape="ring"`, a small circle that is grey until the value is not good. `tooltip`: around what is no control, a tap shows it too.
- `status_glyph`: `working` (the only one that moves), `waiting` and `failed`, for what runs by itself, and `size="lg"`.
- Agent: `thinking` takes `started_at` and `finished_at`, so one folded line can name the work of the moment and say how long it took.
- Agent: `agent_ask` and `approval_card`: `undo` is a button beside the line that an answer leaves, and a long line wraps.
- Agent: `agent_ask` can answer with one press, ask for a reason and show details. `prompt_bar`: `draft` keeps a text for each chat. `code_block`: `numbers`, `open` and `download`. `search`: groups, and several choices.
- Agent: `loading_state` shows the command that runs and when it was last heard.
- `message_scroller`: `on_earlier` loads older messages at the top.
- `LanternUI.open` and `LanternUI.close`: short names of `open_dialog` and `close_dialog`, which still work. They also open and close a popover, a select and an `editable`.
- `toast_group` says when the connection to the server is lost.
- `command`: `on_tab` does a second thing with the text.
- `list_rows`: `wrap` shows long lines whole. `data_table`: any column can be the main one, and a column can start hidden.
- The class `lui-link` for a link in text.

### Changed
- `gantt`: the line of now is grey and thin, the names have more room, rows are lower, and a bar without words is thinner. Its scroll bar takes room only when there is one.
- `gantt` and `time_strip`: a whole hour is "4 PM", not "4:00 PM".
- `progress`: with `legend="below"` the word of a part with `color="success"` is quiet.
- `ember`: a part of `progress` with `color="primary"` has the main color, for what waits for the reader. It was blue; write `color="info"` for what goes on. The mark of `status_glyph` for `waiting` has the main color too, and for `working` it is blue.
- `data_table`: a `row_menu` or a checkbox no longer makes its row higher, and several `truncate` columns share the room, where the first one took it all. In a `flush` table an opened row and its `:row_detail` are one, without a line or a fill.
- An app with Tailwind 3 needs one line in its config, or most of Lantern's styles are gone: see "With Tailwind 3" in the upgrade guide.
- `table` and `data_table`: in a frame below 34rem a row is a short block instead of a line that scrolls sideways. `narrow="scroll"` keeps the columns.
- `app_shell`: between 769 and 1023px the sidebar starts as the icon rail, until the person opens it. Below 769px `data-collapsed` is never set: the drawer always shows everything.
- Touch: menus, tabs and form fields are 44px high, and smaller buttons take presses around them.
- `data_table` with `fill`: on a phone on its side the page scrolls instead of a strip of two rows.
- Agent: `thinking`, `task_plan` and `task_row` show their states with `status_glyph`. `thinking` has it in place of the star, with a cross when the run `failed` or its last step did. A `rank` of `task_row` is a ring only until the task starts.
- `side_panel` after a `data_table` with `fill` takes the place of the table on a narrow screen, or in a narrow container.
- A cell of a `numeric` column stays on one line, so a number keeps its unit.
- **Breaking:** one name for one thing: `description`, `help_text`, `open`, `submit_label` and `<:actions>` in every component. Also `no_results_text` and `empty`. The first table of `docs/UPGRADING.md` has the old names.
- Less JavaScript on the first page: what places a popup beside its button loads when a page has one.
- Two new install steps, `--format=esm --splitting` for esbuild and `type="module"` on the script tag, so that the scripts of components load on demand. Without them all of them are in `app.js`. See the README.
- Requires LiveView 1.1.18. Before that, a change on the server opened again what people had closed.
- Agent: answers and messages in a chat are 15px, set by `--lantern-answer-text`. They were 13px.
- `button`: `color` shows in every variant. An `outline` or `ghost` `danger` button has red text, and the outline a red border; it looked like a neutral one.
- `button`: `info` is blue. It used the accent color.
- `button`: a pressed toggle has a tinted background in every variant. It was only colored text, unreadable on `solid`.
- Text on a solid `danger` button or badge is dark on a dark theme (3.8:1 before, 5.3:1 now), also in the `shadcn` preset.
- `button` with `phx-click` and no `type` is `type="button"`, so a "Cancel" in a form no longer submits it. Write `type="submit"` for one that does both.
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
- `LanternUI.close_dialog`, now `LanternUI.close`, also closes a popover.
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
- `app_shell` keeps the sidebar's scroll position, its open groups and its folded state when people go to another page or reload, from the first paint.
- `accordion` with a `value`, and tabs, follow a change on the server and keep what people did until then, without `controlled`.
- `breadcrumb` puts the middle of a long path in a menu.
- `pagination` works without JavaScript, and shows "3 of 20" on a phone.
- `settings_form` needs an `id`.
- The shipped CSS is minified, a third smaller. A patch that searches its text no longer finds it.
- `page_shell` has one solid row by default. `layout="stacked"` keeps the two rows.
- One skill, `lantern-page`, replaces `phoenix-page-design` and `lantern-recipes`. `mix lantern.install_skills` installs it for Claude and for other agents. Its page about speed has nine rules, each with what it gained in a real app.
- `llms.txt` starts with how to choose a page and its parts. The attributes of every component are in `llms-full.txt`.
- `data_table`: a `:tab` replaces only the filters on the fields that the tabs use, and the others stay.
- `settings_page` needs no `title`, because `page_shell` shows it.
- The words that a component writes itself are no longer the default of an attribute, so the translator gets every one of them.
- `side_panel` starts open; `open={false}` hides it. `side_panel_section` replaces the inspector.
- `thumbnail` has `size="md"` by default.
- `action_bar` measures its own width with CSS, so its buttons are right before the script runs. A notice that a person closed stays closed.
- `navlist` marks the current page with `aria-current` alone.
- `modal` is 32rem wide by default. It was as wide as its content, up to 28rem; `size="sm"` makes it 28rem.
- An `alert` with `:actions` and no title is one line.
- `progress`: the word of a part that has started stands out.
- Lantern's CSS is in the layer `components`, so a Tailwind class on a component wins. Your own rules for bare tags, such as `button { … }`, belong in `@layer base`; see `docs/UPGRADING.md`.
- `action_bar` and `page_shell`: the "…" menu has only the actions without a button in sight, and is gone when there are none.
- `select`: `on_change` sends the id that you gave.

### Deprecated
- `area_chart` and `line_chart`: use `time_series_chart`. `alert` `hide_close`, `stat_card` `href` inside the app, `sparkline` `color` and the chart's `select_event` and `hover_event` also warn; `docs/UPGRADING.md` says what to write.
- `menu`: use `dropdown`, which takes the same items. `controlled` and `on_change` on `popover` and `sheet`, `toggle_class` on `dropdown`, and `aria_label` and `aria_labelledby` on `modal` warn too.
- `select`: `controlled`, `include_hidden` and `search_threshold`.
- `sortable` `event`: use `on_drop`. `message` `tone`: use `color`. Atoms where a string is documented.
- `page_heading`: use the title of `page_shell`. `lantern_ui.install_skills`: use `mix lantern.install_skills`; the old name goes in 0.14.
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
- `prompt_bar`: attaching a file and typing while the server still answered could remove the text field, until the page was loaded again.
- `app_shell`: what is in `:sidebar`, `:sidebar_header` and `:sidebar_footer` changes with the page again. It stayed as it was first drawn, so a late badge did not show and the active item did not move.
- `data_table`: on a phone the arrow of `row_depth` was cut off beside a `truncate` column. When the last chip goes, the focus goes to the filter button.
- `app_shell`: an empty `:header` takes no room, so on a phone the name of the app is no longer cut for it.
- `data_table` with `flush`: selecting rows no longer adds an empty screen below the page.
- `data_table` on a phone: when the sort links need two lines, those on the first line can be seen and tapped.
- `data_table` with `flush` on a phone: the first line of a row starts where the others do.
- `data_table` and `table` on a phone: the title beside a number no longer breaks in the middle of a word.
- `data_table` on a phone: a selected row keeps its color right after the tap, and under the mouse in a narrow table.
- `data_table` on a phone: the row of `current_id` has its tint, and its line at the edge of the row.
- Date fields: the last digit of the day, month and year is whole in a page that has `box-sizing: border-box`, and so is `AM` in a wide font.
- Date fields: a page no longer freezes when a hidden input with the same `id` takes the place of a `date_picker`, such as after "No deadline".
- Tables: the arrow of a column that is not sorted is no longer a blue emoji on iPhones.
- `app_shell`: a phone that unfolds or turns keeps its place on the page. What was at the top stays there when the page gets another width.
- `nav_item` and `card`: an icon of the app (`hero-*`) has the size of Lantern's own again. It came out larger since the CSS is in a layer.
- Agent: `thinking`: a step with an address such as `example.com:8080/a` crashed the page. It shows as text now, as in a citation.
- Agent: `streaming_text`: a source without an address lined up its mark and its title below each other, and the list of sources had no room around it.
- `data_table`, `log_line`, `select` and `sidebar_nav` show a change of the page's own text inside their slots.
- `popover` and the `:menu` of a `breadcrumb` keep the focus when something is added in front of them while they are open.
- `data_table` with `data-lantern-list-nav`: a row that Enter opens keeps the focus, and a row is one Tab stop, not two.
- `data_table` ignores a filter in the address that is not one, such as `filters[0]=x`. It crashed.
- `setting` with `disabled`, and every disabled `<fieldset>`: switches, checkboxes, radios, buttons and fields in it look disabled.
- `page_section`: a long title without spaces wraps.
- The count in the open tab is dark enough to read (4.49:1 before).
- `log_view` without times and channels has no empty space for them.
- `prose`: code keeps its characters (`>=` is not drawn as one sign), a table's header row is bold, and quotes, code blocks, tables and figures have more room around them.
- `modal`, `alert_dialog`, `sheet` and `command` give the focus back to the button that opened them, also with an `autofocus` field inside. Before, it went to the top of the page.
- `command`: a page in it starts on its `autofocus` field.
- `list_row` in a narrow list: a short title no longer pushes the end of the row to a second line, and an icon button is never alone on one.
- `app_shell`: with the menu of a phone closed, the links of an open group cannot get the focus any more.
- `select`: in Safari a click on the text of the button always opens it. Before, some clicks did nothing.
- `tooltip`: in Safari on a touch screen, a tap that opens a popover no longer shows the tip of its first button.
- What a person opened stays open after a patch, also in a part that appeared while its parent waited for the server.
- `breadcrumb`: a step that is an `:item` slot shows its new text when only the text changes on the server.
- `breadcrumb`: the "…" no longer slides under the next step in a narrow bar.
- `chart_card`: inside `prose`, the title and the table with the data look as they do anywhere else.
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
- `table` is as wide as its place, also in a flex row.
- `select` follows an `aria-label` that changes on the server.
- `phx-target` on `tree`, `select`, `popover`, `modal`, `sheet`, `tabs_list`, `accordion`, `autocomplete`, `message_scroller` and the charts sends their own events to that LiveComponent. They went to the page.
- A row of tabs that scrolls keeps the open one in view.
- A list or a board that scrolls no longer makes the page wider or longer than it is.
- `select`: one change event for each choice. With LiveView 1.1 the second one raised an error.
- `list_row`: on a phone a row that opens keeps its chevron beside the title when its button goes under it.
- `agent_ask`: a question with one line to write has its buttons beside the field where there is room.
- `tabs`: the name of a tab that closes is no longer cut at the bottom of its letters.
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
- Page layout: `page_container`, `page_section`, `index_toolbar`, `detail_layout`, `settings_page`, `settings_section`, `settings_form`, `danger_zone`, `form_group`, `form_actions`, `top_shell`, `split_pane`, and `page_shell layout="bare"`.
- Lists and trees: `tree`, `sortable`, `drop_zone`, `media_tile`, `price_cell`, `price_grid`, `row_menu`, `table_placeholder_row`.
- `data_table`: rows that expand, `group`, `hide_below` on a column, active filters as chips, `expandable`, selection of all matches, saved views, and print styles.
- Charts: `time_series_chart`, `chart_card`, `chart_settings`, a comparison period, and notes on the chart.
- `<.input type="money">`, `LanternUI.Money`, `date_range_popover`, `kbd`, `diff_viewer`, `host_badge`, `command_trigger`.
- `app_shell`: `inset`, `nav_label`, a mobile drawer that is a real dialog. `nav_item`: `:action`, `storage_key`, and a link with a `:subnav`.
- `select`: `keywords` as hidden search terms. `message_scroller`: `on_seen`. `list_row`: `subtitle`. `empty_state`: `kind`.
- The preset `shadcn-app`, see `docs/shadcn-preset.md`.

### Changed
- Controls are 28, 32 or 36 px tall everywhere. `data-lui-control-scale="legacy"` on a parent restores the old sizes.
- A data table has one border around all of its views; `bordered={false}` takes it away.
- `use LanternUI` imports components only. Call helpers such as `LanternUI.Components.Form.translate_error/1` by their full name.
- `menu`: `aria-expanded` is on the button only. It was on the `span` around it too.

### Fixed
- The default colors of text reach a contrast of 4.5:1 in light and dark.
- Escape in a menu gives the focus back to its button.
- `timeline_item` and `log_line` stay open when the server adds events.
- `row_click` of `data_table` works with a JSON library other than Jason.
- `nav_item`: links in a closed `:subnav` cannot be reached with Tab.

## [0.10.1] - 2026-10-08

### Added
- `page_shell layout="strip"`: the breadcrumb, a notice and the actions in one row under the app bar.
- `app_shell`: the slot `:sidebar_header`, for a workspace switcher.

## [0.10.0] - 2026-10-08

### Added
- `page_shell`: one title, breadcrumb and action row for each page. `action_bar`: actions that fold into a "More" menu, with a notice that people can dismiss.
- `app_shell`: `compact`. `badge` and `alert`: the tone `promo`, and `tone_slots` for backgrounds of your own.
- `mix lantern.lint`: the rules `single_page_shell` and `hand_input`. `allow_rules` in `.lantern-lint.json` lists files that may break one.

### Changed
- `page_shell` adds its `title` to the breadcrumb. Give it only the pages above.

### Deprecated
- `page_header`: use `page_shell`.

### Fixed
- `select` sends its change to the form around it, also from a popover.

## [0.9.0] - 2026-10-05

### Changed
- **Breaking:** `group_band` and `list_row group=` are gone. Use one flat list with a status column and filters.
- **Breaking:** the scripts of most widgets load on demand. Build with `--format=esm --splitting` and load `app.js` with `type="module"`, or import `lantern_ui_hooks.standalone.js`.
- The color `info` is blue. It followed the brand color before.
- Floating panels, dialogs and toasts are in the top layer of the browser, so nothing cuts them off or covers them.

### Added
- `data_table`: `row_navigate`, `row_patch` and `row_click`. `stack`. The preset `shadcn`.
- Recipes for whole pages in `docs/recipes.md`, `llms.txt`, and more checks in `mix lantern.lint`.

### Fixed
- `modal`, `alert_dialog` and `sheet` stay open when the server changes the page or a form in them is sent.
- The search of `data_table` keeps the other filters.
- A hook without its parts no longer stops the navigation to the next page.

## [0.8.7] - 2026-09-30

### Added
- `toast_group` shows a stack of toasts and the flash of Phoenix. `LanternUI.send_toast/4`.

### Fixed
- The value axis of `area_chart` and `line_chart` starts at zero when no value is below it.

## [0.8.6] - 2026-09-21

### Changed
- `data_table` needs no `:col` when it has `:list_item` or `:card`. The switch between views shows only when there are two.

## [0.8.5] - 2026-09-21

### Fixed
- `data_table fill` keeps the pagination in place in the list and card views too, and the card view shows `:empty`.

## [0.8.4] - 2026-09-21

### Fixed
- `group_band` hides its rows inside a `data_table`.

## [0.8.3] - 2026-09-20

### Fixed
- `group_band` hides its rows.

## [0.8.2] - 2026-09-20

### Deprecated
- `icon_button`: use `button` with `size="icon"`. `progress_ring`: `progress` with `shape="ring"`. `segmented`: `tabs_list` with `variant="segmented"`. `property_row`: `description_list` with `layout="dense"`.

### Added
- `button`: `label` and `kbd`, shown as a tooltip.

## [0.8.1] - 2026-09-20

### Added
- `state_glyph`: the kinds `sync`, `source` and `run`. `docs/recipes.md`.

## [0.8.0] - 2026-09-20

### Added
- Form controls: `autocomplete`, `slider`, `color_input`.
- Overlays: `sheet`, `alert_dialog`, `command`, `menu`, `menubar`.
- Lists and data: `list_row`, `resource_list`, `timeline`, `waterfall`, `log_view`, `stat_card`, `stat_grid`, `meter`, `progress`, `skeleton`, `loading`, and a list view in `data_table`.
- Layout: `accordion`, `navlist`, `inspector`, `side_panel`, `scroll_area`, `breadcrumb_bar`, and a `:subnav` in `nav_item`.
- Chat: `avatar`, `message`, `message_scroller`.
- `data-lantern-list-nav` and `data-lantern-persist` on your own markup, see `docs/behaviours.md`.
- Named text sizes and greys, and `mix lantern.lint`, see `docs/scale.md`.
- `use LanternUI` takes function names: `except: [icon: 1]`.

### Changed
- `app_shell`: the page scrolls inside its main area, so that `data_table fill` can fill it. On a phone the sidebar is a drawer.
- `toast_group` has six places.

### Fixed
- An unknown `icon` name logs a warning. It raised before.
- `button` with a link and `disabled` cannot be pressed.
- Headers that sort have `aria-sort`, and stay in view in `data_table fill`.
- `lantern_ui_compat.css` works without the theme file.

## [0.7.0] - 2026-07-11

### Added
- `data_table`, with sorting, pages, filters, search, selection and a card view. It reads `Flop.Meta` and does not depend on Flop.
- `badge`, `table`, `tabs`, `select`, `pagination`.

## [0.6.0] - 2026-07-08

### Changed
- **Breaking:** `sidebar_layout` is now `app_shell`, with a bar across the top.

### Added
- The token `--lantern-font-brand`.

## [0.5.0] - 2026-07-08

### Added
- `sidebar_layout`, `nav_group` and `nav_item`.

## [0.4.1] - 2026-07-08

### Changed
- The colors and sizes moved from `lantern_ui.css` to `lantern_ui_theme.css`. Import both.

## [0.4.0] - 2026-07-08

### Added
- `modal`, `dropdown`, `checkbox`, `breadcrumb`, `empty_state`.

## [0.3.3] - 2026-07-08

### Added
- The class `light` makes a part of the page light when the system is dark.

### Fixed
- Open panels follow their button when the page scrolls.

## [0.3.2] - 2026-07-08

### Added
- `date_time_picker` has the time in its panel.

## [0.3.1] - 2026-07-07

### Fixed
- The date pickers accept `form`, so they work outside of their form.

## [0.3.0] - 2026-07-07

### Added
- `button`, `icon`, `input`, `calendar`, `datetime_field`, `date_picker`, `date_time_picker`, `time_picker`.
- Charts: `area_chart`, `line_chart`, `bar_chart`, `sparkline`.
- Colors and sizes as CSS variables, light and dark.
