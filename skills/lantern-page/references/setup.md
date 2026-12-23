# The first page of an app

The README of `lantern_ui` has the dependency, the two stylesheets and the hooks. Check all three in `assets/css/app.css` and `assets/js/app.js`. Then:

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
  <.toast_group flash={@flash} />
  """
end
```

The menu lists pages, about seven at most, settings last. More than that goes in `nav_group`s with a `label`. Delete the logo, the links and the width limit that Phoenix put in `app/1`.

## Dark mode

Lantern is dark when the system is. An app with its own switch sets the class `dark` or `light` on `<html>`. The switch of a new Phoenix app sets `data-theme` instead: in `root.html.heex`, let `setTheme` set the class too, for each theme it can choose:

```js
const dark = theme === "system" ? systemTheme() === "dark" : theme === "dark"
document.documentElement.classList.toggle("dark", dark)
document.documentElement.classList.toggle("light", !dark)
```

## In a page

A page that is not generated needs these two lines under `use MyAppWeb, :live_view`. The first leaves out the `button`, `input` and `table` that Phoenix generates:

```elixir
import MyAppWeb.CoreComponents, only: []
use LanternUI
```
