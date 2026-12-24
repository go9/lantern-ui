defmodule LanternUI.Components.Gallery do
  @moduledoc """
  `gallery/1` shows screenshots or photos one at a time, with the next ones standing behind, and
  opens each one large.

  It is a row that scrolls, so a swipe, a trackpad and the arrow keys work. Pictures keep their own
  shape: a phone beside a wide window is fine. Nothing moves by itself.

  For cards that link to other pages use `carousel/1`; for a page of pictures to pick from,
  `media_tile_grid/1`.
  """
  use Phoenix.Component

  alias LanternUI.{Class, Shared}
  alias LanternUI.Components.{Button, Icon}

  @doc """
      <.gallery label="Screenshots">
        <:image src="/images/inbox.png" alt="The inbox with three open requests">The inbox</:image>
        <:image src="/images/reply.png" alt="A reply being written" />
      </.gallery>

  What is inside an `:image` is its caption. Press the picture in front, or Enter, to see it large.
  Without a script each picture is a link to its file.

  Large files make a page slow. Give each picture a version about 800 pixels wide too, for phones
  and for the row of small pictures:

      <.gallery label="Screenshots">
        <:image src="/images/inbox.png" thumb_src="/images/inbox-800.webp" alt="The inbox" />
      </.gallery>

  With `width` and `height`, both in pixels, the page does not move while pictures load. And when
  the first of three or more is taller than wide, as on a phone, the row opens at the second: narrow
  pictures leave room on both sides.
  """
  attr(:label, :string, required: true, doc: "What the pictures are, for a screen reader.")
  attr(:id, :string, default: nil, doc: "DOM id. Generated when left out.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")

  slot :image, doc: "A picture; its content is the caption. Without any there is no gallery." do
    attr(:src, :string, required: true, doc: "Address of the picture.")
    attr(:thumb_src, :string, doc: "Address of a small version of the same picture.")
    attr(:alt, :string, doc: "What the picture shows.")
    attr(:width, :integer, doc: "Width of the file in pixels. Together with `height`.")
    attr(:height, :integer, doc: "Height of the file in pixels.")
  end

  def gallery(assigns) do
    assigns = Shared.put_id(assigns, assigns.id, "gallery")

    ~H"""
    <section
      :if={@image != []}
      id={@id}
      class={Class.merge(["lui-gallery", @class])}
      aria-label={@label}
      phx-hook="LanternGallery"
      data-start={between?(@image) && 1}
      {@rest}
    >
      <ul class="lui-gallery-row" role="list">
        <li :for={{image, n} <- Enum.with_index(@image)} data-tall={tall?(image)}>
          <figure>
            <a href={Shared.safe_href(image.src)}><picture>
              <source :if={image[:thumb_src]} media="(max-width: 40rem)" srcset={image.thumb_src} />
              <img src={image.src} alt={alt(image)} loading={n > 0 && "lazy"} {size(image)} />
            </picture></a>
            <figcaption :if={image.inner_block}>{render_slot(image)}</figcaption>
          </figure>
        </li>
      </ul>
      <div :if={length(@image) > 1} class="lui-gallery-strip">
        <.step dir="prev" />
        <div>
          <button
            :for={{image, n} <- Enum.with_index(@image, 1)}
            type="button"
            data-to
            aria-label={"#{Shared.translate("Image")} #{n}"}
          >
            <img src={image[:thumb_src] || image.src} alt="" loading="lazy" />
          </button>
        </div>
        <.step dir="next" />
      </div>
      <%!-- The hook copies the row into it when it opens. --%>
      <dialog id={"#{@id}-large"} class="lui-gallery-large" aria-label={@label} phx-update="ignore">
        <Button.button
          size="icon"
          type="button"
          aria-label={Shared.translate("Close")}
          data-close
        >
          <Icon.icon name="x-mark" />
        </Button.button>
        <.step dir="prev" /><.step dir="next" />
      </dialog>
    </section>
    """
  end

  attr(:dir, :string, required: true)

  defp step(assigns) do
    ~H"""
    <Button.button
      size="icon"
      type="button"
      aria-label={if @dir == "prev", do: Shared.translate("Previous"), else: Shared.translate("Next")}
      data-dir={@dir}
    >
      <Icon.icon name={if @dir == "prev", do: "chevron-left", else: "chevron-right"} />
    </Button.button>
    """
  end

  defp size(%{width: w, height: h}) when is_integer(w) and is_integer(h) and w > 0 and h > 0,
    do: [width: w, height: h, style: "--lui-gallery-px: #{w}; --lui-gallery-py: #{h}"]

  defp size(_unknown), do: []

  defp tall?(%{width: w, height: h}) when is_integer(w) and is_integer(h), do: h > w
  defp tall?(_unknown), do: false

  defp between?([first, _, _ | _]), do: tall?(first)
  defp between?(_images), do: false

  defp alt(image), do: image[:alt] || Shared.translate("Image")
end
