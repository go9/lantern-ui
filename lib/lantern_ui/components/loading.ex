defmodule LanternUI.Components.Loading do
  @moduledoc """
  `loading/1` shows that something is happening: a ring or three dots. CSS only.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Shared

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

  attr(:label, :string,
    default: nil,
    doc: "What is loading. Heard, not seen. Without it: `Loading`."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")

  def loading(assigns) do
    assigns = assign(assigns, :variant, assigns.variant || "ring")

    ~H"""
    <span
      class={Class.merge(["lui-loading", @class])}
      data-variant={@variant}
      data-size={@size || "md"}
      role="status"
      {@rest}
    >
      <span class="lui-sr-only">{@label || Shared.translate("Loading")}</span>
      <span :if={@variant == "ring"} class="lui-loading-ring" aria-hidden="true"></span>
      <span :if={@variant != "ring"} class="lui-loading-dots" aria-hidden="true">
        <span class="lui-loading-dot"></span>
        <span class="lui-loading-dot"></span>
        <span class="lui-loading-dot"></span>
      </span>
    </span>
    """
  end
end
