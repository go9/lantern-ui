defmodule LanternUI.ShowcasePartsTest do
  @moduledoc "cover, gallery, picture_wall, rise and tilt: the parts of a page that shows something off."
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest
  use LanternUI, only: [cover: 1, gallery: 1, picture_wall: 1, rise: 1, tilt: 1]

  defp parse(heex), do: heex |> rendered_to_string() |> Floki.parse_fragment!()

  describe "cover/1" do
    defp cover_of(assigns) do
      assigns = Map.merge(%{name: "Harbor", src: nil, ratio: nil}, assigns)

      parse(~H"""
      <.cover name={@name} image_src={@src} aspect_ratio={@ratio} class={["mine", nil]} data-x="1" />
      """)
    end

    test "the same name has the same colors, another name has others" do
      [one] = Floki.attribute(cover_of(%{}), "div", "style")
      assert [^one] = Floki.attribute(cover_of(%{}), "div", "style")
      refute [one] == Floki.attribute(cover_of(%{name: "Tidemark"}), "div", "style")
    end

    test "a picture fills it, and nothing moves under it; an empty address is no picture" do
      doc = cover_of(%{src: "/a.png"})
      assert Floki.attribute(doc, "img", "src") == ["/a.png"]
      assert Floki.attribute(doc, "img", "alt") == [""]
      assert Floki.find(doc, "i") == []
      assert [_, _, _] = Floki.find(cover_of(%{src: ""}), "i")
      assert Floki.find(cover_of(%{src: ""}), "img") == []
    end

    test "a screen reader skips it, and it survives without a name" do
      doc = cover_of(%{name: nil})
      assert Floki.attribute(doc, "div", "aria-hidden") == ["true"]
      assert Floki.attribute(doc, "div", "class") == ["lui-cover mine"]
      assert Floki.attribute(doc, "div", "data-x") == ["1"]
    end

    test "a ratio that is none, or that would end the declaration, is not used" do
      ratio = fn ratio ->
        [style] = Floki.attribute(cover_of(%{ratio: ratio}), "div", "style")
        style |> String.split("--lui-cover-ratio: ") |> List.last()
      end

      assert ratio.("3/1") == "3/1"
      for bad <- [nil, "3:1", "wide", "3/1; position: fixed"], do: assert(ratio.(bad) == "4/1")
    end
  end

  describe "rise/1" do
    test "its place in the group is a number for the CSS, and a long group does not wait forever" do
      assigns = %{}

      doc =
        parse(~H|<.rise :for={n <- [nil, 2, 90]} order={n} class="mine" data-x="1">Hi</.rise>|)

      assert Floki.attribute(doc, "div", "style") ==
               for(n <- [0, 2, 8], do: "--lui-rise-order: #{n}")

      assert Floki.attribute(doc, "div", "class") |> hd() == "lui-rise mine"
      assert Floki.attribute(doc, "div", "data-x") == ["1", "1", "1"]
      assert Floki.text(doc) =~ "Hi"
    end
  end

  describe "tilt/1" do
    test "it wraps one card, and two without an id have their own" do
      assigns = %{}

      doc =
        parse(~H|<.tilt :for={_ <- 1..2} class="mine" data-x="1"><a href="#">Card</a></.tilt>|)

      assert [a, b] = Floki.attribute(doc, "div", "id")
      assert a != b
      assert Floki.attribute(doc, "div", "phx-hook") == ["LanternTilt", "LanternTilt"]
      assert Floki.attribute(doc, "div", "class") |> hd() == "lui-tilt mine"
      assert Floki.attribute(doc, "div", "data-x") == ["1", "1"]
      assert [_, _] = Floki.find(doc, "a")
    end
  end

  describe "picture_wall/1" do
    defp wall(assigns) do
      assigns = Map.merge(%{images: ["/a.png", "", nil, "/b.png"], rows: nil}, assigns)

      parse(~H|<.picture_wall id="w" images={@images} rows={@rows} class="mine" data-x="1" />|)
    end

    test "few pictures repeat, each row starts with another one, and each row is there twice" do
      doc = wall(%{images: ~w(/a /b /c), rows: 2})
      assert [one, two] = Floki.find(doc, ".lui-picture-wall-plane > div")
      first = Floki.attribute(one, "img", "src")
      assert first == List.duplicate(~w(/a /b /c), 4) |> List.flatten()
      assert hd(Floki.attribute(two, "img", "src")) == "/c"
      assert length(Floki.find(wall(%{}), ".lui-picture-wall-plane > div")) == 3
    end

    test "its pictures come after what the page needs first" do
      assert Floki.attribute(wall(%{}), "img", "loading") |> Enum.uniq() == ["lazy"]
      assert Floki.attribute(wall(%{}), "img", "fetchpriority") |> Enum.uniq() == ["low"]
    end

    test "empty addresses are left out, and without pictures there is no wall" do
      assert wall(%{}) |> Floki.attribute("img", "src") |> Enum.uniq() == ["/a.png", "/b.png"]
      assert wall(%{images: [nil, ""]}) == []
      assert wall(%{images: nil}) == []
    end

    test "only its button is for people who do not see it, and the button stops it" do
      doc = wall(%{})
      assert Floki.attribute(doc, ".lui-picture-wall-view", "aria-hidden") == ["true"]
      assert Floki.attribute(doc, "button", "type") == ["button"]
      assert Floki.attribute(doc, "button", "aria-label") == ["Pause"]
      assert Floki.attribute(doc, "button", "aria-pressed") == ["false"]
      assert Floki.attribute(doc, "button", "phx-click") |> hd() =~ "toggle_attr"
      assert Floki.attribute(doc, "#w", "class") == ["lui-picture-wall mine"]
      assert Floki.attribute(doc, "#w", "data-x") == ["1"]
    end
  end

  describe "gallery/1" do
    defp gallery_of(images) do
      assigns = %{images: images}

      parse(~H"""
      <.gallery id="g" label="Screens" class="mine" data-x="1">
        <:image :for={{src, alt, text} <- @images} src={src} alt={alt}>{text}</:image>
      </.gallery>
      """)
    end

    @two [{"/a.png", "The inbox", "Inbox"}, {"/b.png", nil, "Reply"}]

    test "a named list of links to the files, which works without a script" do
      doc = gallery_of(@two)
      assert Floki.attribute(doc, "section#g", "aria-label") == ["Screens"]
      assert Floki.attribute(doc, "section#g", "class") == ["lui-gallery mine"]
      assert Floki.attribute(doc, "section#g", "data-x") == ["1"]
      assert Floki.attribute(doc, "ul[role=list] > li a", "href") == ["/a.png", "/b.png"]
      assert Floki.attribute(doc, "ul a img", "alt") == ["The inbox", "Image"]
      assert doc |> Floki.find("figcaption") |> Enum.map(&Floki.text/1) == ["Inbox", "Reply"]
    end

    test "the buttons are named and send no form" do
      doc = gallery_of(@two)

      assert Floki.attribute(doc, ".lui-gallery-strip button", "aria-label") ==
               ["Previous", "Image 1", "Image 2", "Next"]

      assert Floki.attribute(doc, "dialog button", "aria-label") == ["Close", "Previous", "Next"]
      assert Floki.attribute(doc, "button", "type") |> Enum.uniq() == ["button"]
      assert Floki.attribute(doc, "dialog", "aria-label") == ["Screens"]
      assert Floki.attribute(doc, "dialog", "phx-update") == ["ignore"]
    end

    test "known sizes hold the place, and tall pictures open at the second" do
      doc = fn images ->
        assigns = %{images: images}

        parse(~H"""
        <.gallery label="Screens">
          <:image :for={{w, h} <- @images} src="/a.png" width={w} height={h} />
        </.gallery>
        """)
      end

      tall = doc.([{956, 2080}, {1600, 900}, {956, 2080}])

      assert ["--lui-gallery-px: 956; --lui-gallery-py: 2080" | _] =
               Floki.attribute(tall, "ul img", "style")

      assert Floki.attribute(tall, "section", "data-start") == ["1"]

      for other <- [
            [{956, 2080}, {956, 2080}],
            [{1600, 900}, {956, 2080}, {1, 1}],
            [{nil, nil}, {0, 9}, {"1;x", 2}]
          ],
          do: assert(Floki.attribute(doc.(other), "section", "data-start") == [])

      assert Floki.attribute(doc.([{nil, 5}, {0, 9}, {"1;x", 2}]), "ul img", "width") == []
    end

    test "the first picture loads at once, the others when people come near" do
      doc = gallery_of(@two)
      assert Floki.attribute(doc, "ul img", "loading") == ["lazy"]
      assert Floki.attribute(doc, ".lui-gallery-strip img", "loading") == ["lazy", "lazy"]
    end

    test "a small version is for phones and for the row of small pictures" do
      assigns = %{}

      doc =
        parse(~H"""
        <.gallery label="S">
          <:image src="/a.png" thumb_src="/a-small.png" />
          <:image src="/b.png" />
        </.gallery>
        """)

      assert Floki.attribute(doc, "ul source", "srcset") == ["/a-small.png"]
      assert Floki.attribute(doc, "ul img", "src") == ["/a.png", "/b.png"]
      assert Floki.attribute(doc, ".lui-gallery-strip img", "src") == ["/a-small.png", "/b.png"]
    end

    test "one picture has nothing to go to; none is no gallery" do
      doc = gallery_of([hd(@two)])
      assert Floki.find(doc, ".lui-gallery-strip") == []
      assert gallery_of([]) == []
    end

    test "a script address is no link, and a picture without content has no caption" do
      assert Floki.attribute(gallery_of([{"javascript:alert(1)", "x", "y"}]), "a", "href") == []
      assigns = %{}
      doc = parse(~H|<.gallery label="S"><:image src="/a.png" alt="A" /></.gallery>|)
      assert Floki.find(doc, "figcaption") == []
    end
  end
end
