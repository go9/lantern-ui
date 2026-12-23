defmodule LanternUI.Agent.FineTuneCardTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  alias LanternUI.Agent.FineTuneCard

  defp render(fun, assigns \\ %{}) do
    fun.(Map.put(assigns, :__changed__, nil)) |> rendered_to_string() |> Floki.parse_fragment!()
  end

  defp card(state, label \\ nil) do
    render(
      fn assigns ->
        ~H"""
        <FineTuneCard.fine_tune_card
          id="card"
          title="Flavor card"
          on_change="tune"
          state={@state}
          label={@label}
          class="mine"
          phx-target="#x"
        >
          <:choice name="layout" label="Layout" value={:grid} options={[{"Row", :row}, {"Grid", :grid}]} />
          <:number name="width" label="Width" short="W" value="324" default={324} min={40} max={999} />
          <:number name="opacity" label="Opacity" value={80} default={100} suffix="%" />
          <:number name="gap" label="Gap" value={3} />
          <:select name="type" label="Type" value="Classic" options={["Classic", "Limited"]} />
        </FineTuneCard.fine_tune_card>
        """
      end,
      %{state: state, label: label}
    )
  end

  defp status(html), do: html |> Floki.find("[role=status]") |> Floki.text() |> String.trim()

  test "is a form that sends every edit, also with Enter" do
    assert [_] =
             Floki.find(
               card(nil),
               ~s(form#card.mine[phx-change="tune"][phx-submit="tune"][phx-target="#x"][aria-label="Flavor card"])
             )
  end

  test "says its title and its state in words" do
    assert card(nil) |> Floki.find(".lui-agent-tune-head") |> Floki.text() =~ "Flavor card"
    assert status(card(nil)) == "", "there from the start, or screen readers miss the first words"
    assert status(card("working")) == "Adjust"
    assert status(card("working", "Adjusting")) == "Adjusting"
    assert [_] = Floki.find(card("working"), ".lui-agent-shimmer")
    assert status(card("edited")) == "Edited"
    assert Floki.find(card("edited"), ".lui-agent-shimmer") == []
    assert status(card("paused")) == ""
    assert status(card("paused", "Paused")) == "Paused"
  end

  test "a choice is a named group of radio buttons" do
    html = card(nil)
    assert html |> Floki.find("fieldset legend") |> Floki.text() == "Layout"
    assert ["grid"] = html |> Floki.find("[name=layout][checked]") |> Floki.attribute("value")

    assert html |> Floki.find("fieldset label") |> Enum.map(&String.trim(Floki.text(&1))) == [
             "Row",
             "Grid"
           ]
  end

  test "a choice draws its options with the block" do
    html =
      render(fn assigns ->
        ~H"""
        <FineTuneCard.fine_tune_card title="Card" on_change="tune">
          <:choice :let={value} name="layout" label="Layout" options={[{"Row", "row"}]}>
            <i>{value}</i>
          </:choice>
        </FineTuneCard.fine_tune_card>
        """
      end)

    assert html |> Floki.find("fieldset i") |> Floki.text() == "row"
    assert [_] = Floki.find(html, ~s([value="row"][aria-label="Row"]))
    assert Floki.find(html, "[checked]") == []
  end

  test "a number is one field with its full name, its limits and its unit" do
    html = card(nil)

    assert [_] =
             Floki.find(
               html,
               ~s(input[type=number][name=width][aria-label="Width"][value="324"][min="40"][max="999"])
             )

    assert html |> Floki.find("label:has([name=width]) .lui-agent-tune-scrub") |> Floki.text() ==
             "W"

    assert [_] = Floki.find(html, ~s([name=opacity][min="0"][max="100"]))
    assert html |> Floki.find("label:has([name=opacity])") |> Floki.text() =~ "%"
  end

  test "a number lights up when it differs from its default" do
    assert [changed] = Floki.find(card(nil), "label[data-changed]")
    assert [_] = Floki.find(changed, "[name=opacity]")
  end

  test "1 is 1.0, and a number nobody knows differs from nothing" do
    html =
      render(fn assigns ->
        ~H"""
        <FineTuneCard.fine_tune_card title="Card" on_change="tune">
          <:number name="speed" label="Speed" value="1" default={1.0} />
          <:number name="gap" label="Gap" value={nil} default={3} />
          <:number name="size" label="Size" value="" default={3} />
        </FineTuneCard.fine_tune_card>
        """
      end)

    assert Floki.find(html, "[data-changed]") == []
    assert Floki.attribute(html, "[name=gap]", "value") == []
  end

  test "a list has an id that does not come from its name" do
    assert [id] = Floki.attribute(card(nil), ".lui-agent-tune-foot > label", "for")
    assert [_] = Floki.find(card(nil), "##{id}")
    refute id =~ "type"
  end

  test "every optional attribute accepts nil" do
    html =
      render(fn assigns ->
        ~H"""
        <FineTuneCard.fine_tune_card
          id={nil}
          title="Card"
          on_change="tune"
          state={nil}
          label={nil}
          class={nil}
        >
          <:choice name="a" label="A" value={nil} options={["x"]} />
          <:number
            name="b"
            label="B"
            short={nil}
            value={nil}
            default={nil}
            min={nil}
            max={nil}
            step={nil}
            suffix={nil}
          />
          <:select name="c" label="C" value={nil} options={["x"]} placeholder={nil} />
        </FineTuneCard.fine_tune_card>
        """
      end)

    assert [_] = Floki.find(html, ~s([name=b][min="0"][max="100"]))
    assert Floki.find(html, "[data-changed]") == []
    assert Floki.text(html) =~ "Select…"
  end
end
