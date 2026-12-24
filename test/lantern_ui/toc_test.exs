defmodule LanternUI.TocTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest
  import LanternUI.Components.Toc

  defp html(assigns \\ %{}) do
    assigns =
      Map.merge(%{label: nil, items: [{"pack", "Pack"}, {"über-uns", "Über uns"}]}, assigns)

    rendered_to_string(~H"""
    <.toc id="t" label={@label} class={["mine", nil]} data-x="1">
      <:item :for={{id, title} <- @items} for={id}>{title}</:item>
      <h2 id="pack">Pack</h2>
    </.toc>
    """)
    |> Floki.parse_fragment!()
  end

  test "ordinary links to the headings, in their order, in a named navigation" do
    doc = html()
    assert Floki.attribute(doc, "nav a", "href") == ["#pack", "#über-uns"]
    assert doc |> Floki.find("nav ol > li > a") |> Enum.map(&Floki.text/1) == ["Pack", "Über uns"]
    assert Floki.attribute(doc, "nav", "aria-label") == ["On this page"]
    assert Floki.text(Floki.find(doc, "summary")) =~ "On this page"
    assert Floki.attribute(doc, "#t", "class") == ["lui-toc mine"]
    assert Floki.attribute(doc, "#t", "data-x") == ["1"]
  end

  test "the row starts closed, and nothing is marked before the page is read" do
    doc = html()
    assert Floki.attribute(doc, "details", "open") == []
    assert Floki.find(doc, "[aria-current]") == []
  end

  test "a label of your own names the navigation, the title and the row" do
    doc = html(%{label: "Inhalt"})
    assert Floki.attribute(doc, "nav", "aria-label") == ["Inhalt"]
    assert Floki.text(Floki.find(doc, ".lui-toc-title")) == "Inhalt"
    assert Floki.text(Floki.find(doc, "summary")) =~ "Inhalt"
  end

  test "without headings there is only the text" do
    doc = html(%{items: []})
    assert Floki.find(doc, "nav") == []
    assert Floki.text(Floki.find(doc, "h2")) == "Pack"
  end

  test "the title stands first, so on a phone the row is under it" do
    assigns = %{}

    doc =
      ~H|<.toc id="t">
  <:title>
    <h1>Returns</h1>
  </:title><:item for="a">A</:item><p>Text</p>
</.toc>|
      |> rendered_to_string()
      |> Floki.parse_fragment!()

    assert doc |> Floki.find(".lui-toc-columns > *") |> Enum.map(&elem(&1, 0)) == ~w(div nav div)
    assert Floki.text(Floki.find(doc, ".lui-toc-head h1")) == "Returns"
    assert Floki.find(html(), ".lui-toc-head") == []
  end
end
