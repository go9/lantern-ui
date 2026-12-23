defmodule LanternUI.Components.Accordion do
  @moduledoc """
  `accordion/1` holds sections that open and close in place. Each section is an
  `accordion_item/1`, the WAI-ARIA APG accordion pattern. For one section on its own use
  `collapsible/1`.

  The server renders every panel and the items marked `expanded` are open. The
  `LanternAccordion` hook (a `@zag-js/accordion` machine, loaded on demand) does the
  toggling and the arrow, Home and End keys, and keeps what is open across patches.
  When the server changes `value` or an `expanded`, that wins.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Shared

  @doc """
  Sections that open and close in place. One is open at a time unless `multiple`.

      <.accordion id="faq">
        <.accordion_item id="faq-plans" expanded>
          <:header>Can I change plans later?</:header>
          <:panel>Yes. The price changes from the next invoice.</:panel>
        </.accordion_item>
        <.accordion_item id="faq-cancel">
          <:header>What happens when I cancel?</:header>
          <:panel>You keep access until the period you paid for ends.</:panel>
        </.accordion_item>
      </.accordion>

  `value` lets the server open and close items: assign another list, and they follow.
  People can still open and close them, and `on_change` tells you. Keep `expanded` too,
  for the first paint before JavaScript connects.

      <.accordion id="checkout" value={@open} on_change="toggle">
        <.accordion_item id="address" expanded={"address" in @open}>
          <:header>Address</:header>
          <:panel>Street and city.</:panel>
        </.accordion_item>
      </.accordion>
  """
  attr(:id, :string, doc: "Stable accordion id. A unique id is generated when omitted.")

  attr(:class, :any, default: nil, doc: "Extra classes merged onto the accordion root.")

  attr(:multiple, :boolean,
    default: false,
    doc: "Allow more than one item to be expanded at once."
  )

  attr(:prevent_all_closed, :boolean,
    default: false,
    doc: "Keep at least one item expanded."
  )

  attr(:value, :list,
    default: nil,
    doc:
      "Ids of the open items. A new list wins over what a person opened; `[]` closes all. " <>
        "`nil` leaves it to `expanded`."
  )

  attr(:on_change, :string,
    default: nil,
    doc: "Event sent with `%{\"id\" => id, \"value\" => ids}` when a person toggles an item."
  )

  attr(:on_change_client, :string,
    default: nil,
    doc: "Name of a bubbling DOM `CustomEvent` dispatched on toggle."
  )

  attr(:rest, :global, doc: "HTML attributes. `phx-target` is where `on_change` goes.")
  slot(:inner_block, required: true, doc: "One or more `accordion_item/1` components.")

  def accordion(assigns) do
    assigns = Shared.put_id(assigns, assigns[:id], "accordion")

    ~H"""
    <div
      id={@id}
      class={Class.merge(["lui-accordion", @class])}
      phx-hook="LanternAccordion"
      phx-mounted={Shared.ignore_zag_attrs("accordion", ~w(aria-expanded hidden))}
      data-zag
      data-scope="accordion"
      data-part="root"
      data-multiple={to_string(!!@multiple)}
      data-prevent-all-closed={to_string(!!@prevent_all_closed)}
      data-value={@value && Jason.encode!(@value)}
      data-on-change={@on_change}
      data-on-change-client={@on_change_client}
      {@rest}
    >
      {render_slot(@inner_block)}
    </div>
    """
  end

  @doc """
  One section of an `accordion/1`: a heading that is a button, and its panel.

      <.accordion id="shipping-faq">
        <.accordion_item id="shipping">
          <:header>Where do you ship?</:header>
          <:panel>Anywhere with a post office.</:panel>
        </.accordion_item>
      </.accordion>
  """
  attr(:id, :string,
    doc:
      "Stable item id used to connect its header and panel. A unique id is generated when omitted."
  )

  attr(:class, :any, default: nil, doc: "Extra classes merged onto the item root.")

  attr(:expanded, :boolean,
    default: false,
    doc: "Whether the item is open, until a person toggles it."
  )

  attr(:icon, :boolean, default: true, doc: "Whether to render the built-in chevron.")
  attr(:rest, :global, doc: "Arbitrary HTML/`phx-*` attributes passed through.")

  slot :header, required: true, doc: "Always-visible header content." do
    attr(:class, :any, doc: "Extra classes merged onto the header button.")
  end

  slot :panel, required: true, doc: "Expandable panel content." do
    attr(:class, :any, doc: "Extra classes merged onto the panel content wrapper.")
  end

  def accordion_item(assigns) do
    assigns =
      assigns
      |> Shared.put_id(assigns[:id], "accordion-item")
      |> assign(:header_classes, Enum.map(assigns.header, & &1[:class]))
      |> assign(:panel_classes, Enum.map(assigns.panel, & &1[:class]))

    ~H"""
    <div
      id={@id}
      class={Class.merge(["lui-accordion-item", @class])}
      data-scope="accordion"
      data-part="item"
      data-value={@id}
      data-expanded={@expanded}
      {@rest}
    >
      <h3 class="lui-accordion-header">
        <button
          type="button"
          id={"#{@id}-trigger"}
          class={Class.merge(["lui-accordion-trigger", @header_classes])}
          data-scope="accordion"
          data-part="item-trigger"
          aria-expanded={to_string(!!@expanded)}
          aria-controls={"#{@id}-panel"}
        >
          <span class="lui-accordion-title">{render_slot(@header)}</span>
          <span :if={@icon != false} class="lui-accordion-icon" aria-hidden="true"></span>
        </button>
      </h3>
      <div
        id={"#{@id}-panel"}
        class="lui-accordion-panel"
        data-scope="accordion"
        data-part="item-content"
        role="region"
        aria-labelledby={"#{@id}-trigger"}
        hidden={!@expanded}
      >
        <div class={Class.merge(["lui-accordion-body", @panel_classes])}>{render_slot(@panel)}</div>
      </div>
    </div>
    """
  end
end
