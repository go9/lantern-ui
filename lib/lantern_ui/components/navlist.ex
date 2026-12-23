defmodule LanternUI.Components.Navlist do
  @moduledoc """
  Links in a column, for a sidebar or beside a settings page. `app_shell/1` has its own
  navigation, `nav_group/1` and `nav_item/1`.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Components.Icon
  alias Phoenix.LiveView.JS

  @doc """
  A list of links with a heading.

      <.navlist heading="Workspace">
        <.navlink navigate="/" icon="home" active>Dashboard</.navlink>
        <.navlink navigate="/people" icon="users">People</.navlink>
      </.navlist>

  The heading names the `<nav>` too. Without one, give it an `aria-label`.
  """
  attr(:heading, :string, default: nil, doc: "Heading over the links.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")
  slot(:inner_block, required: true, doc: "The `navlink/1`s.")

  def navlist(assigns) do
    ~H"""
    <nav
      class={Class.merge(["lui-navlist", @class])}
      aria-label={!@rest[:"aria-label"] && @heading}
      {@rest}
    >
      <div :if={@heading} class="lui-navlist-heading">{@heading}</div>
      {render_slot(@inner_block)}
    </nav>
    """
  end

  @doc """
  One link, or a button when it has no address.

      <.navlink navigate="/people" active>People</.navlink>
      <.navlink phx-click="invite" icon="plus">Invite someone</.navlink>

  With `:item`s it is a group that opens and closes. It starts open when one of them is `active`;
  after that the browser keeps what the person chose. The group itself is not a link.

      <.navlink icon="cog">
        Settings
        <:item navigate="/settings" active>General</:item>
        <:item navigate="/settings/team">Team</:item>
      </.navlink>
  """
  attr(:expanded, :boolean,
    default: false,
    doc: "Starts a group open when none of its items is active."
  )

  attr(:active, :boolean, default: false, doc: "Marks the current page.")
  attr(:navigate, :string, default: nil, doc: "Go to another LiveView.")
  attr(:patch, :string, default: nil, doc: "Patch the current LiveView.")
  attr(:href, :string, default: nil, doc: "Load a page.")

  attr(:icon, :string,
    default: nil,
    doc: "Icon before the text: a Lantern icon name, or a `hero-*` class from your app."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")

  attr(:rest, :global, include: ~w(method), doc: "HTML and `phx-*` attributes.")

  slot(:inner_block, required: true, doc: "The text.")

  slot :item, doc: "Links of the group." do
    attr(:navigate, :string, doc: "Go to another LiveView.")
    attr(:patch, :string, doc: "Patch the current LiveView.")
    attr(:href, :string, doc: "Load a page.")
    attr(:active, :boolean, doc: "Marks the current page, and opens the group.")
  end

  def navlink(%{item: [_ | _]} = assigns) do
    assigns = assign(assigns, :open, assigns.expanded || Enum.any?(assigns.item, & &1[:active]))

    ~H"""
    <details
      class={Class.merge(["lui-navlink-group", @class])}
      open={@open}
      phx-mounted={JS.ignore_attributes(["open"])}
      {@rest}
    >
      <summary class={["lui-navlink", @active && "lui-navlink-active"]}>
        <Icon.icon :if={@icon} name={@icon} class="lui-navlink-icon" />
        {render_slot(@inner_block)}
        <Icon.icon name="chevron-right" class="lui-navlink-chevron" />
      </summary>
      <div class="lui-navlink-items">
        <.link
          :for={item <- @item}
          class={["lui-navlink", item[:active] && "lui-navlink-active"]}
          navigate={item[:navigate]}
          patch={item[:patch]}
          href={item[:href]}
          aria-current={item[:active] && "page"}
        >
          {render_slot(item)}
        </.link>
      </div>
    </details>
    """
  end

  def navlink(assigns) do
    assigns = assign(assigns, :link?, assigns.navigate || assigns.patch || assigns.href)

    ~H"""
    <.link
      :if={@link?}
      class={Class.merge(["lui-navlink", @active && "lui-navlink-active", @class])}
      navigate={@navigate}
      patch={@patch}
      href={@href}
      aria-current={@active && "page"}
      {@rest}
    >
      <Icon.icon :if={@icon} name={@icon} class="lui-navlink-icon" />
      {render_slot(@inner_block)}
    </.link>
    <button
      :if={!@link?}
      type="button"
      class={Class.merge(["lui-navlink", @active && "lui-navlink-active", @class])}
      aria-current={@active && "page"}
      {@rest}
    >
      <Icon.icon :if={@icon} name={@icon} class="lui-navlink-icon" />
      {render_slot(@inner_block)}
    </button>
    """
  end
end
