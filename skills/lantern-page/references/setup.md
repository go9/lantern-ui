# The first page of an app

The README of `lantern_ui` has the dependency, the two stylesheets and the hooks. Check all three in `assets/css/app.css` and `assets/js/app.js`.

## daisyUI

A new Phoenix 1.8 app comes with daisyUI. Lantern does not use it, and it gives the page a background of its own. In a new app, take it out: the `@plugin` blocks with `daisyui` in `app.css`, and `:daisyui` in `mix.exs`. In an app whose pages still use its classes (`btn`, `card`, `alert`, also through `core_components.ex`) it stays until they are gone; the names do not clash.

## The text

At the end of `assets/css/app.css`, so that your own paragraphs have the size of the components:

```css
body { font: var(--lantern-text)/1.5 var(--lantern-font); }
```

## The frame

In `lib/my_app_web/components/layouts.ex`, below `use MyAppWeb, :html`:

```elixir
use LanternUI, only: [:layout, :toast]
```

`app/1` becomes the frame. Keep its other attributes, and give each menu item the name that its pages pass as `current`:

```elixir
attr :current, :string, default: nil, doc: "the open page, to mark it in the menu"

def app(assigns) do
  ~H"""
  <.app_shell id="app">
    <:brand><span class="lui-brand-name">My app</span></:brand>
    <:sidebar>
      <.nav_item label="Orders" icon="inbox" navigate={~p"/orders"} active={@current == "orders"} />
    </:sidebar>
    {render_slot(@inner_block)}
  </.app_shell>
  <.toast_group id="toasts" flash={@flash} />
  """
end
```

The menu lists pages, about seven at most, settings last. More than that goes in `nav_group`s with a `label`. An `icon` is a name from `mix lantern.inventory icon`, or a heroicon as `hero-users`.

In a new app, point `/` at your first page and delete the logo, the links and the width limit in `app/1`, then `PageController`, its HTML and its test. `flash_group/1` and `theme_toggle/1` have no caller then: delete them too. `toast_group` shows the flashes, and says when the connection is lost.

## Dark mode

Lantern is dark when the system is, or when `<html>` has the class `dark`, and light when that has `light`. The switch of a new Phoenix app sets only `data-theme`: in `root.html.heex`, start `setTheme` with

```js
document.documentElement.classList.toggle("dark", theme === "dark")
document.documentElement.classList.toggle("light", theme === "light")
```

## In a page

A page that is not generated needs these two lines under `use MyAppWeb, :live_view`. The first leaves out the `button`, `input` and `table` that Phoenix generates:

```elixir
import MyAppWeb.CoreComponents, only: []
use LanternUI
```
