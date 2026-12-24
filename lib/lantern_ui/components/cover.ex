defmodule LanternUI.Components.Cover do
  @moduledoc """
  `cover/1` is the wide strip at the top of a profile, a project or a team page.

  With a picture it shows the picture. Without one it draws colors that drift slowly, made from the
  name, so every page has its own and none looks unfinished.
  """
  use Phoenix.Component

  alias LanternUI.{Class, Shared}

  @doc """
      <.cover name={@project.name} image_src={@project.cover_url} />

  The same name always has the same colors. It is decoration: a screen reader skips it, and the
  name of the page belongs in a heading under it.

      <.cover name="Harbor" aspect_ratio="3/1" />
  """
  attr(:name, :string, required: true, doc: "What the page is about. Its colors come from it.")
  attr(:image_src, :string, default: nil, doc: "Address of the picture.")
  attr(:aspect_ratio, :string, default: "4/1", doc: "Width by height. On a phone it is higher.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")

  def cover(assigns) do
    assigns =
      assign(assigns,
        hue: :erlang.phash2(assigns.name || "", 360),
        aspect_ratio: Shared.aspect_ratio(assigns.aspect_ratio, "4/1"),
        image?: assigns.image_src not in [nil, ""]
      )

    ~H"""
    <div
      class={Class.merge(["lui-cover", @class])}
      style={"--lui-cover-hue: #{@hue}; --lui-cover-ratio: #{@aspect_ratio}"}
      aria-hidden="true"
      {@rest}
    >
      <i :for={_ <- 1..3} :if={!@image?}></i>
      <img :if={@image?} src={@image_src} alt="" />
    </div>
    """
  end
end
