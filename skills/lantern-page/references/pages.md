# Which page, which parts

## Start from

| The page shows | Start from | Made of |
|---|---|---|
| many records | `mix lantern.gen.page list Orders` | `data_table` with `:tab`, `:col`, `:empty` |
| one record | `mix lantern.gen.page detail Orders` | `detail_layout`, `page_section`, `description_list`, `timeline` |
| settings | `mix lantern.gen.page settings Settings` | `settings_page`, `settings_form`, `danger_zone` |
| numbers over time | `mix lantern.gen.page dashboard Overview` | `stat_grid`, `chart_card`, `time_series_chart` |
| a form for one record | recipe "Form page" | `page_container`, `form_group`, `input`, `form_actions` |
| one long text with settings and versions | recipe "Editor page" | `detail_layout` with `:rail`, `textarea`, `list_rows` |
| a log of requests, calls or events | recipe "Request log" | `data_table fill`, `side_panel`, `log_view` |
| a list beside the open item | recipe "Three-column inbox" | `list_row`, `side_panel` |
| a conversation | recipe "Conversation thread" | `message_scroller`, `message`, `textarea` |
| a run or a log | recipe "Run trace" | `timeline`, `log_view` |
| a sign-in | recipe "Sign-in page" | `card`, `input`, `button` |

The recipes are in `deps/lantern_ui/docs/recipes.md`, each under its name.

Every page is `<Layouts.app>` around one `<.page_shell>`, which has the title, the way back (`breadcrumbs`) and the `actions`.

## Use this, not that

| For | Use | Not |
|---|---|---|
| the title, the way back, page actions | `page_shell` | a heading in the body, `breadcrumb`, a "Back" button |
| rows to sort, filter or page through | `data_table` | `table` with your own controls |
| a few rows inside a page | `table`, or `list_row` when a row is one line | `data_table` |
| the status filter of a list, up to five values | `:tab` of `data_table` with `count` | `:filter` for the same field as well |
| the filters of a list that is not a `data_table` | `filter_bar` | your own chips and popover |
| other filters | `:filter` of `data_table` | your own selects above the table |
| a side panel with the facts of the record that the page is about | `:rail` of `detail_layout`, with a `description_list` | `side_panel`, a `card` per fact, a table |
| the open row of a table, beside it | `side_panel` after a `data_table fill`, with `row_patch` and `current_id` | a `modal`, a `sheet` |
| a part of a page | `page_section` | `card` |
| one thing among others like it, or a chart | `card`, `chart_card` | a card around the whole page |
| views of one thing | `tabs_list` with `patch` | tabs over different things |
| the areas of large settings | `:nav` of `settings_page` | tabs |
| a period or a layout to choose | `tabs_list variant="segmented" role="radiogroup"` in `index_toolbar` | a row of buttons |
| a choice from a short list | `select` | `autocomplete`, which is for long or remote lists |
| on or off, saved with a form | `switch` | `checkbox`, which is for choosing several and for "I agree" |
| one setting that saves at once | `setting` in a `settings_section` | a Save button beside one field |
| several of a few choices, all in view | `toggle_group` | `select multiple`, which is for long lists |
| a code from an app or a message | `input` with `type="code"`; its last digit sends the form | six inputs |
| words that people make up, such as labels | `tags_input` | an `input` with commas in it |
| files | `file_upload` | `live_file_input` with your own drop area |
| a short task over the page | `modal` | `sheet`, which is for reading beside the page |
| "are you sure?" | `alert_dialog` | `modal`; `data-confirm` is enough for what can be undone |
| "it worked" in a form that stays open | `settings_form`, or `saved` of its `button` | a toast as well |
| "it worked" anywhere else | `LanternUI.send_toast/3`, or a flash when you leave the page | an `alert` in the page |
| something is wrong on this page | `alert color="danger"`, `empty_state kind="error"` | a toast, which goes away |
| nothing to show | `empty_state` with `kind` | a sentence in grey |
| content that loads | `skeleton` of about its size | `loading`, which is for inside a control |
| how long ago | `relative_time` | text that you format on the server |
| a text to copy | `copy_button`, `copy_field` | a hook of your own |
| the headings of a long text, to jump to | `toc` around the text | `navlist`, which does not follow the reading |
| what few people need | `collapsible` | a click that shows and hides it |
| boxes with lines between them | `flow_canvas` | a drawing library |
| a diagram written as text, such as Mermaid in a post | `diagram` with a renderer of the app | `flow_canvas`, which is for boxes people move; an SVG put into the page as HTML |
| what an AI agent does or asks | `LanternUI.Agent`; its module doc has the setup | parts of your own |
| an entry in a list of articles, posts or release notes | `post_card` | `list_row`, which is one dense line of an app; a `card` per entry |
| a status | `badge` with `color` and a word | color alone |
| instructions to follow one by one | `<ol data-steps>` in `prose` | `steps` |
| how far something is, in named steps | `steps` | a row of badges |
| actions of a row | `row_menu` in `:row_action` | three icon buttons on each row |
