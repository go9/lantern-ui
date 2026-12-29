# Which page, which parts

## Start from

| The page shows | Start from | Made of |
|---|---|---|
| many records | `mix lantern.gen.page list Orders` | `data_table` with `:tab`, `:col`, `:empty` |
| one record | `mix lantern.gen.page detail Orders` | `detail_layout`, `page_section`, `description_list`, `timeline` |
| settings | `mix lantern.gen.page settings Settings` | `settings_page`, `settings_form`, `danger_zone` |
| numbers over time | `mix lantern.gen.page dashboard Overview` | `stat_grid`, `chart_card`, `time_series_chart` |
| a form for one record | recipe "Form page" | `page_container`, `form_group`, `input`, `form_actions` |
| one long text with settings and versions | recipe "Editor page" | `detail_layout` with `:rail`, `textarea`, `navlist` |
| a log of requests, calls or events | recipe "Request log" | `data_table fill`, `side_panel`, `log_view` |
| a list beside the open item | recipe "Three-column inbox" | `list_row`, `side_panel` |
| a conversation | recipe "Conversation thread" | `message_scroller`, `message`, `textarea` |
| a run or a log | recipe "Run trace" | `timeline`, `log_view` |
| a sign-in | recipe "Sign-in page" | `card`, `input` (`type="code"` for a code from an app or a message), `button` |

The recipes are in `deps/lantern_ui/docs/recipes.md`, each under its name.

Every page is `<Layouts.app>` around one `<.page_shell>`, which has the title, the way back (`breadcrumbs`) and the `actions`.

## Use this, not that

| For | Use | Not |
|---|---|---|
| the title, the way back, page actions | `page_shell` | a heading in the body, `breadcrumb`, a "Back" button |
| rows to sort, filter or page through | `data_table`, with `loading` while they load and `empty_rows` before the first one | `table` with your own controls |
| a few rows inside a page | `table`, or `list_rows` with `list_row` when a row is one line; `flush` takes the frame away | `data_table` |
| the status filter of a list, up to five values beside "All" | `:tab` of `data_table` with `count`; on a phone the row scrolls sideways | `:filter` for the same field as well, or CSS that wraps the row |
| the filters of a list that is not a `data_table` | `filter_bar` | your own chips and popover |
| other filters | `:filter` of `data_table`, with `filter_picker` when each one is a choice from a list | your own selects above the table |
| what to do with the rows that people picked | `selection_bar` | a menu in the title bar |
| work that moves between columns | `board`, in the `:board` of a `data_table` when people also want it as rows | `sortable` lists side by side |
| a side panel with the facts of the record that the page is about | `:rail` of `detail_layout`, with a `description_list` | `side_panel`, a `card` per fact, a table |
| the open row of a table, beside it | `side_panel` after a `data_table fill`, with `row_patch` and `current_id` | a `modal`, a `sheet` |
| a part of a page | `page_section` | `card` |
| one thing among others like it, or a chart | `card`, `chart_card` | a card around the whole page |
| views of one thing | `tabs_list` with `patch` | tabs over different things |
| the areas of large settings | `:nav` of `settings_page` | tabs |
| a period or a layout to choose | `tabs_list variant="segmented" role="radiogroup"` in `index_toolbar` | a row of buttons |
| a choice from a short list | `select` | `autocomplete`, which is for long or remote lists |
| on or off, saved with a form or at once | `switch` | `checkbox`, which is for choosing several and for "I agree" |
| rows that are on or off and have fields, such as opening hours | `switch_row` | a `switch` that you line up with inputs |
| fields that people add and take away, such as links | `field_rows` | your own events for adding and removing |
| one setting that saves at once | `setting` in a `settings_section`; as a table of name, value and button `settings_table` | a Save button beside one field |
| several of a few choices, all in view | `toggle_group` | `select multiple`, which is for long lists |
| several choices that need a line of help | `checkbox_group` | a `checkbox` for each |
| words that people make up, such as labels | `tags_input` | an `input` with commas in it |
| files | `file_upload`; in a table of files: `variant="wrap"` with `upload_rows` in the table; what is in one: `file_preview` on its page | `live_file_input` with your own drop area |
| a short task | `modal`; up to three fields or a question about one thing, in the page: `inline_form` with `:if` | `sheet`, which is for reading beside the page |
| a title or a text that people change where it stands | `editable` | a `modal` with one field |
| "are you sure?" | `alert_dialog` | `modal`; `data-confirm` is enough for what can be undone |
| "it worked" | in a form that stays open `settings_form`, or `saved` of its `button`; else `LanternUI.send_toast/3`, or a flash when you leave the page | an `alert` in the page |
| something is wrong on this page | `alert color="danger"`, `empty_state kind="error"` | a toast, which goes away |
| nothing to show | `empty_state` with `kind` | a sentence in grey |
| content that loads | `skeleton` of about its size | `loading`, which is for inside a control |
| how long ago, a date, a time | `relative_time`, with `format` for the date or the time | text that you format on the server, which does not know the time zone of the reader |
| a text to copy | `copy_button`, `copy_field` | a hook of your own |
| a key that is shown once | `secret_dialog` with `LanternUI.show_secret/3`; `inline_secret` where an `inline_form` made it | an assign, which stays in the page |
| a word that needs explaining | `hint` of `setting` or `settings_section`; else `info_tip` | a paragraph under each field |
| HTML from an editor or from Markdown | `prose`; `<ol data-steps>` in it for instructions | a class for each heading |
| the headings of a long text, to jump to | `toc` around the text | `navlist`, which does not follow the reading |
| what few people need | `collapsible` | a click that shows and hides it |
| boxes with lines between them | `flow_canvas` | a drawing library |
| what an AI agent does or asks | `LanternUI.Agent`; its module doc has the setup | parts of your own |
| an entry in a list of articles, posts or release notes | `post_card` | `list_row`, which is one dense line of an app; a `card` per entry |
| a status | `badge` with `color` and a word; of checks, and of what is only said: `result_list` | color alone |
| how far something is, in named steps; with a `title`, numbered steps to do and what they need | `steps`; as small marks in a row: `progress` with `size="xs"` and `:part`s | a row of badges, a `settings_section` for each step |
| actions of a row | `row_menu` in `:row_action` | three icon buttons on each row |
