defmodule LanternUI.Components.Popover do
  @moduledoc """
  `popover/1` shows a panel beside the button that opens it.

  The panel can hold anything and stays open while people work in it. For a list of actions
  use `dropdown`, for a hint use `tooltip`, and for a task that needs all attention use `modal`.
  """
  use Phoenix.Component

  alias LanternUI.Class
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
  To close it from inside, or from the server, send its event:

      <.popover id="invite">
        <.button>Invite</.button>
        <:content>
          <.button phx-click={
            JS.dispatch("lantern:popover:set-open", to: "#invite", detail: %{open: false})
          }>
            Done
          </.button>
        </:content>
      </.popover>

  On the server that is
  `push_event(socket, "lantern:popover:set-open", %{id: "invite", open: false})`.

  With `controlled` the server decides. It gets `%{"id" => id, "open" => open}` when people
  open or close the panel, and changes `open`:

      <.popover id="filters" controlled open={@filters_open} on_change="toggle-filters">
        <.button>Filters</.button>
        <:content>Loaded when it opens</:content>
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
    doc: "Start open. With `controlled`, whether it is open."
  )

  attr(:modal, :boolean, default: false, doc: "Keep the focus inside while it is open.")

  attr(:controlled, :boolean,
    default: false,
    doc: "The server decides: the panel follows `open`."
  )

  attr(:on_change, :string, default: nil, doc: "Event for the server when it opens or closes.")
  attr(:class, :any, default: nil, doc: "Extra classes on the panel.")

  attr(:container_class, :any,
    default: nil,
    doc: "Extra classes on the element around the button."
  )

  attr(:rest, :global, doc: "HTML attributes for the element around the button.")

  slot(:inner_block, required: true, doc: "The button.")
  slot(:content, required: true, doc: "The panel. It has no padding of its own.")

  def popover(assigns) do
    assigns = Shared.put_id(assigns, assigns.id, "popover")

    ~H"""
    <div
      id={@id}
      class={Class.merge(["lui-popover", @container_class])}
      phx-hook="LanternOverlay"
      phx-mounted={Shared.ignore_popup_attrs("popover")}
      data-zag
      data-placement={@placement}
      data-modal={@modal}
      data-controlled={@controlled}
      data-value={@controlled && to_string(@open || false)}
      data-default-value={!@controlled && @open && "true"}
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
