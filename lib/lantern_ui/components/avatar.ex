defmodule LanternUI.Components.Avatar do
  @moduledoc """
  `avatar/1` stands for a person or a thing: a photo, or its initials.
  """

  use Phoenix.Component
  alias LanternUI.Class

  @doc """
  Initials, or a photo that fills the shape.

      <.avatar initials="AL" />

      <.avatar size="lg">
        <img src={@user.photo_url} alt={@user.name} />
      </.avatar>

  When the name is not written beside it, say who it is: `alt` on the photo, or
  `role="img"` and `aria-label` on initials.

      <.avatar initials="AL" role="img" aria-label="Ada Lovelace" />
  """
  attr(:size, :string,
    default: "md",
    values: ~w(xs sm md lg),
    doc: "`sm` 32px, `md` 40px, `lg` 48px. `xs` is the chat avatar size."
  )

  attr(:shape, :string, default: "circle", values: ~w(circle square), doc: "Outline.")
  attr(:initials, :string, default: nil, doc: "Letters shown when there is no content.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")
  slot(:inner_block, doc: "A photo or an icon, instead of the initials.")

  def avatar(assigns) do
    ~H"""
    <span
      class={Class.merge(["lui-avatar", @class])}
      data-part="avatar"
      data-size={@size || "md"}
      data-shape={@shape || "circle"}
      {@rest}
    >
      {if @inner_block != [], do: render_slot(@inner_block), else: @initials}
    </span>
    """
  end
end
