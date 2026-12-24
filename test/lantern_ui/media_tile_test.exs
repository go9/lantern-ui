defmodule LanternUI.MediaTileTest do
  use ExUnit.Case, async: true

  import ExUnit.CaptureLog
  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [render_component: 2, rendered_to_string: 1]

  use LanternUI, only: [:media_tile]

  defp tile(assigns), do: (&media_tile/1) |> render_component(assigns) |> Floki.parse_fragment!()
  defp attribute(doc, selector, name), do: doc |> Floki.attribute(selector, name) |> List.first()

  test "a picture has its text, its fit and its ratio" do
    doc =
      tile(
        image_src: "/mug.jpg",
        image_alt: "Blue mug",
        image_fit: "contain",
        aspect_ratio: "1/1"
      )

    assert attribute(doc, "img", "alt") == "Blue mug"
    assert attribute(doc, "img", "data-fit") == "contain"
    assert attribute(doc, ".lui-media-tile-well", "style") == "--lui-media-tile-aspect: 1/1"
    assert Floki.find(doc, "a, button") == []
  end

  test "without a picture it says so" do
    assert Floki.text(tile([])) =~ "No image"
    assert Floki.text(tile(empty_text: "No photo yet")) =~ "No photo yet"
  end

  test "empty_text false leaves the picture area out, a picture still shows" do
    assigns = %{}
    assert Floki.find(tile(empty_text: false), ".lui-media-tile-well") == []
    assert [_] = Floki.find(tile(empty_text: false, image_src: "/a.jpg"), ".lui-media-tile-image")

    # A caption makes the inner block non-empty, so it must not bring the area back.
    doc =
      rendered_to_string(~H"""
      <.media_tile empty_text={false}>
        <:caption>Beacon</:caption>
      </.media_tile>
      """)
      |> Floki.parse_fragment!()

    assert Floki.find(doc, ".lui-media-tile-well") == []
    assert Floki.text(doc) =~ "Beacon"
  end

  test "slots go in their places, and your own picture goes in the well" do
    assigns = %{__changed__: nil}

    doc =
      ~H"""
      <.media_tile>
        <video src="/clip.mp4"></video>
        <:banner>Sale</:banner>
        <:overlay>New</:overlay>
        <:caption>Mug</:caption>
        <:footer>In stock</:footer>
      </.media_tile>
      """
      |> rendered_to_string()
      |> Floki.parse_fragment!()

    assert [_] = Floki.find(doc, ".lui-media-tile-well > video")

    for {part, text} <- [banner: "Sale", overlay: "New", caption: "Mug", footer: "In stock"] do
      assert doc |> Floki.find(".lui-media-tile-#{part}") |> Floki.text() =~ text
    end
  end

  test "the image stays when the tile has several slots" do
    assigns = %{__changed__: nil}

    html =
      rendered_to_string(~H"""
      <.media_tile image_src="/mug.jpg" image_alt="Blue mug">
        <:overlay>New</:overlay>
        <:caption>Mug</:caption>
      </.media_tile>
      """)

    assert html =~ ~s(<img src="/mug.jpg")
    refute html =~ "No image"
  end

  test "navigate, patch and href make one link with the name of the picture" do
    for {attr, kind} <- [navigate: "redirect", patch: "patch", href: nil] do
      doc = tile([{attr, "https://example.com/1"}, image_src: "/mug.jpg", image_alt: "Blue mug"])
      assert attribute(doc, "a", "aria-label") == "Blue mug"
      assert attribute(doc, "a", "data-phx-link") == kind
      # The link says it, so the picture does not say it again.
      assert attribute(doc, "img", "alt") == ""
    end
  end

  test "an href with an app path still navigates, with a warning" do
    :persistent_term.erase({LanternUI.Deprecated, {:href, "media_tile"}})
    log = capture_log(fn -> assert attribute(tile(href: "/1"), "a", "data-phx-link") end)
    assert log =~ "media_tile/1: href=\"/1\" navigates inside the LiveView only until 1.0"
  end

  test "a selectable tile is a checkbox that sends the new state" do
    for selected? <- [true, false] do
      doc =
        tile(id: "t1", image_alt: "Mug", selectable: true, selected: selected?, on_select: "pick")

      assert attribute(doc, "button", "role") == "checkbox"
      assert attribute(doc, "button", "aria-label") == "Mug"
      assert attribute(doc, "button", "aria-checked") == to_string(selected?)
      assert attribute(doc, "article", "data-selected") == if(selected?, do: "true")
      assert length(Floki.find(doc, "button svg")) == if(selected?, do: 1, else: 0)

      assert [["push", %{"event" => "pick", "value" => value}]] =
               doc |> attribute("button", "phx-click") |> Jason.decode!()

      assert value == %{"id" => "t1", "selected" => !selected?}
    end
  end

  test "the grid takes a smallest width or a number of columns" do
    assigns = %{__changed__: nil}
    html = rendered_to_string(~H|<.media_tile_grid min="12rem" gap="1rem">x</.media_tile_grid>|)
    assert html =~ "--lui-media-tile-min: 12rem; --lui-media-tile-gap: 1rem"

    html = rendered_to_string(~H|<.media_tile_grid columns={4}>x</.media_tile_grid>|)
    assert html =~ "--lui-media-tile-columns: 4; --lui-media-tile-min: 0"
  end
end
