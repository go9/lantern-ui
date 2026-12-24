defmodule LanternUI.Components.PictureWall do
  @moduledoc """
  `picture_wall/1` fills a place with rows of pictures that drift past each other: the opening of
  a showcase, a gallery or a shop.

  It is decoration, and a screen reader skips it. What people have to see or press goes below it,
  in a `media_tile_grid/1`. One on a page is enough.
  """
  use Phoenix.Component

  alias LanternUI.{Class, Shared}
  alias LanternUI.Components.{Button, Icon}
  alias Phoenix.LiveView.JS

  @per_row 6

  @doc """
      <.picture_wall images={Enum.map(@projects, & &1.image_url)} class="h-80" />

  Give it a height. The pictures repeat when there are few. People can stop it with its button, and
  with less motion it stands still.
  """
  attr(:images, :list,
    required: true,
    doc: "Addresses of the pictures. Without any there is no wall."
  )

  attr(:rows, :integer, default: 3, doc: "How many rows there are.")
  attr(:id, :string, default: nil, doc: "DOM id. Generated when left out.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")

  def picture_wall(assigns) do
    images = Enum.reject(assigns.images || [], &(&1 in [nil, ""]))

    assigns =
      assigns
      |> Shared.put_id(assigns.id, "picture-wall")
      |> assign(:rows, if(images == [], do: [], else: rows(images, assigns.rows || 3)))

    ~H"""
    <div :if={@rows != []} id={@id} class={Class.merge(["lui-picture-wall", @class])} {@rest}>
      <div class="lui-picture-wall-plane" aria-hidden="true">
        <%!-- Twice the same pictures: when the first half is gone, the row starts over unseen. --%>
        <div :for={row <- @rows}>
          <img :for={src <- row ++ row} src={src} alt="" />
        </div>
      </div>
      <Button.button
        size="icon-sm"
        type="button"
        aria-label={Shared.translate("Pause")}
        aria-pressed="false"
        phx-click={JS.toggle_attribute({"aria-pressed", "true", "false"})}
      >
        <Icon.icon name="pause" />
      </Button.button>
    </div>
    """
  end

  # Each row starts with another picture.
  defp rows(images, count) do
    for n <- 0..(max(count, 1) - 1) do
      images |> Stream.cycle() |> Stream.drop(n * 2) |> Enum.take(@per_row)
    end
  end
end
