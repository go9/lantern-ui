defmodule LanternUI.Components.TopShell do
  @moduledoc """
  A page frame with the navigation in a bar at the top, for an app with a few sections.
  With more, use `app_shell/1`, which has a sidebar.
  """
  use Phoenix.Component

  alias LanternUI.{Class, Shared}
  alias LanternUI.Components.Icon
  alias Phoenix.LiveView.JS

  @doc """
  The bar and the page under it.

      <.top_shell id="web">
        <:brand><a href="/">Acme</a></:brand>
        <:nav>
          <.top_nav_item label="Recipes" navigate="/recipes" active />
          <.top_nav_item label="Settings" navigate="/settings" />
        </:nav>
        <:search><.command_trigger target="search" label="Search recipes" /></:search>
        <:actions><.button size="sm">New recipe</.button></:actions>
        Your page
      </.top_shell>

  The bar stays at the top while the page scrolls. On a narrow screen the links are behind a menu
  button, and the search is its icon. Escape closes the menu.

  `--lantern-top-shell-h` is the height of the bar, for something of yours that has to stick
  under it.
  """
  attr(:id, :string, required: true, doc: "Element id. The parts get theirs from it.")

  attr(:width, :string,
    default: "wide",
    values: ~w(prose wide full),
    doc: "Widest the page gets: a column to read, a workspace, or no limit."
  )

  attr(:nav_label, :string,
    default: nil,
    doc: "Name of the navigation for screen readers. Without it: `Main`."
  )

  attr(:menu_label, :string,
    default: nil,
    doc: "Name of the menu button on a narrow screen. Without it: `Menu`."
  )

  attr(:main_id, :string,
    default: nil,
    doc: "Id of the `<main>` element, for a skip link. Without it: the id with `-main`."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:main_class, :any, default: nil, doc: "Extra classes on the `<main>` element.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")

  slot(:brand, required: true, doc: "Logo and name, often a link home.")
  slot(:nav, doc: "The `top_nav_item/1`s.")
  slot(:search, doc: "In the middle, usually a `command_trigger/1`.")
  slot(:actions, doc: "At the end: a button, the user menu.")
  slot(:subheader, doc: "A second row that stays at the top, such as a toolbar.")
  slot(:inner_block, required: true, doc: "The page.")

  def top_shell(assigns) do
    assigns = assign(assigns, :main_id, assigns.main_id || "#{assigns.id}-main")

    ~H"""
    <div
      id={@id}
      class={Class.merge(["lui-top", @class])}
      data-width={@width}
      phx-window-keydown={close_nav(@id)}
      phx-key="Escape"
      {@rest}
    >
      <header class="lui-top-bar">
        <div class="lui-top-bar-inner">
          <button
            :if={@nav != []}
            type="button"
            id={"#{@id}-nav-toggle"}
            class="lui-top-nav-toggle"
            data-part="nav-toggle"
            aria-label={@menu_label || Shared.translate("Menu")}
            aria-expanded="false"
            aria-controls={"#{@id}-nav"}
            phx-click={toggle_nav(@id)}
          >
            <Icon.icon name="bars-3" />
          </button>
          <div class="lui-top-brand">{render_slot(@brand)}</div>
          <nav
            :if={@nav != []}
            id={"#{@id}-nav"}
            class="lui-top-nav"
            data-part="nav"
            aria-label={@nav_label || Shared.translate("Main")}
            phx-click={close_nav(@id)}
          >
            {render_slot(@nav)}
          </nav>
          <div :if={@search != []} class="lui-top-search">{render_slot(@search)}</div>
          <div :if={@actions != []} class="lui-top-actions">{render_slot(@actions)}</div>
        </div>
      </header>
      <div :if={@subheader != []} class="lui-top-sub" data-part="subheader">
        <div class="lui-top-sub-inner">{render_slot(@subheader)}</div>
      </div>
      <main id={@main_id} class={Class.merge(["lui-top-main", @main_class])} tabindex="-1">
        {render_slot(@inner_block)}
      </main>
    </div>
    """
  end

  defp toggle_nav(id) do
    JS.toggle_attribute({"data-nav-open", "true"}, to: "##{id}")
    |> JS.toggle_attribute({"aria-expanded", "true", "false"}, to: "##{id}-nav-toggle")
  end

  defp close_nav(id) do
    JS.remove_attribute("data-nav-open", to: "##{id}")
    |> JS.set_attribute({"aria-expanded", "false"}, to: "##{id}-nav-toggle")
  end

  @doc """
  A link in the bar.

      <.top_nav_item label="Recipes" navigate="/recipes" icon="document" active />
  """
  attr(:label, :string, required: true, doc: "Text of the link.")
  attr(:navigate, :string, default: nil, doc: "Go to another LiveView.")
  attr(:patch, :string, default: nil, doc: "Patch the current LiveView.")
  attr(:href, :string, default: nil, doc: "Load a page.")
  attr(:active, :boolean, default: false, doc: "Marks the current section.")

  attr(:icon, :string,
    default: nil,
    doc: "Icon before the text: a Lantern icon name, or a `hero-*` class from your app."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")

  def top_nav_item(assigns) do
    ~H"""
    <.link
      navigate={@navigate}
      patch={@patch}
      href={@href}
      class={Class.merge(["lui-top-nav-item", @class])}
      aria-current={@active && "page"}
      {@rest}
    >
      <Icon.icon :if={@icon} name={@icon} />
      <span>{@label}</span>
    </.link>
    """
  end

  @doc """
  A button that looks like a search field and opens a `command/1` palette.

      <.command_trigger target="search" label="Search recipes" />
      <.command id="search" placeholder="Search recipes">
        <.command_item phx-click="open_soup">Soup</.command_item>
      </.command>
  """
  attr(:target, :string, required: true, doc: "Id of the `command/1` to open.")
  attr(:label, :string, default: nil, doc: "Text of the button. Without it: `Search`.")
  attr(:shortcut, :any, default: "⌘K", doc: "Text at the end. `nil` hides it.")
  attr(:id, :string, default: nil, doc: "Element id.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")

  def command_trigger(assigns) do
    ~H"""
    <button
      type="button"
      id={@id}
      class={Class.merge(["lui-command-trigger", @class])}
      aria-haspopup="dialog"
      aria-controls={@target}
      phx-click={LanternUI.open_dialog(@target)}
      {@rest}
    >
      <Icon.icon name="magnifying-glass" />
      <span class="lui-command-trigger-label">{@label || Shared.translate("Search")}</span>
      <kbd :if={@shortcut} class="lui-command-trigger-kbd" aria-hidden="true">{@shortcut}</kbd>
    </button>
    """
  end
end
