defmodule LanternUI.Components.Tilt do
  @moduledoc """
  `tilt/1` makes a card lean toward the pointer, with a light that follows it along the edge.

  For a few cards that show something off: projects, people. Not for a long list, and not around
  a form. On a touch screen, and with less motion, the card stands still.
  """
  use Phoenix.Component

  alias LanternUI.{Class, Shared}

  @doc """
      <.tilt>
        <.media_tile image_src="/images/harbor.png" image_alt="Harbor" navigate="/projects/harbor">
          <:caption>Harbor</:caption>
        </.media_tile>
      </.tilt>
  """
  attr(:id, :string, default: nil, doc: "DOM id. Generated when left out.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")
  slot(:inner_block, required: true, doc: "One card.")

  def tilt(assigns) do
    assigns = Shared.put_id(assigns, assigns.id, "tilt")

    ~H"""
    <div id={@id} class={Class.merge(["lui-tilt", @class])} phx-hook="LanternTilt" {@rest}>
      {render_slot(@inner_block)}
    </div>
    """
  end
end
