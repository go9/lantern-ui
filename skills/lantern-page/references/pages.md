# Which page, which parts

## Start from

| The page shows | Start from | Made of |
|---|---|---|
| many records | `mix lantern.gen.page list Orders` | `data_table` with `:tab`, `:col`, `:empty` |
| one record | `mix lantern.gen.page detail Orders` | `detail_layout`, `page_section`, `description_list`, `timeline` |
| settings | `mix lantern.gen.page settings Settings` | `settings_page`, `settings_form`, `danger_zone` |
| numbers over time | `mix lantern.gen.page dashboard Overview` | `stat_grid`, `chart_card`, `time_series_chart` |
| a form for one record | recipe "Form page" | `page_container`, `form_group`, `input`, `form_actions` |
| a list beside the open item | recipe "Three-column inbox" | `list_row`, `scroll_area`, `inspector` |
| a conversation | recipe "Conversation thread" | `message_scroller`, `message`, `textarea` |
| a run or a log | recipe "Run trace" | `timeline`, `log_view` |
| a sign-in | recipe "Sign-in page" | `card`, `input`, `button` |

The recipes are in `deps/lantern_ui/docs/recipes.md`, each under its name.

Every page is `<Layouts.app>` around one `<.page_shell layout="strip">`, which has the title, the way back (`breadcrumbs`) and the `actions`.

## Use this, not that

| For | Use | Not |
|---|---|---|
| the title, the way back, page actions | `page_shell` | a heading in the body, `breadcrumb`, a "Back" button |
| rows to sort, filter or page through | `data_table` | `table` with your own controls |
| a few rows inside a page | `table`, or `list_row` when a row is one line | `data_table` |
| the status filter of a list, up to five values | `:tab` of `data_table` with `count` | `:filter` for the same field as well |
| other filters | `:filter` of `data_table` | your own selects above the table |
| the facts of one record | `description_list`, in the `:rail` of `detail_layout` | a `card` per fact, a table |
| a panel that people fold away and that stays so | `side_panel` with `side_panel_toggle` | `sheet`, a `div` you hide |
| a part of a page | `page_section` | `card` |
| one thing among others like it, or a chart | `card`, `chart_card` | a card around the whole page |
| views of one thing | `tabs_list` with `patch` | tabs over different things |
| the areas of large settings | `:nav` of `settings_page` | tabs |
| a period or a layout to choose | `tabs_list variant="segmented" role="radiogroup"` in `index_toolbar` | a row of buttons |
| a choice from a short list | `select` | `autocomplete`, which is for long or remote lists |
| on or off, saved with a form | `switch` | `checkbox`, which is for choosing several and for "I agree" |
| a short task over the page | `modal` | `sheet`, which is for reading beside the page |
| "are you sure?" | `alert_dialog` | `modal`; `data-confirm` is enough for what can be undone |
| "it worked" | `LanternUI.send_toast/3`, or a flash when you leave the page | an `alert` in the page |
| something is wrong on this page | `alert color="danger"`, `empty_state kind="error"` | a toast, which goes away |
| nothing to show | `empty_state` with `kind` | a sentence in grey |
| content that loads | `skeleton` of about its size | `loading`, which is for inside a control |
| a status | `badge` with `color` and a word | color alone |
| actions of a row | `row_menu` in `:row_action` | three icon buttons on each row |
