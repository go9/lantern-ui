# Component notes

Longer notes on some components. Every attribute and slot is in the component's module docs.

## Summary stats

`stat_card/1` exposes the same compact metric presentation used by the data
table overview. Use it for a single metric, or use the slot-driven
`stat_grid/1` for responsive groups. The grid wraps cards from the same
9.5rem basis, so one, two, or many cards fill wide layouts and reflow at narrow
widths without caller breakpoints.

```heex
<.stat_card label="Open orders" value={42} icon="hero-inbox" />

<.stat_grid aria-label="Order summary">
  <:stat label="Open" value={42} />
  <:stat label="Shipped" href={~p"/orders?status=shipped"}>{128}</:stat>
</.stat_grid>

<.stat_grid aria-label="Store health">
  <:stat label="Products" value={@product_count} />
  <:stat label="Low stock" value={@low_stock_count} description="Needs attention" />
  <:stat label="Orders" value={@order_count} />
  <:stat label="Revenue" value={@formatted_revenue} />
</.stat_grid>
```

`stat_card/1` requires `label` and `value`. Every `stat_grid/1` `:stat` slot
requires `label`; provide its metric through either the `value` attribute or
inner slot content, as shown above. `description`, host heroicon `icon`, `href`,
and `class` are optional. Cards without `href` render as non-interactive
`div`s; cards with `href` render as links, and cards with `on_click` as buttons. Readings that
filter the list below them are a `variant="strip"`: always the same ones in the same order, with a
quiet 0 when there is nothing. Calculations, formatting, trends,
charts, and navigation state remain caller-owned.

## Skeleton placeholders

`Skeleton.skeleton/1` is decorative and needs no JavaScript or Tailwind. Its
bundled `lui-skeleton` CSS makes the default placeholder full width and one line
high; `class` or `style` can supply application-specific geometry. Mark the
surrounding loading region busy and give that region an accessible name:

```heex
<section aria-busy="true" aria-label="Loading profile">
  <LanternUI.Components.Skeleton.skeleton
    class="profile-avatar-placeholder"
    style="width: 3rem; height: 3rem; border-radius: 9999px;"
  />
  <LanternUI.Components.Skeleton.skeleton style="width: 12rem;" />
  <LanternUI.Components.Skeleton.skeleton style="height: 8rem; margin-top: 1rem;" />
</section>
```

Each skeleton renders with `aria-hidden="true"`. Its pulse automatically stops
when the user enables reduced motion.

## Accordion

```heex
<.accordion id="faq" prevent_all_closed>
  <.accordion_item id="shipping" open>
    <:header>Where do you ship?</:header>
    <:panel>Worldwide.</:panel>
  </.accordion_item>
  <.accordion_item id="returns" icon={false}>
    <:header class="font-semibold">What is the return window?</:header>
    <:panel class="prose">Thirty days.</:panel>
  </.accordion_item>
</.accordion>
```

Both ids are optional and generated when omitted. `multiple` allows several
panels open; `prevent_all_closed` keeps one open. The panel remains in the DOM
and is hidden when collapsed so ARIA relationships stay valid.

## Destructive confirmations

Use `alert_dialog/1` instead of hand-building destructive modal semantics. Its
four slots are required; cancel is focused first, backdrop clicks are ignored,
and Escape closes while restoring focus to the trigger.

```heex
<.button phx-click={LanternUI.open("delete-project")}>Delete…</.button>

<.alert_dialog id="delete-project">
  <:title>Delete this project?</:title>
  <:description>This permanently deletes the project and its data.</:description>
  <:cancel>
    <.button phx-click={LanternUI.close("delete-project")}>Cancel</.button>
  </:cancel>
  <:actions>
    <.button color="danger" phx-click="delete-project">Delete project</.button>
  </:actions>
</.alert_dialog>
```

The application owns action and cancel events. Use an alert dialog only for an
important, usually irreversible confirmation, not for informational content.

## Autocomplete

`autocomplete` filters its `options` in the browser and submits the chosen value. With `on_search`
the LiveView finds them instead:

```heex
<.autocomplete field={@form[:country]} options={@countries} clearable />

<.autocomplete field={@form[:user_id]} options={@users} on_search="search_users" debounce={250} />
```

The choice stays until the server sends another `value`, also when the chosen option is no longer
among the `options`.

## Command palette

`command` is a dialog with a search input over a list of actions. It opens with ⌘K or Ctrl+K, and
with `LanternUI.open/1` like a `modal`. The LiveView gets the text and renders the items
that match:

```heex
<.command id="cmd-k" on_search="command_search" on_select="command_select">
  <.command_item :for={ticket <- @results} value={ticket.id}>{ticket.title}</.command_item>
  <.command_empty :if={@results == []}>No ticket matches.</.command_empty>
</.command>
```

```elixir
def handle_event("command_search", %{"query" => query}, socket) do
  {:noreply, assign(socket, results: MyApp.Search.run(query))}
end

def handle_event("command_select", %{"value" => id}, socket) do
  {:noreply, push_navigate(socket, to: ~p"/tickets/#{id}")}
end
```

With `on_search={nil}` the palette filters its own items, for a fixed list of actions. An item with
its own `phx-click` runs that, and `on_select` is not sent.

The palette has no `<form>` and its events are named `command_*`, so it can sit in the layout of
every page without a clash with the host app's forms, events and test selectors.

## Money input

```heex
<.input field={@form[:amount]} type="money" label="Amount" />
```

Groups the amount while typing (`400,000`) and keeps the caret in place; needs
the `LanternMoney` hook. The field posts the visible string (`"400,000"`), so
parse it with `LanternUI.Money.parse/2` (`"400000"`), or pass `submit="raw"` to
post the plain number. Attrs: `currency` (`"$"`, `false` hides it), `decimals`
(0 or 2), `separator`, `decimal_mark`, `max_digits`.
