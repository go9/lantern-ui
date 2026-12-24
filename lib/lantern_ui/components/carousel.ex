defmodule LanternUI.Components.Carousel do
  @moduledoc """
  `carousel/1` puts a few cards in one row that people scroll sideways: showcased projects, related
  products, customer stories.

  It is a plain list that scrolls, so touch, trackpad and keyboard work without a script. With one,
  it has buttons that go a page back and on, and a mouse can drag it. It moves by itself only with
  `autoplay`.

  Use it for things people may skip. What everyone has to see belongs in the page, in a
  `media_tile_grid/1` or a list.
  """
  use Phoenix.Component

  alias LanternUI.{Class, Shared}
  alias LanternUI.Components.{Button, Icon}
  alias Phoenix.LiveView.JS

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

  For a few large items at the opening of a page, `autoplay` goes on by itself after that many
  seconds. It waits while people point at it, touch it or have the focus in it, stands still with
  less motion, and has a button that stops it and a mark for each item to go to.

      <.carousel label="Projects" min="60rem" autoplay={7}>
        <:item :for={project <- @projects}><.card>{project.name}</.card></:item>
      </.carousel>
  """
  attr(:label, :string, required: true, doc: "What is in the row, for a screen reader.")

  attr(:min, :string,
    default: "16rem",
    doc:
      "Smallest width of an item, as a CSS length. On a phone an item leaves room for a look at the next one."
  )

  attr(:autoplay, :integer,
    default: nil,
    doc: "Seconds each item stands before the next one comes. Without it nothing moves by itself."
  )

  attr(:id, :string, default: nil, doc: "DOM id. Generated when left out.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")

  slot(:heading, doc: "A title above the row, on one line with the buttons.")
  slot(:item, doc: "A card. Without any, there is no carousel.")

  def carousel(assigns) do
    play? = (assigns.autoplay || 0) > 0 and length(assigns.item) > 1
    clock = if play?, do: "; --lui-carousel-every: #{assigns.autoplay}s"

    assigns =
      assigns
      |> Shared.put_id(assigns.id, "carousel")
      |> assign(
        style: "--lui-carousel-min: #{length_or(assigns.min || "", "16rem")}#{clock}",
        play?: play?
      )

    ~H"""
    <section
      :if={@item != []}
      id={@id}
      class={Class.merge(["lui-carousel", @class])}
      style={@style}
      aria-label={@label}
      phx-hook="LanternCarousel"
      {@rest}
    >
      <div class="lui-carousel-head">
        {render_slot(@heading)}
        <%!-- The hook shows them when the row scrolls. --%>
        <div class="lui-carousel-nav" hidden phx-mounted={JS.ignore_attributes("hidden")}>
          <Button.button
            size="icon"
            type="button"
            aria-label={Shared.translate("Previous")}
            data-dir="prev"
          >
            <Icon.icon name="chevron-left" />
          </Button.button>
          <.pause :if={@play?} />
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
      <%!-- The mark that fills up is the clock: when it is full, the next item comes. A patch that took
      away what the hook wrote, even for a moment, would start it again. --%>
      <div
        :if={@play?}
        class="lui-carousel-marks"
        phx-mounted={JS.ignore_attributes(["data-held", "data-away"])}
      >
        <button
          :for={{_, n} <- Enum.with_index(@item, 1)}
          type="button"
          data-to
          phx-mounted={JS.ignore_attributes("aria-current")}
          aria-label={Shared.translate("%{at} of %{count}", at: n, count: length(@item))}
        ><i></i></button>
      </div>
    </section>
    """
  end

  @doc false
  # Also for picture_wall/1. What it stops is CSS, which sees that it is pressed.
  def pause(assigns) do
    ~H"""
    <Button.button
      size="icon"
      type="button"
      class="lui-pause"
      aria-label={Shared.translate("Pause")}
      aria-pressed="false"
      phx-click={JS.toggle_attribute({"aria-pressed", "true", "false"})}
    >
      <Icon.icon name="pause" /><Icon.icon name="play" />
    </Button.button>
    """
  end

  # What could end the declaration is not a length.
  defp length_or(length, default),
    do: if(length =~ ~r/\A[\w\s.,%()+*\/-]+\z/, do: length, else: default)
end
