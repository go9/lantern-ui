defmodule LanternUI.CarouselTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest
  import LanternUI.Components.Carousel

  defp doc(assigns \\ %{}) do
    assigns = Map.merge(%{names: ["Ada", "Tom"], min: "16rem"}, assigns)

    ~H"""
    <.carousel id="c" label="Customers" min={@min} class={["mine", nil]} data-x="1">
      <:heading>
        <h2>Who uses it</h2>
      </:heading>
      <:item :for={name <- @names}><a href="#">{name}</a></:item>
    </.carousel>
    """
    |> rendered_to_string()
    |> Floki.parse_fragment!()
  end

  test "a named list with one entry per item, that reads without a script" do
    doc = doc()
    assert Floki.attribute(doc, "section#c", "aria-label") == ["Customers"]
    assert Floki.attribute(doc, "section#c", "class") == ["lui-carousel mine"]
    assert Floki.attribute(doc, "section#c", "data-x") == ["1"]

    assert doc |> Floki.find("ul[role=list] > li > a") |> Enum.map(&Floki.text/1) == [
             "Ada",
             "Tom"
           ]

    assert Floki.text(Floki.find(doc, "h2")) == "Who uses it"
  end

  test "the buttons are named, send no form, and stay hidden until a script can serve them" do
    doc = doc()
    assert [_] = Floki.find(doc, ".lui-carousel-nav[hidden]")
    assert Floki.attribute(doc, "button", "aria-label") == ["Previous", "Next"]
    assert Floki.attribute(doc, "button", "type") == ["button", "button"]
    assert Floki.attribute(doc, "button", "data-dir") == ["prev", "next"]
  end

  test "the smallest width of an item is the caller's, and nil means the default" do
    assert Floki.attribute(doc(%{min: "20rem"}), "#c", "style") == ["--lui-carousel-min: 20rem"]
    assert Floki.attribute(doc(%{min: nil}), "#c", "style") == ["--lui-carousel-min: 16rem"]
  end

  test "without items there is nothing" do
    assert doc(%{names: []}) == []
  end

  test "two without an id have their own" do
    assigns = %{}

    ids =
      ~H"""
      <.carousel :for={_ <- 1..2} label="A">
        <:item>One</:item>
      </.carousel>
      """
      |> rendered_to_string()
      |> Floki.parse_fragment!()
      |> Floki.attribute("section", "id")

    assert [a, b] = ids
    assert a != b
  end

  test "a width that would end the declaration is not used" do
    style = fn min -> Floki.attribute(doc(%{min: min}), "section", "style") end
    assert style.("min(20rem, 100%)") == ["--lui-carousel-min: min(20rem, 100%)"]

    for bad <- ["1rem; position: fixed", "}", "", nil],
        do: assert(style.(bad) == ["--lui-carousel-min: 16rem"])
  end

  test "with autoplay it has a clock, a mark for each item and a button that stops it" do
    play = fn seconds, items ->
      assigns = %{seconds: seconds, items: items}

      ~H|<.carousel id="p" label="P" autoplay={@seconds}>
  <:item :for={i <- @items}>{i}</:item>
</.carousel>|
      |> rendered_to_string()
      |> Floki.parse_fragment!()
    end

    doc = play.(7, 1..3)
    assert Floki.attribute(doc, "#p", "style") |> hd() =~ "; --lui-carousel-every: 7s"
    assert Floki.attribute(doc, "[data-to]", "aria-label") == ["1 of 3", "2 of 3", "3 of 3"]
    assert Floki.attribute(doc, "button", "type") |> Enum.uniq() == ["button"]
    assert Floki.attribute(doc, "button[aria-pressed]", "aria-label") == ["Pause"]

    for still <- [play.(nil, 1..3), play.(0, 1..3), play.(7, [1])] do
      assert Floki.find(still, "[data-to], [aria-pressed]") == []
      refute Floki.attribute(still, "#p", "style") |> hd() =~ "every"
    end
  end
end
