defmodule LanternUI.Components.Loading do
  @moduledoc """
  `loading/1` shows that something is happening: a ring or three dots. CSS only.
  """
  use Phoenix.Component

  alias LanternUI.Class

  @doc """
  A spinner the color of the text around it.

      <.loading />
      <.loading variant="dots" size="sm" label="Saving" />

  A screen reader hears the `label` when the spinner appears. A button that is waiting has its
  own `loading` attribute; use that there.
  """
  attr(:variant, :string, default: "ring", values: ~w(ring dots), doc: "A ring, or three dots.")

  attr(:size, :string,
    default: "md",
    values: ~w(xs sm md lg xl),
    doc: "12, 16, 20, 24 or 32px."
  )

  attr(:label, :string, default: "Loading", doc: "What is loading. Heard, not seen.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")

  def loading(assigns) do
    # Anything but the ring is dots, so the three former `dots-*` values still draw.
    assigns = assign(assigns, :ring?, assigns.variant in ["ring", nil])

    ~H"""
    <span
      class={Class.merge(["lui-loading", @class])}
      data-variant={@variant}
      data-size={@size}
      role="status"
      {@rest}
    >
      <span class="lui-sr-only">{@label || "Loading"}</span>
      <span :if={@ring?} class="lui-loading-ring" aria-hidden="true"></span>
      <span :if={!@ring?} class="lui-loading-dots" aria-hidden="true">
        <span class="lui-loading-dot"></span>
        <span class="lui-loading-dot"></span>
        <span class="lui-loading-dot"></span>
      </span>
    </span>
    """
  end
end
