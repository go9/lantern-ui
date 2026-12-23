defmodule LanternUI.Agent.RecommendationCardTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  defp render(fun, assigns \\ %{}) do
    fun.(Map.put(assigns, :__changed__, nil)) |> rendered_to_string() |> Floki.parse_fragment!()
  end

  defp text(html, selector),
    do:
      html
      |> Floki.find(selector)
      |> Floki.text()
      |> String.trim()
      |> String.replace(~r/\s+/, " ")

  import LanternUI.Agent.RecommendationCard

  @shown ".lui-agent-recommendation-text:not([hidden])"

  defp card(assigns) do
    render(
      fn assigns ->
        ~H"""
        <.recommendation_card
          id="r"
          title="Order?"
          selected={@selected}
          accepted={@accepted}
          on_select="choose"
          on_accept="order"
        >
          <:option value="a" title="Cones, 7 days" confidence={3}>Reorder cones</:option>
          <:option value="b" title="Vanilla" confidence={2} action="Configure">Switch vanilla</:option>
          <:option value="c" title="All" label="Ask first">Everything</:option>
        </.recommendation_card>
        """
      end,
      Enum.into(assigns, %{selected: nil, accepted: false})
    )
  end

  defp accept(html) do
    [{_, attrs, _}] = Floki.find(html, "#r-accept button")
    Map.new(attrs)
  end

  test "shows the first option and offers the others, closed" do
    html = card(%{})
    assert [_] = Floki.find(html, ~s(#r[role="group"][aria-labelledby="r-title"]))
    assert text(html, "#r-title") == "Order?"
    assert text(html, @shown) == "Reorder cones"
    assert text(html, ".lui-agent-recommendation-sure") == "High confidence"

    assert [_] =
             Floki.find(
               html,
               ~s(.lui-agent-recommendation-sure [data-level="3"][aria-hidden="true"])
             )

    assert text(html, "#r-accept") == "Accept"

    assert %{"phx-click" => "order", "phx-value-option" => "a", "data-color" => "info"} =
             accept(html)

    assert [_] = Floki.find(html, ~s([aria-expanded="false"][aria-controls="r-others"]))
    assert [_] = Floki.find(html, ~s(#r-others[data-open="false"]))
    others = Floki.find(html, ~s([aria-labelledby="r-others-title"] [phx-click]))
    assert Floki.attribute(others, "phx-value-option") == ["b", "c"]
    assert Enum.map(others, &text(&1, "small")) == ["Needs review", "Ask first"]

    # The rows change places, so the focus leaves them: a second Enter must not pick another one.
    for command <- Floki.attribute(others, "phx-click") do
      assert [["push", %{"event" => "choose"}], ["focus", %{"to" => %{"closest" => card}}]] =
               Jason.decode!(command)

      assert [_] = Floki.find(html, ~s(#r[tabindex="-1"]#{card}))
    end
  end

  test "the selected option takes its place" do
    html = card(%{selected: "b"})
    assert text(html, @shown) == "Switch vanilla"
    assert text(html, "#r-accept") == "Configure"
    assert text(html, ".lui-agent-recommendation-sure") == "Needs review"
    assert %{"phx-value-option" => "b", "data-color" => "primary"} = accept(html)
    assert Floki.attribute(html, "#r-others button", "phx-value-option") == ["a", "c"]
  end

  test "an accepted one says so once and cannot be accepted again" do
    html = card(%{accepted: true})
    assert text(html, "#r-accept") == "Accepted"
    assert %{"aria-disabled" => "true", "data-color" => "success"} = accept(html)
    refute Map.has_key?(accept(html), "phx-click")
    assert text(html, ~s([role="status"])) == "Accepted"
    assert Floki.find(html, ~s(button [role="status"])) == []
    assert text(card(%{}), ~s([role="status"])) == ""
  end

  test "one option has no alternatives, and every optional attribute accepts nil" do
    html =
      render(fn assigns ->
        ~H"""
        <.recommendation_card
          id={nil}
          title="Go?"
          selected={nil}
          accepted={nil}
          on_select={nil}
          on_accept={nil}
          class={nil}
          data-x="1"
        >
          <:option value="a" title="A" confidence={nil} label={nil} action={nil}>Text</:option>
        </.recommendation_card>
        """
      end)

    assert [_] = Floki.find(html, ".lui-agent-recommendation[data-x]")
    assert length(Floki.find(html, "button")) == 1
    assert text(html, ".lui-agent-recommendation-sure") == "No signal"
    assert [_] = Floki.find(html, ~s([data-level="0"]))
  end
end
