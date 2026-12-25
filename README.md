<img src="docs/images/logo.svg" alt="" width="56">

# LanternUI

Phoenix LiveView components rendered on the server: forms, tables, overlays, charts and app
layout. Plain CSS and small hooks. No React, no Tailwind needed.

[See every component live](https://lantern-demo.flickercloud.com) · [API docs](https://hexdocs.pm/lantern_ui)

## Install

In a Phoenix 1.8 app called `my_app`:

```elixir
# mix.exs, in deps. Then run: mix deps.get
{:lantern_ui, "~> 0.13"},
```

```css
/* assets/css/app.css, below the tailwindcss import. Without Tailwind, the first is lantern_ui_theme.css. */
@import "../../deps/lantern_ui/priv/static/lantern_ui_tailwind.css";
@import "../../deps/lantern_ui/priv/static/lantern_ui.css";
```

With Tailwind 3 the first is `lantern_ui_theme.css` as well, and `assets/tailwind.config.js` needs
`safelist: [{ pattern: /^lui-/ }]`. Without that line Tailwind 3 drops most of Lantern's styles.

```js
// assets/js/app.js, below the other imports
import LanternHooks from "../../deps/lantern_ui/priv/static/lantern_ui_hooks.js"
```

```js
  // assets/js/app.js, in place of the `hooks:` line
  hooks: {...colocatedHooks, ...LanternHooks},
```

```elixir
      # config/config.exs, in place of the `~w(js/app.js` line: adds --format=esm --splitting
      ~w(js/app.js --bundle --format=esm --splitting --target=es2022 --outdir=../priv/static/assets/js --external:/fonts/* --external:/images/* --alias:@=.),
```

```heex
    <%!-- lib/my_app_web/components/layouts/root.html.heex, in place of the `<script defer` line: type="module" --%>
    <script defer phx-track-static type="module" src={~p"/assets/js/app.js"}>
```

With the last two steps the script of a component loads when a page shows it, and Lantern adds
20 KB (compressed) to the first page. Without them everything still works, but it adds 113 KB.

Components for apps with an AI agent (what it is doing, what it asks, what it changed) are a part of
their own: see [`LanternUI.Agent`](https://hexdocs.pm/lantern_ui/LanternUI.Agent.html).

## A first page

A table that sorts, and a dialog with a form. `button`, `input` and a few others are also in the
`CoreComponents` that Phoenix generates. The `import ... only: []` line leaves those out of this
page, so `mix phx.gen.live` pages keep working.

```elixir
# lib/my_app_web/live/team_live.ex
defmodule MyAppWeb.TeamLive do
  use MyAppWeb, :live_view
  import MyAppWeb.CoreComponents, only: []
  use LanternUI

  def mount(_params, _session, socket) do
    people = [%{email: "joe@example.com", role: "admin"}, %{email: "kim@example.com", role: "member"}]
    {:ok, socket |> assign(people: people) |> assign_form(invite(%{}))}
  end

  def handle_params(params, _uri, socket),
    do: {:noreply, assign(socket, sort: params["sort"] || "email")}

  def handle_event("validate", %{"invite" => params}, socket),
    do: {:noreply, assign_form(socket, %{invite(params) | action: :validate})}

  def handle_event("save", %{"invite" => params}, socket) do
    case Ecto.Changeset.apply_action(invite(params), :insert) do
      {:ok, person} ->
        socket = socket |> update(:people, &[person | &1]) |> assign_form(invite(%{}))
        {:noreply, LanternUI.close(socket, "invite")}

      {:error, changeset} ->
        {:noreply, assign_form(socket, changeset)}
    end
  end

  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash}>
      <.page_section title="Team">
        <:actions>
          <.button variant="solid" phx-click={LanternUI.open("invite")}>Invite</.button>
        </:actions>
        <.table>
          <.table_head sort={@sort} patch_fn={&~p"/team?sort=#{&1}"}>
            <:col sort="email">Email</:col>
            <:col sort="role">Role</:col>
          </.table_head>
          <.table_body>
            <.table_row :for={person <- sorted(@people, @sort)}>
              <:cell>{person.email}</:cell>
              <:cell>{person.role}</:cell>
            </.table_row>
          </.table_body>
        </.table>
      </.page_section>

      <.modal id="invite" title="Invite a person">
        <.form for={@form} id="invite-form" phx-change="validate" phx-submit="save">
          <.stack>
            <.input field={@form[:email]} label="Email" />
            <.select field={@form[:role]} label="Role" options={[{"Admin", "admin"}, {"Member", "member"}]} />
          </.stack>
        </.form>
        <:footer>
          <.button type="submit" form="invite-form" variant="solid">Send</.button>
        </:footer>
      </.modal>
    </Layouts.app>
    """
  end

  defp sorted(people, "-" <> field), do: people |> sorted(field) |> Enum.reverse()
  defp sorted(people, "role"), do: Enum.sort_by(people, & &1.role)
  defp sorted(people, _email), do: Enum.sort_by(people, & &1.email)

  defp assign_form(socket, changeset), do: assign(socket, form: to_form(changeset, as: :invite))

  defp invite(params) do
    {%{}, %{email: :string, role: :string}}
    |> Ecto.Changeset.cast(params, [:email, :role])
    |> Ecto.Changeset.validate_required([:email, :role])
  end
end
```

```elixir
    # lib/my_app_web/router.ex, below `get "/", PageController, :home`
    live "/team", TeamLive
```

## More

[Theming](docs/theming.md) · [Recipes for whole pages](docs/recipes.md) ·
[Component notes](docs/components.md) · [Upgrading](docs/UPGRADING.md) · [Changelog](CHANGELOG.md) ·
[Working on the library](https://github.com/go9/lantern-ui/blob/main/AGENTS.md)

For coding agents: [`llms.txt`](https://github.com/go9/lantern-ui/blob/main/llms.txt), `mix lantern.install_skills`,
`mix lantern.gen.page list Orders`, `mix lantern.inventory` and `mix lantern.lint`.

MIT, see [LICENSE](LICENSE).
