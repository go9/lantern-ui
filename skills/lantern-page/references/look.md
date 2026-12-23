# The look

The components have their sizes, colors and spacing. A page adds almost none.

## Space

- `page_shell` has the gutter. `stack gap="lg"` stands between the parts of a page, `gap="md"` inside one.
- A list or a dashboard has the full width. A form is `page_container width="narrow"`.
- A page that needs more than `stack`, `detail_layout`, `card_grid` and `stat_grid` is probably two pages.

## Text and color

With `lantern_ui_tailwind.css` these are classes. Without it, use the variable in a stylesheet.

| For | Class | Variable |
|---|---|---|
| text | `text-foreground` | `--lantern-fg` |
| labels, second lines | `text-foreground-soft` | `--lantern-fg-muted` |
| dates, ids, counts | `text-foreground-softest` | `--lantern-fg-subtle` |
| 12px, help under something | `text-caption` | `--lantern-text-caption` |
| 11px, dense rows | `text-meta`, `text-mono-meta` for ids | `--lantern-text-meta` |
| good, needs attention, wrong | `text-success`, `text-warning`, `text-danger` | `--lantern-success` and so on |

The accent is for the main action and the open menu item. Do not add a second one.

A link in text or in a table cell is `<.link navigate={~p"/customers/7"} class="lui-link">`: the color of the text, underlined. A link that is an action is a `button` with `navigate`.

A Tailwind class on a component wins over Lantern's own style, so `class="mt-4"` or `class="max-w-60"` works. Use it for place and width. For another size or color the component has an attribute.

## Words

- Buttons say what happens: "Create order", not "Submit".
- An empty state says what is missing in a few words, then one action. "No orders yet", not "There is currently no data to display".
- An error says what did not work and what to do. Never the text of an exception.
- Do not explain the page. Add help to a field only when people get it wrong without.

## Phones

At 390 wide the page has no sideways scroll. `hide_below="sm"` on a `:col` hides what is not needed to choose a row; the first column and the status stay.
