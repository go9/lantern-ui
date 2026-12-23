defmodule LanternUI.ThumbnailTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest
  import LanternUI.Components.Thumbnail

  defp doc(rendered), do: rendered |> rendered_to_string() |> Floki.parse_fragment!()

  test "an image is a button, so that focus shows the larger one" do
    assigns = %{}

    html =
      doc(~H|<.thumbnail id="a" src="/a.jpg" alt="Tomato soup" size="md" class="x" title="T" />|)

    assert [_] =
             Floki.find(
               html,
               ~s(button#a.lui-thumbnail.x[type="button"][data-size="md"][title="T"][phx-hook="LanternThumbnail"])
             )

    assert Floki.attribute(html, "aria-label") == ["Tomato soup"]
    assert Floki.attribute(html, "img", "src") == ["/a.jpg"]
    assert Floki.attribute(html, "img", "alt") == [""]
  end

  test "an image without a description still has a name" do
    assigns = %{}
    assert Floki.attribute(doc(~H|<.thumbnail id="a" src="/a.jpg" />|), "aria-label") == ["Image"]
  end

  test "no source is an icon of the same size, without a hook" do
    assigns = %{}

    for src <- [nil, ""] do
      assigns = Map.put(assigns, :src, src)
      html = doc(~H|<.thumbnail id="a" src={@src} alt="Tomato soup" data-row="1" />|)

      assert [_] =
               Floki.find(
                 html,
                 ~s(span#a.lui-thumbnail[role="img"][aria-label="No image"][data-row="1"])
               )

      assert Floki.find(html, "button, img, [phx-hook]") == []
    end
  end
end
