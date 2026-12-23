defmodule LanternUI.Components.Menu do
  @moduledoc """
  `menubar/1` is a row of menus, as at the top of a text editor.

  Use it when one screen has many commands. For one list of actions use `dropdown`, and for the
  pages of an app use `navlist` or `tabs`.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Components.Button
  alias LanternUI.Components.Dropdown
  alias LanternUI.Components.Icon
  alias LanternUI.Deprecated
  alias LanternUI.Shared
  alias Phoenix.LiveView.JS

  @doc """
  A row of menus. Name it with `label`.

      <.menubar label="Document">
        <.menubar_menu label="File">
          <.menu_item phx-click="new">New</.menu_item>
          <.menu_item navigate="/files">Open…</.menu_item>
        </.menubar_menu>
        <.menubar_menu label="Edit">
          <.menu_item phx-click="undo">Undo</.menu_item>
        </.menubar_menu>
      </.menubar>

  It is one tab stop. The arrow keys, Home and End go through the row and through the open menu,
  and Escape goes back to the row.
  """
  attr(:id, :string, default: nil, doc: "DOM id. Generated when left out.")
  attr(:label, :string, required: true, doc: "Name for screen readers.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML attributes.")
  slot(:inner_block, required: true, doc: "The menus.")

  def menubar(assigns) do
    assigns = Shared.put_id(assigns, assigns.id, "menubar")

    ~H"""
    <div
      id={@id}
      role="menubar"
      aria-label={@label}
      class={Class.merge(["lui-menubar", @class])}
      phx-hook="LanternMenubar"
      {@rest}
    >
      {render_slot(@inner_block)}
    </div>
    """
  end

  @doc """
  One menu of a `menubar`.

      <.menubar_menu label="Edit">
        <.menu_item phx-click="undo">Undo</.menu_item>
        <.menu_item phx-click="redo" disabled={!@redo?}>Redo</.menu_item>
      </.menubar_menu>
  """
  attr(:id, :string, default: nil, doc: "DOM id. Generated when left out.")
  attr(:label, :string, required: true, doc: "Text in the row.")
  attr(:disabled, :boolean, default: false, doc: "Dims it, and the arrow keys skip it.")
  attr(:class, :any, default: nil, doc: "Extra classes on the list.")
  attr(:rest, :global, doc: "HTML attributes for the element around the menu.")
  slot(:inner_block, required: true, doc: "The items.")

  def menubar_menu(assigns) do
    assigns = Shared.put_id(assigns, assigns.id, "menubar-menu")

    ~H"""
    <div {@rest}>
      <button
        type="button"
        id={"#{@id}-trigger"}
        data-part="trigger"
        role="menuitem"
        disabled={@disabled}
        class="lui-menubar-trigger"
        aria-haspopup="menu"
        aria-expanded="false"
        aria-controls={"#{@id}-menu"}
        phx-mounted={JS.ignore_attributes(["aria-expanded", "tabindex"])}
      >
        {@label}
      </button>

      <div
        id={"#{@id}-menu"}
        data-part="menu"
        hidden
        phx-mounted={JS.ignore_attributes(["hidden", "style"])}
        role="menu"
        aria-labelledby={"#{@id}-trigger"}
        class={Class.merge(["lui-dropdown-menu", @class])}
      >
        {render_slot(@inner_block)}
      </div>
    </div>
    """
  end

  @doc """
  An item. It is a link when it has `navigate`, `patch` or `href`, and a button otherwise.

      <.menu_item phx-click="undo">Undo</.menu_item>
      <.menu_item navigate="/files">Open…</.menu_item>
      <.menu_item color="danger" phx-click="delete">Delete</.menu_item>
  """
  attr(:navigate, :string, default: nil, doc: "Go to another LiveView.")
  attr(:patch, :string, default: nil, doc: "Change the URL of this LiveView.")
  attr(:href, :string, default: nil, doc: "Load a page, here or on another site.")

  attr(:color, :string,
    default: "neutral",
    values: ~w(neutral danger),
    doc: "`danger` for what cannot be undone."
  )

  attr(:disabled, :boolean, default: false, doc: "Dims it, and the arrow keys skip it.")

  attr(:disabled_reason, :string,
    default: nil,
    doc: "Why it is `disabled`, under the text. The arrow keys then stop there."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")

  attr(:rest, :global,
    include: ~w(method download target rel replace),
    doc: "HTML and `phx-*` attributes for the button or link."
  )

  slot(:inner_block, required: true, doc: "Text, or an icon and text.")

  def menu_item(assigns) do
    if assigns.navigate || assigns.patch || assigns.href,
      do: Dropdown.dropdown_link(assigns),
      else: Dropdown.dropdown_button(assigns)
  end

  @doc """
  A line between groups of items.

      <.menu_separator />
  """
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML attributes.")

  def menu_separator(assigns), do: Dropdown.dropdown_separator(assigns)

  @doc """
  Deprecated. Use `dropdown/1`, which takes the same items:

      <.menu label="Actions"><.menu_item phx-click="rename">Rename</.menu_item></.menu>
      <.dropdown label="Actions"><.menu_item phx-click="rename">Rename</.menu_item></.dropdown>
  """
  attr(:id, :string, default: nil, doc: "DOM id. Generated when left out.")
  attr(:label, :string, default: nil, doc: "Text of the button.")
  attr(:disabled, :boolean, default: false, doc: "Disables the button.")

  attr(:placement, :string,
    default: "bottom-start",
    values: ~w(bottom-start bottom-end top-start top-end),
    doc: "Side of the button, and the edge they share."
  )

  attr(:class, :any, default: nil, doc: "Extra classes on the list.")
  attr(:trigger_class, :any, default: nil, doc: "Extra classes on the button.")
  attr(:rest, :global, doc: "HTML attributes for the element around the button.")
  slot(:trigger, doc: "Content of the button, instead of `label`.")
  slot(:inner_block, required: true, doc: "The items.")

  @deprecated "Use dropdown/1. It takes the same items. Removed in 1.0."
  def menu(assigns) do
    Deprecated.warn(:menu, "<.dropdown>")

    ~H"""
    <Dropdown.dropdown id={@id} placement={@placement} class={@class} {@rest}>
      <:toggle>
        <Button.button disabled={@disabled} class={@trigger_class}>
          {@label}
          <Icon.icon :if={@trigger == []} name="chevron-down" />
          {render_slot(@trigger)}
        </Button.button>
      </:toggle>
      {render_slot(@inner_block)}
    </Dropdown.dropdown>
    """
  end
end
