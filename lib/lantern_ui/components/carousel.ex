defmodule LanternUI.Components.Carousel do
  @moduledoc """
  `carousel/1` puts a few cards in one row that people scroll sideways: showcased projects, related
  products, customer stories.

  It is a plain list that scrolls, so touch, trackpad and keyboard work without a script. With one,
  it has buttons that go a page back and on. Nothing moves by itself.

  Use it for things people may skip. What everyone has to see belongs in the page, in a
  `media_tile_grid/1` or a list.
  """
  use Phoenix.Component

  alias LanternUI.{Class, Shared}
  alias LanternUI.Components.{Button, Icon}

  @doc """
      <.carousel label="Projects">
        <:heading><h2>Made with Acme</h2></:heading>
        <:item :for={project <- @projects}>
          <.media_tile image_src={project.image} image_alt={project.name} navigate={project.path}>
            <:caption>{project.name}</:caption>
          </.media_tile>
        </:item>
      </.carousel>

  The items share the row. When they no longer fit at `min` width, the row scrolls, and the
  buttons appear beside the heading.
  """
  attr(:label, :string, required: true, doc: "What is in the row, for a screen reader.")

  attr(:min, :string,
    default: "16rem",
    doc:
      "Smallest width of an item, as a CSS length. On a phone an item leaves room for a look at the next one."
  )

  attr(:id, :string, default: nil, doc: "DOM id. Generated when left out.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")

  slot(:heading, doc: "A title above the row, on one line with the buttons.")
  slot(:item, doc: "A card. Without any, there is no carousel.")

  def carousel(assigns) do
    assigns = Shared.put_id(assigns, assigns.id, "carousel")

    ~H"""
    <section
      :if={@item != []}
      id={@id}
      class={Class.merge(["lui-carousel", @class])}
      style={"--lui-carousel-min: #{@min || "16rem"}"}
      aria-label={@label}
      phx-hook="LanternCarousel"
      {@rest}
    >
      <div class="lui-carousel-head">
        {render_slot(@heading)}
        <%!-- The hook shows them when the row scrolls. --%>
        <div class="lui-carousel-nav" hidden>
          <Button.button
            size="icon"
            type="button"
            aria-label={Shared.translate("Previous")}
            data-dir="prev"
          >
            <Icon.icon name="chevron-left" />
          </Button.button>
          <Button.button
            size="icon"
            type="button"
            aria-label={Shared.translate("Next")}
            data-dir="next"
          >
            <Icon.icon name="chevron-right" />
          </Button.button>
        </div>
      </div>
      <ul class="lui-carousel-row" role="list">
        <li :for={item <- @item}>{render_slot(item)}</li>
      </ul>
    </section>
    """
  end
end
