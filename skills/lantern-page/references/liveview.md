# LiveView

The pages of `mix lantern.gen.page` do all of this. Copy it from there.

## State in the address

```elixir
def handle_params(params, _uri, socket) do
  {:noreply, socket |> assign(params: params) |> assign_async(:page, fn -> {:ok, %{page: Orders.list(params)}} end)}
end
```

`data_table` writes the address itself: `filters[0][field]`, `filters[0][op]`, `filters[0][value]`, `order_by[]`, `order_directions[]`, `page` and `page_size`. That is the format of [Flop](https://hexdocs.pm/flop), so `Flop.validate_and_run(Order, params, for: Order)` gives the rows and the `meta`. Without Flop, read them in the context and pass `meta` as a map: `params`, `current_page`, `total_pages`, `page_size` and `total_count`.

Treat them as input from a stranger: allow the fields you know, and never `String.to_atom/1`.

## Forms

```heex
<.form for={@form} id="order-form" phx-change="validate" phx-submit="save" class="lui-form-stack">
```

- `to_form(changeset, action: :validate)` on change; `input` shows an error once its field was used.
- `settings_form` has one Save, off until `dirty`. Compute `dirty` on the server: the changeset has changes.
- After a save that stays on the page, send a toast. After one that leaves it, `put_flash` and `push_navigate`.

## Without the server

- Dialogs: `phx-click={LanternUI.open_dialog("delete")}`, and `LanternUI.close_dialog("delete") |> JS.push("delete")` on the button that does it.
- Menus, popovers, accordions and tooltips open by themselves.
- The exception is `side_panel`, whose `open` is an assign. Its toggle needs `phx-click="toggle_panel"`, and sends `set_panel` with `%{"open" => open}` when the browser remembers another choice: handle both.
- A small thing of your own: `JS.toggle/1`, `JS.toggle_class/2`.

## Long and live lists

- `rows` of `data_table` can be a stream. A feed that grows is a stream too.
- Subscribe in `mount/3` when `connected?(socket)`. Load what changed, not the page.

## Tests

`{:ok, view, html} = live(conn, ~p"/orders")`: `html` still has the skeleton. `render_async(view)` waits for the data. Test a filter by its link and `assert_patch(view)`.
