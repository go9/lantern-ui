defmodule LanternUI.Components.MediaTile do
  @moduledoc """
  A picture with a caption under it, for a gallery, a catalog or a shop.
  `media_tile_grid/1` lays the tiles out.
  """
  use Phoenix.Component

  alias LanternUI.{Class, Shared}
  alias LanternUI.Components.Icon
  alias Phoenix.LiveView.JS

  @doc """
  One picture, with what belongs to it.

      <.media_tile
        image_src="/images/mug.jpg"
        image_alt="Blue mug"
        aspect_ratio="1/1"
        navigate="/products/1"
      >
        <:overlay><.badge size="sm">New</.badge></:overlay>
        <:caption>
          <strong>Blue mug</strong>
          <span>$18</span>
        </:caption>
        <:footer>12 in stock</:footer>
      </.media_tile>

  With `navigate`, `patch` or `href` the whole tile is a link, named by `image_alt`. Buttons in
  the slots still work.

  With `selectable` the tile is a checkbox, also named by `image_alt`. The server owns `selected`:

      <.media_tile
        id="photo-1"
        image_src="/images/mug.jpg"
        image_alt="Blue mug"
        selectable
        selected={"photo-1" in @selected}
        on_select="toggle"
      />

  The event has the new state:

      def handle_event("toggle", %{"id" => id, "selected" => selected?}, socket)

  A link tile that is `selectable` too has the checkbox in its corner.
  """
  attr(:id, :string, default: nil, doc: "Element id. `on_select` sends it.")
  attr(:image_src, :string, default: nil, doc: "Address of the picture.")

  attr(:image_alt, :string,
    default: "",
    doc: "What the picture shows. It is the name of the link and of the checkbox too."
  )

  attr(:image_fit, :string,
    default: "cover",
    values: ~w(cover contain fill none),
    doc: "How the picture fills its box, as in CSS `object-fit`."
  )

  attr(:aspect_ratio, :string, default: "5/7", doc: "Width by height of the picture's box.")
  attr(:navigate, :string, default: nil, doc: "Go to another LiveView.")
  attr(:patch, :string, default: nil, doc: "Patch the current LiveView.")
  attr(:href, :string, default: nil, doc: "Load a page.")
  attr(:selectable, :boolean, default: false, doc: "Makes the tile a checkbox.")
  attr(:selected, :boolean, default: false, doc: "Marks the tile, and checks the checkbox.")

  attr(:on_select, :string,
    default: nil,
    doc: "Event sent with `%{\"id\" => id, \"selected\" => selected?}`, the new state."
  )

  attr(:empty_text, :any,
    default: nil,
    doc: "Text of a tile without a picture. Without it: `No image`. `false`: no picture area."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")

  slot(:inner_block, doc: "Your own `<img>`, video or drawing, instead of `image_src`.")
  slot(:banner, doc: "A strip over the top of the picture.")
  slot(:overlay, doc: "Badges and buttons over the picture.")
  slot(:caption, doc: "Text under the picture.")
  slot(:footer, doc: "A quiet strip under the caption.")

  def media_tile(assigns) do
    assigns = Shared.legacy_href(assigns, "media_tile")
    link? = assigns.navigate || assigns.patch || assigns.href
    assigns = assign(assigns, :link?, link?)

    ~H"""
    <article
      id={@id}
      class={Class.merge(["lui-media-tile", @link? && "lui-media-tile-linked", @class])}
      data-selected={@selected && "true"}
      {@rest}
    >
      <.link
        :if={@link?}
        navigate={@navigate}
        patch={@patch}
        href={@href}
        class="lui-media-tile-link"
        aria-label={@image_alt}
      ></.link>
      <button
        :if={@selectable}
        type="button"
        role="checkbox"
        class="lui-media-tile-select"
        aria-checked={to_string(@selected)}
        aria-label={@image_alt}
        phx-click={@on_select && JS.push(@on_select, value: %{id: @id, selected: !@selected})}
      >
        <span class="lui-media-tile-checkbox"><Icon.icon :if={@selected} name="check" /></span>
      </button>

      <div
        :if={@image_src || @inner_block != [] || @empty_text != false}
        class="lui-media-tile-well"
        style={"--lui-media-tile-aspect: #{@aspect_ratio}"}
      >
        <%= if @image_src do %>
          <img
            src={@image_src}
            alt={if @link? || @selectable, do: "", else: @image_alt}
            class="lui-media-tile-image"
            data-fit={@image_fit}
            loading="lazy"
          />
        <% else %>
          {render_slot(@inner_block)}
          <%!-- With any other slot the inner block is not [], so the CSS hides this after a picture. --%>
          <div class="lui-media-tile-empty">
            <Icon.icon name="photo" />
            {@empty_text || Shared.translate("No image")}
          </div>
        <% end %>
        <div :if={@banner != []} class="lui-media-tile-banner">{render_slot(@banner)}</div>
        <div :if={@overlay != []} class="lui-media-tile-overlay">{render_slot(@overlay)}</div>
      </div>

      <div :if={@caption != []} class="lui-media-tile-caption">{render_slot(@caption)}</div>
      <div :if={@footer != []} class="lui-media-tile-footer">{render_slot(@footer)}</div>
    </article>
    """
  end

  @doc """
  Tiles in rows, as many in a row as fit.

      <.media_tile_grid min="12rem">
        <.media_tile :for={photo <- @photos} image_src={photo.url} image_alt={photo.title} />
      </.media_tile_grid>
  """
  attr(:min, :string, default: "160px", doc: "Smallest width of a tile, as a CSS length.")
  attr(:columns, :integer, default: nil, doc: "A fixed number of columns, also on a phone.")
  attr(:gap, :string, default: nil, doc: "Space between the tiles, as a CSS length.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")
  slot(:inner_block, required: true, doc: "The `media_tile/1`s.")

  def media_tile_grid(assigns) do
    # With a fixed number of columns, a smallest width would push them off a narrow screen.
    columns = if assigns.columns, do: ["--lui-media-tile-columns: #{assigns.columns}"], else: []
    min = "--lui-media-tile-min: #{if assigns.columns, do: 0, else: assigns.min}"
    gap = if assigns.gap, do: ["--lui-media-tile-gap: #{assigns.gap}"], else: []
    assigns = assign(assigns, :style, Enum.join(columns ++ [min | gap], "; "))

    ~H"""
    <div
      class={Class.merge(["lui-media-tile-grid", @class])}
      style={@style}
      {@rest}
    >
      {render_slot(@inner_block)}
    </div>
    """
  end
end
