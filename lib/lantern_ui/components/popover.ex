defmodule LanternUI.Components.Popover do
  @moduledoc """
  `popover/1` shows a panel beside the button that opens it.

  The panel can hold anything and stays open while people work in it. For a list of actions
  use `dropdown`, for a hint use `tooltip`, and for a task that needs all attention use `modal`.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Deprecated
  alias LanternUI.Shared

  @doc """
  Opens a panel beside a button.

      <.popover>
        <.button>Filters</.button>
        <:content>
          <form phx-change="filter" style="padding: 1rem">
            <.checkbox name="open" label="Only open" checked />
          </form>
        </:content>
      </.popover>

  It closes with Escape, a click outside or the button, and the focus goes back to the button.
  `LanternUI.close_dialog/1` closes it from inside, and `close_dialog/2` from the server:

      <.popover id="invite">
        <.button>Invite</.button>
        <:content>
          <.button phx-click={LanternUI.close_dialog("invite")}>Done</.button>
        </:content>
      </.popover>

  The server can also own the state. Then `on_close` tells it that people closed the panel:

      <.popover id="tour" open={@tour?} on_close={JS.push("end-tour")}>
        <.button>Filters</.button>
        <:content>New: filter by customer.</:content>
      </.popover>
  """
  attr(:id, :string, default: nil, doc: "DOM id. Generated when left out.")

  attr(:placement, :string,
    default: "bottom-start",
    values: ~w(bottom-start bottom-end top-start top-end),
    doc: "Side of the button, and the edge they share. It flips when there is no room."
  )

  attr(:open, :boolean,
    default: false,
    doc: "Whether it is open. A change on the server opens or closes it."
  )

  attr(:on_close, Phoenix.LiveView.JS,
    default: nil,
    doc: "Runs when it closes, unless the server closed it with `open`."
  )

  attr(:modal, :boolean, default: false, doc: "Keep the focus inside while it is open.")

  attr(:class, :any, default: nil, doc: "Extra classes on the panel. It is at most 24rem wide.")

  attr(:container_class, :any,
    default: nil,
    doc: "Extra classes on the element around the button."
  )

  attr(:controlled, :boolean, default: false, doc: "Deprecated. `open` alone does it.")
  attr(:on_change, :string, default: nil, doc: "Deprecated. Use `on_close`.")

  attr(:rest, :global,
    doc:
      "HTML attributes for the element around the button. `phx-target` is where `on_change` goes."
  )

  slot(:inner_block, required: true, doc: "The button.")
  slot(:content, required: true, doc: "The panel. It has no padding of its own.")

  def popover(assigns) do
    Deprecated.warn_attrs(:popover, assigns, controlled: "open alone", on_change: "on_close")
    assigns = Shared.put_id(assigns, assigns.id, "popover")

    ~H"""
    <div
      id={@id}
      class={Class.merge(["lui-popover", @container_class])}
      phx-hook="LanternOverlay"
      phx-mounted={Shared.ignore_popup_attrs("popover")}
      data-zag
      data-placement={@placement || "bottom-start"}
      data-modal={@modal}
      data-open={@open}
      data-on-close={@on_close}
      data-on-change={@on_change}
      {@rest}
    >
      <div id={"popover:#{@id}:trigger"} data-scope="popover" data-part="trigger">
        {render_slot(@inner_block)}
      </div>

      <div data-scope="popover" data-part="positioner" popover="manual">
        <div
          data-scope="popover"
          data-part="content"
          hidden
          role="dialog"
          aria-labelledby={"popover:#{@id}:trigger"}
          class={Class.merge(["lui-popover-panel", @class])}
        >
          {render_slot(@content)}
        </div>
      </div>
    </div>
    """
  end
end
