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

  A logo has a shape of its own. `flush` shows it alone, as large as the avatar. An icon or a
  letter grows with it:

      <.avatar flush size="sm"><img src={@app.logo_url} alt={@app.name} /></.avatar>
  """
  attr(:size, :string,
    default: "md",
    values: ~w(xs sm md lg),
    doc: "`sm` 32px, `md` 40px, `lg` 48px. `xs` is the chat avatar size."
  )

  attr(:shape, :string, default: "circle", values: ~w(circle square), doc: "Outline.")

  attr(:flush, :boolean,
    default: false,
    doc: "No border, no fill and no `shape`: nothing is cut off."
  )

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
      data-flush={@flush}
      {@rest}
    >
      {if @inner_block != [], do: render_slot(@inner_block), else: @initials}
    </span>
    """
  end

  @doc """
  Several people in a small place: their avatars overlap, and a number stands for the rest.

      <.avatar_group label="Ada, Tom and 3 more" more={3}>
        <.avatar size="sm" initials="AL" />
        <.avatar size="sm" initials="TB" />
      </.avatar_group>
  """
  attr(:label, :string, required: true, doc: "Who they are, for screen readers.")
  attr(:more, :integer, default: 0, doc: "How many there are besides the ones you show.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")
  slot(:inner_block, required: true, doc: "The avatars.")

  def avatar_group(assigns) do
    ~H"""
    <span
      class={Class.merge(["lui-avatar-group", @class])}
      role="img"
      aria-label={@label}
      title={@label}
      {@rest}
    >
      {render_slot(@inner_block)}
      <span :if={(@more || 0) > 0} class="lui-avatar-more">+{@more}</span>
    </span>
    """
  end
end
