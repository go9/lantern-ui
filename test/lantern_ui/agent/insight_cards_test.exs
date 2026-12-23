defmodule LanternUI.Agent.InsightCardsTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  alias LanternUI.Agent.InsightCards

  defp parse(rendered), do: rendered |> rendered_to_string() |> Floki.parse_fragment!()

  test "one card shows, and one card alone has no arrows" do
    assigns = %{__changed__: nil}

    html =
      parse(~H"""
      <InsightCards.insight_cards id="i" title="Findings">
        <:card ask="Why?" on_ask="why">One</:card>
        <:card id="mine">Two</:card>
      </InsightCards.insight_cards>
      """)

    assert Floki.attribute(html, "section", "aria-label") == ["Findings"]
    assert html |> Floki.find("header strong") |> Floki.text() == "Findings"
    assert Floki.attribute(html, "article", "id") == ["i-card-0", "mine"]
    assert Floki.attribute(html, "article[data-current]", "id") == ["i-card-0"]
    assert Floki.attribute(html, "article button", "phx-click") == ["why"]
    assert Floki.attribute(html, "[data-step]", "data-step") == ["-1", "1"]

    html =
      parse(~H"""
      <InsightCards.insight_cards id={nil} title={nil} class={nil}>
        <:card id={nil} ask={nil} on_ask={nil}>One</:card>
      </InsightCards.insight_cards>
      """)

    assert Floki.find(html, "button") == []
    assert Floki.attribute(html, "section", "aria-label") == ["Insights"]
  end

  defp chart(values, labels \\ nil, format \\ nil) do
    assigns = %{__changed__: nil, values: values, labels: labels, format: format}

    parse(~H"""
    <InsightCards.insight_chart id="c" label="Cost" labels={@labels} format={@format} class={nil}>
      <:series name="Ice" values={@values} color={nil} value={nil} tone={nil} />
      <:series name="Cream" values={Enum.map(@values, &(&1 && &1 * 2))} color="danger" />
    </InsightCards.insight_chart>
    """)
  end

  defp plot(html, name),
    do: html |> Floki.attribute("#c-plot, #c-plot [role=slider]", name) |> hd()

  test "every point can be read, with its label and format" do
    html = chart([1, 2, 3], ~w(Jan Feb Mar), &"$#{&1}")
    assert plot(html, "aria-valuemax") == "2"
    assert plot(html, "aria-valuetext") == "Mar, Ice $3, Cream $6"
    assert Jason.decode!(plot(html, "data-texts")) == [~w($1 $2 $3), ~w($2 $4 $6)]
    assert Jason.decode!(plot(html, "data-names")) == ~w(Ice Cream)
    assert Jason.decode!(plot(html, "data-labels")) == ~w(Jan Feb Mar)
    assert html |> Floki.find(".lui-agent-insight-axis span") |> length() == 3
    assert chart([1, 2]) |> plot("aria-valuetext") == "Ice 2, Cream 4"
  end

  test "a line above the chart, or the label of a split without one" do
    assigns = %{__changed__: nil}

    html =
      parse(~H"""
      <InsightCards.insight_chart label="Cost">
        <:title>High cost</:title>
        <:series name="Ice" values={[1, 2]} />
      </InsightCards.insight_chart>
      <InsightCards.insight_split label="Stock">
        <:title>In stock</:title>
        <:part name="Mint" percent={100} />
      </InsightCards.insight_split>
      <InsightCards.insight_split label="Stock">
        <:part name="Mint" percent={100} />
      </InsightCards.insight_split>
      """)

    titles = Floki.find(html, ".lui-agent-insight-title")

    assert Enum.map(titles, &(&1 |> Floki.text() |> String.trim())) == [
             "High cost",
             "In stock",
             "Stock"
           ]

    assert Floki.find(chart([1]), ".lui-agent-insight-title") == []
  end

  test "a higher value is higher up, and no value leaves the plot" do
    tops = fn html ->
      for style <- Floki.attribute(html, ".lui-agent-insight-plot > i", "style"),
          do: style |> String.replace(~r/[^\d.]/, "") |> Float.parse() |> elem(0)
    end

    assert [low, high] = tops.(chart([1, 2, 3]))
    assert high < low
    assert Enum.all?([low, high], &(&1 >= 0 and &1 <= 100))
  end

  test "one value, equal values and no values still draw" do
    for values <- [[5], [0, 0, 0], []],
        do: assert([_plot] = Floki.find(chart(values), "[role=slider]"))
  end

  test "split: the first part is chosen in the amounts, the bar and the text" do
    assigns = %{__changed__: nil}

    html =
      parse(~H"""
      <InsightCards.insight_split id="s" label="Stock" class={nil}>
        <:part name="Vanilla" percent={72.5} amount="$51" color="warning">Most of it.</:part>
        <:part name="Mint" percent={27.5} amount={nil} color={nil}>Two weeks left.</:part>
      </InsightCards.insight_split>
      """)

    assert Floki.attribute(html, "button", "aria-pressed") == ["true", "false"]
    assert Floki.attribute(html, "[data-on]", "data-part") == ["0", "0", "0"]
    # The bar is for the pointer; its parts press the buttons.
    assert Floki.attribute(html, "label", "for") == ["s-0", "s-1"]
  end

  test "a value that is missing is a gap, not an error" do
    html = chart([1, nil, 3, nil], ~w(Jan Feb Mar Apr), &"$#{&1}")
    assert Jason.decode!(plot(html, "data-texts")) |> hd() == ["$1", nil, "$3", nil]
    assert plot(html, "aria-valuetext") == "Apr"
    assert [_plot] = Floki.find(chart([nil, nil]), "[role=slider]")
  end

  test "more than one line gets a button for each to hide it" do
    buttons = Floki.find(chart([1, 2]), ".lui-agent-insight-lines button")
    assert Enum.map(buttons, &(&1 |> Floki.text() |> String.trim())) == ["Ice", "Cream"]
    assert Floki.attribute(buttons, "aria-pressed") == ["true", "true"]
    assigns = %{__changed__: nil}

    one =
      parse(~H"""
      <InsightCards.insight_chart label="Cost">
        <:series name="Ice" values={[1, 2]} />
      </InsightCards.insight_chart>
      """)

    assert Floki.find(one, "button") == []
  end

  test "in a form nothing in them submits, and two without an id have ids of their own" do
    assigns = %{__changed__: nil}

    html =
      parse(~H"""
      <InsightCards.insight_cards :for={_ <- 1..2}>
        <:card ask="Why?" on_ask="why">
          <InsightCards.insight_chart label="Cost">
            <:series name="Ice" values={[1, 2]} />
            <:series name="Cream" values={[1, 2]} />
          </InsightCards.insight_chart>
        </:card>
        <:card>
          <InsightCards.insight_split label="Stock">
            <:part name="Mint" percent={100} />
          </InsightCards.insight_split>
        </:card>
      </InsightCards.insight_cards>
      """)

    buttons = Floki.find(html, "button")
    assert length(buttons) == 12
    assert Floki.attribute(buttons, "type") == List.duplicate("button", 12)

    ids = Floki.attribute(html, "[id]", "id")
    assert length(ids) == 16
    assert ids == Enum.uniq(ids)
  end
end
