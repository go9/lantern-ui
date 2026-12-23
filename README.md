<img src="docs/images/logo.svg" alt="" width="56">

# LanternUI

Phoenix LiveView components rendered on the server: forms, tables, overlays, charts and app
layout. Plain CSS and small hooks. No React, no Tailwind needed.

[See every component live](https://lantern-demo.flickercloud.com) · [API docs](https://hexdocs.pm/lantern_ui)

## Install

In a Phoenix 1.8 app called `my_app`:

```elixir
# mix.exs, in deps. Then run: mix deps.get
{:lantern_ui, "~> 0.12"},
```

```css
/* assets/css/app.css, below the tailwindcss import. Without Tailwind, the first is lantern_ui_theme.css. */
@import "../../deps/lantern_ui/priv/static/lantern_ui_tailwind.css";
@import "../../deps/lantern_ui/priv/static/lantern_ui.css";
```

```js
// assets/js/app.js, below the other imports
import LanternHooks from "../../deps/lantern_ui/priv/static/lantern_ui_hooks.js"
```

```js
  // assets/js/app.js, in place of the `hooks:` line
  hooks: {...colocatedHooks, ...LanternHooks},
```

Components for apps with an AI agent (what it is doing, what it asks, what it changed) are a part of
their own: see [`LanternUI.Agent`](https://hexdocs.pm/lantern_ui/LanternUI.Agent.html).

## A first form

`button`, `input` and a few others are also in the `CoreComponents` that Phoenix generates. The
`import ... only: []` line leaves those out of this page, so `mix phx.gen.live` pages keep working.

```elixir
# lib/my_app_web/live/signup_live.ex
defmodule MyAppWeb.SignupLive do
  use MyAppWeb, :live_view
  import MyAppWeb.CoreComponents, only: []
  use LanternUI

  def mount(_params, _session, socket), do: {:ok, assign_form(socket, signup(%{}))}

  def handle_event("validate", %{"signup" => params}, socket),
    do: {:noreply, assign_form(socket, %{signup(params) | action: :validate})}

  def handle_event("save", %{"signup" => params}, socket) do
    case Ecto.Changeset.apply_action(signup(params), :insert) do
      {:ok, signup} -> {:noreply, put_flash(socket, :info, "Saved #{signup.email}")}
      {:error, changeset} -> {:noreply, assign_form(socket, changeset)}
    end
  end

  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash}>
      <.form for={@form} id="signup" phx-change="validate" phx-submit="save">
        <.input field={@form[:email]} label="Email" />
        <.select field={@form[:plan]} label="Plan" options={[{"Free", "free"}, {"Team", "team"}]} />
        <.button type="submit" variant="solid">Save</.button>
      </.form>
    </Layouts.app>
    """
  end

  defp assign_form(socket, changeset), do: assign(socket, form: to_form(changeset, as: :signup))

  defp signup(params) do
    {%{}, %{email: :string, plan: :string}}
    |> Ecto.Changeset.cast(params, [:email, :plan])
    |> Ecto.Changeset.validate_required([:email, :plan])
  end
end
```

```elixir
    # lib/my_app_web/router.ex, below `get "/", PageController, :home`
    live "/signup", SignupLive
```

## More

[Theming](docs/theming.md) · [Recipes for whole pages](docs/recipes.md) ·
[Component notes](docs/components.md) · [Upgrading](docs/UPGRADING.md) · [Changelog](CHANGELOG.md) ·
[Working on the library](https://github.com/go9/lantern-ui/blob/main/AGENTS.md)

For coding agents: [`llms.txt`](https://github.com/go9/lantern-ui/blob/main/llms.txt), `mix lantern.install_skills`,
`mix lantern.gen.page list Orders`, `mix lantern.inventory` and `mix lantern.lint`.

MIT, see [LICENSE](LICENSE).
