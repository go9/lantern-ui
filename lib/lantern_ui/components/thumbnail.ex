defmodule LanternUI.Components.Thumbnail do
  @moduledoc """
  A small square image for a table row, larger on hover and focus.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Components.Icon
  alias LanternUI.Shared

  @doc """
  An image of one fixed size, so that every row lines up. Without `src`, and when the image does
  not load, there is an icon in its place.

      <.thumbnail id="recipe-1-image" src="/images/soup.jpg" alt="Tomato soup" />
      <.thumbnail id="recipe-2-image" />

  In a table, `lui-thumbnail-cell` puts text next to it, on two lines at most:

      <span class="lui-thumbnail-cell">
        <.thumbnail id="recipe-3-image" src="/images/soup.jpg" alt="Tomato soup" />
        <span class="lui-thumbnail-cell-text">
          <span>Tomato soup</span>
          <span class="lui-thumbnail-cell-sub">Serves four</span>
        </span>
      </span>

  Needs the `LanternThumbnail` hook for the larger image.
  """
  attr(:id, :string, required: true, doc: "Element id.")
  attr(:src, :string, default: nil, doc: "The image. The larger one is the same file.")
  attr(:alt, :string, default: nil, doc: "What the image shows.")
  attr(:size, :string, default: "md", values: ~w(sm md), doc: "Size.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML attributes.")

  def thumbnail(%{src: src} = assigns) when src in [nil, ""] do
    ~H"""
    <span
      id={@id}
      class={Class.merge(["lui-thumbnail", "lui-thumbnail-empty", @class])}
      data-size={@size}
      role="img"
      aria-label={Shared.translate("No image")}
      {@rest}
    >
      <Icon.icon name="photo" />
    </span>
    """
  end

  def thumbnail(assigns) do
    ~H"""
    <button
      type="button"
      id={@id}
      class={Class.merge(["lui-thumbnail", @class])}
      data-size={@size}
      aria-label={@alt || Shared.translate("Image")}
      phx-hook="LanternThumbnail"
      {@rest}
    >
      <img src={@src} alt="" loading="lazy" />
      <Icon.icon name="photo" />
    </button>
    """
  end
end
