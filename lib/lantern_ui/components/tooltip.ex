defmodule LanternUI.Components.Tooltip do
  @moduledoc """
  `tooltip/1` shows a short hint when people hover over a control or move the focus to it.

  On a phone a control shows no hint, so never put something there that people need.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Shared

  @doc """
  Shows a hint beside the control inside it.

      <.tooltip value="Copies the invite link">
        <.button phx-click="copy">Copy link</.button>
      </.tooltip>

  Use the `content` slot for more than text:

      <.tooltip placement="bottom">
        <.button phx-click="search">Search</.button>
        <:content>Search <.kbd keys={[:command, "K"]} size="xs" /></:content>
      </.tooltip>

  The hint is the control's description (`aria-describedby`), not its name. An icon button
  needs a `label`, and that already comes with a tooltip.

  Around text or a disabled control the tooltip itself is the tab stop, so the keyboard
  reaches it too, and a tap shows it.
  """
  attr(:id, :string, default: nil, doc: "DOM id. Generated when left out.")

  attr(:value, :string,
    default: nil,
    doc: "The hint, as plain text. Without one there is no tooltip."
  )

  attr(:placement, :string,
    default: "top",
    values: ~w(top bottom left right),
    doc: "Side of the control. It flips when there is no room."
  )

  attr(:delay, :integer, default: 200, doc: "Milliseconds of hovering before it shows.")
  attr(:class, :any, default: nil, doc: "Extra classes on the element around the control.")
  attr(:rest, :global, doc: "HTML attributes for the element around the control.")
  slot(:inner_block, required: true, doc: "The control.")
  slot(:content, doc: "The hint, when it is more than text. Replaces `value`.")

  def tooltip(assigns) do
    assigns = Shared.put_id(assigns, assigns.id, "tooltip")

    ~H"""
    <span
      id={@id}
      class={Class.merge(["lui-tooltip-wrap", @class])}
      phx-hook="LanternTooltip"
      phx-mounted={Shared.ignore_popup_attrs("tooltip")}
      data-zag
      data-placement={@placement || "top"}
      data-delay={@delay || 200}
      {@rest}
    >
      <span data-scope="tooltip" data-part="trigger" class="lui-tooltip-trigger">
        {render_slot(@inner_block)}
      </span>
      <span data-scope="tooltip" data-part="positioner" popover="manual">
        <span data-scope="tooltip" data-part="content" class="lui-tooltip" role="tooltip" hidden>
          {if @content == [], do: @value, else: render_slot(@content)}
        </span>
      </span>
    </span>
    """
  end
end
