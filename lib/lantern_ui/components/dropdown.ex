defmodule LanternUI.Components.Dropdown do
  @moduledoc """
  `dropdown/1` is a button that opens a list of actions and links.

  The items are `dropdown_button/1` and `dropdown_link/1`. `dropdown_header/1`,
  `dropdown_separator/1` and `dropdown_custom/1` go between them.

  To choose a value in a form use `select`. For content that is not a list use `popover`.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Components.Button
  alias LanternUI.Components.Icon
  alias LanternUI.Deprecated
  alias LanternUI.Shared

  @item_colors ~w(neutral danger)

  @doc """
  Opens a list of actions.

      <.dropdown label="Actions">
        <.dropdown_button phx-click="rename">Rename</.dropdown_button>
        <.dropdown_link navigate="/projects/1/settings">Settings</.dropdown_link>
        <.dropdown_separator />
        <.dropdown_button color="danger" phx-click="delete">Delete</.dropdown_button>
      </.dropdown>

  Put another button in the `toggle` slot, for example an icon:

      <.dropdown placement="bottom-end">
        <:toggle>
          <.button size="icon" variant="ghost" label="File actions">
            <.icon name="ellipsis-horizontal" />
          </.button>
        </:toggle>
        <.dropdown_button phx-click="download">Download</.dropdown_button>
      </.dropdown>

  Choosing an item, Escape and a click outside close it. The arrow keys, Home, End and the
  first letters of an item move through it.
  """
  attr(:id, :string, default: nil, doc: "DOM id. Generated when left out.")
  attr(:label, :string, default: nil, doc: "Text of the button.")
  attr(:disabled, :boolean, default: false, doc: "Disables the button with the `label`.")

  attr(:placement, :string,
    default: "bottom-start",
    values: ~w(bottom-start bottom-end top-start top-end),
    doc: "Side of the button, and the edge they share. It flips when there is no room."
  )

  attr(:class, :any, default: nil, doc: "Extra classes on the list.")
  attr(:toggle_class, :any, default: nil, doc: "Deprecated. Use the `toggle` slot.")
  attr(:rest, :global, doc: "HTML attributes for the element around the button.")
  slot(:toggle, doc: "Your own `button`, instead of `label`.")
  slot(:inner_block, required: true, doc: "The items.")

  def dropdown(assigns) do
    Deprecated.warn_attrs(:dropdown, assigns, toggle_class: "the toggle slot")
    assigns = Shared.put_id(assigns, assigns.id, "dropdown")

    ~H"""
    <div
      id={@id}
      class="lui-dropdown"
      phx-hook="LanternDropdown"
      phx-mounted={Shared.ignore_popup_attrs("menu")}
      data-zag
      data-placement={@placement || "bottom-start"}
      {@rest}
    >
      <div data-scope="menu" data-part="trigger">
        <Button.button
          :if={@toggle == []}
          type="button"
          disabled={@disabled}
          class={@toggle_class}
          aria-haspopup="menu"
          aria-expanded="false"
          aria-label={!@label && Shared.translate("Actions")}
        >
          {@label}
          <Icon.icon name="chevron-down" />
        </Button.button>
        {render_slot(@toggle)}
      </div>

      <div data-scope="menu" data-part="positioner" popover="manual">
        <div
          data-scope="menu"
          data-part="content"
          hidden
          role="menu"
          class={Class.merge(["lui-dropdown-menu", @class])}
        >
          {render_slot(@inner_block)}
        </div>
      </div>
    </div>
    """
  end

  @doc """
  An item that runs an action.

      <.dropdown_button phx-click="archive"><.icon name="folder" /> Archive</.dropdown_button>
      <.dropdown_button color="danger" phx-click="delete">Delete</.dropdown_button>

  An item can hold a choice. `checked` gives it a check mark, and `radio` says only one of them
  is on. `keep_open` leaves the list open, for choosing more than one:

      <.dropdown_button checked={@archived?} keep_open phx-click="toggle-archived">
        Show archived
      </.dropdown_button>
      <.dropdown_button
        :for={sort <- ~w(Newest Oldest)}
        radio
        checked={@sort == sort}
        phx-click="sort"
        phx-value-by={sort}
      >
        {sort}
      </.dropdown_button>

  An item that is off can say why:

      <.dropdown_button disabled={!@owner?} disabled_reason="Only owners can." phx-click="transfer">
        Transfer
      </.dropdown_button>
  """
  attr(:color, :string,
    default: "neutral",
    values: @item_colors,
    doc: "`danger` for what cannot be undone."
  )

  attr(:checked, :boolean,
    default: nil,
    doc: "Whether the choice is on. Leave it out for an item that runs an action."
  )

  attr(:radio, :boolean, default: false, doc: "Only one of the items with `checked` is on.")
  attr(:keep_open, :boolean, default: false, doc: "Leave the list open after choosing it.")
  attr(:disabled, :boolean, default: false, doc: "Dims it, and the arrow keys skip it.")

  attr(:disabled_reason, :string,
    default: nil,
    doc: "Why it is `disabled`, under the text. The arrow keys then stop there."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes for the button.")
  slot(:inner_block, required: true, doc: "Text, or an icon and text.")

  def dropdown_button(assigns) do
    assigns = assign_reason(assigns)

    ~H"""
    <button
      type="button"
      class={Class.merge(["lui-dropdown-item", @class])}
      role={
        if(@checked == nil, do: "menuitem", else: (@radio && "menuitemradio") || "menuitemcheckbox")
      }
      aria-checked={@checked != nil && to_string(@checked)}
      data-danger={@color == "danger"}
      disabled={@disabled && !@reason}
      aria-disabled={@reason && "true"}
      data-keep-open={@keep_open || !!@reason}
      tabindex="-1"
      {@rest}
    >
      <Icon.icon :if={@checked != nil} name="check" class="lui-dropdown-check" />
      {render_slot(@inner_block)}
      <small :if={@reason}>{@reason}</small>
    </button>
    """
  end

  @doc """
  An item that goes somewhere. It is a link, so people can open it in a new tab.

      <.dropdown_link navigate="/orders">Orders</.dropdown_link>
      <.dropdown_link href="/logout" method="delete">Sign out</.dropdown_link>
  """
  attr(:navigate, :string, default: nil, doc: "Go to another LiveView.")
  attr(:patch, :string, default: nil, doc: "Change the URL of this LiveView.")
  attr(:href, :string, default: nil, doc: "Load a page, here or on another site.")

  attr(:color, :string,
    default: "neutral",
    values: @item_colors,
    doc: "`danger` for what cannot be undone."
  )

  attr(:disabled, :boolean,
    default: false,
    doc: "Dims it, takes its target away, and the arrow keys skip it."
  )

  attr(:disabled_reason, :string,
    default: nil,
    doc: "Why it is `disabled`, under the text. The arrow keys then stop there."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")

  attr(:rest, :global,
    include: ~w(method download target rel replace),
    doc: "HTML and `phx-*` attributes for the link."
  )

  slot(:inner_block, required: true, doc: "Text, or an icon and text.")

  def dropdown_link(assigns) do
    assigns = assign_reason(assigns)

    ~H"""
    <.link
      :if={!@disabled}
      class={Class.merge(["lui-dropdown-item", @class])}
      role="menuitem"
      data-danger={@color == "danger"}
      navigate={@navigate}
      patch={@patch}
      href={@href}
      tabindex="-1"
      {@rest}
    >
      {render_slot(@inner_block)}
    </.link>
    <a
      :if={@disabled}
      class={Class.merge(["lui-dropdown-item", @class])}
      role="menuitem"
      data-danger={@color == "danger"}
      data-disabled={!@reason}
      aria-disabled="true"
      data-keep-open={!!@reason}
      tabindex="-1"
      {Shared.inert(@rest)}
    >
      {render_slot(@inner_block)}
      <small :if={@reason}>{@reason}</small>
    </a>
    """
  end

  defp assign_reason(assigns) do
    reason = if assigns.disabled, do: assigns.disabled_reason
    rest = if reason, do: Shared.inert(assigns.rest), else: assigns.rest
    assign(assigns, reason: reason, rest: rest)
  end

  @doc """
  A title above a group of items.

      <.dropdown_header>report-q4.pdf</.dropdown_header>
  """
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML attributes.")
  slot(:inner_block, required: true, doc: "The title.")

  def dropdown_header(assigns) do
    ~H"""
    <div class={Class.merge(["lui-dropdown-header", @class])} {@rest}>
      {render_slot(@inner_block)}
    </div>
    """
  end

  @doc """
  A line between groups of items.

      <.dropdown_separator />
  """
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML attributes.")

  def dropdown_separator(assigns) do
    ~H"""
    <div class={Class.merge(["lui-dropdown-separator", @class])} role="separator" {@rest}></div>
    """
  end

  @doc """
  Something to read between the items. The arrow keys skip it, so keep controls out of it.

      <.dropdown_custom>Signed in as priya@example.com</.dropdown_custom>
  """
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML attributes.")
  slot(:inner_block, required: true, doc: "The content.")

  def dropdown_custom(assigns) do
    ~H"""
    <div class={Class.merge(["lui-dropdown-custom", @class])} {@rest}>
      {render_slot(@inner_block)}
    </div>
    """
  end
end
