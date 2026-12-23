defmodule LanternUI.Agent.FlowchartTest do
  use ExUnit.Case, async: true
  use Phoenix.Component
  use LanternUI, only: [:select]
  use LanternUI.Agent, only: [:flowchart]

  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  defp chart(attrs \\ []) do
    assigns = %{__changed__: nil, attrs: attrs}

    ~H"""
    <.flowchart id="f" label="New orders" {@attrs}>
      <:step id="order" kind="Trigger" title="New order" caption="Any channel" icon="inbox" />
      <:step id="size" kind="If" title="Size" color="#f09a2f" width={356} height={104}>
        <.flowchart_rule id="total" word="If" subject="total" on_change="rule" phx-target="#t">
          is over <.select name="total" label="Total" value="100" options={["100", "500"]} />
        </.flowchart_rule>
      </:step>
      <:step id="yes" title="Review" from="size" from_label="Yes" x={10} y={400} />
      <:step id="no" title="Ship" from="size" from_label="No" />
      <:step id="end" title="Done" from={["yes", "no"]} />
      <:step id="note" title="Note" from={[]} />
    </.flowchart>
    """
    |> rendered_to_string()
    |> Floki.parse_fragment!()
  end

  test "nothing to draw, or a step with little to say, is no error" do
    html = fn steps ->
      assigns = %{__changed__: nil, steps: steps}

      ~H"""
      <.flowchart id="f" label="Orders">
        <:step :for={{id, title, kind, from} <- @steps} id={id} title={title} kind={kind} from={from} />
      </.flowchart>
      """
      |> rendered_to_string()
      |> Floki.parse_fragment!()
    end

    assert Floki.find(html.([]), "[data-node]") == []
    html = html.([{"a", nil, "Trigger", nil}, {"b", nil, nil, "gone"}])
    assert Floki.attribute(html, "[data-part=box]", "aria-label") == ["Trigger", "b"]
    assert Floki.find(html, "g[data-source]") == []
  end

  defp step(html, id), do: Floki.find(html, ~s([data-node="#{id}"]))
  defp text(html), do: html |> Floki.text() |> String.split() |> Enum.join(" ")

  test "a step comes after the one before it, or after the ones it names" do
    lines = chart() |> Floki.find("g[data-source]")

    assert Enum.map(lines, fn line ->
             {hd(Floki.attribute(line, "data-source")), hd(Floki.attribute(line, "data-target")),
              text(line)}
           end) == [
             {"order", "size", ""},
             {"size", "yes", "Yes"},
             {"size", "no", "No"},
             {"yes", "end", ""},
             {"no", "end", ""}
           ]
  end

  test "the words on a line are cut by letters, not by bytes" do
    word = fn label ->
      assigns = %{__changed__: nil, label: label}

      ~H"""
      <.flowchart id="f" label="L">
        <:step id="a" title="A" /><:step id="b" title="B" from_label={@label} />
      </.flowchart>
      """
      |> rendered_to_string()
      |> Floki.parse_fragment!()
      |> Floki.find("g[data-source] text")
      |> text()
    end

    assert word.("Одобрено менеджером") == "Одобрено менеджером"
    assert word.(String.duplicate("д", 27)) == String.duplicate("д", 27)
    assert word.(String.duplicate("д", 28)) == String.duplicate("д", 27) <> "…"
  end

  test "a canvas too wide for its place starts at the first step" do
    html = chart()

    place =
      &(html
        |> Floki.attribute(&1, "style")
        |> hd()
        |> then(fn css -> Regex.scan(~r/--(\w+):(-?\d+)/, css) end))

    at = fn css, name -> for([_, ^name, n] <- css, do: String.to_integer(n)) |> hd() end
    first = place.(~s([data-node="order"]))
    assert at.(place.("[data-part=view]"), "sx") == at.(first, "x") - 32
  end

  test "a card says its kind and title, and shows its icon and texts" do
    card = step(chart(), "order")
    assert Floki.attribute(card, "[data-part=box]", "aria-label") == ["Trigger: New order"]
    assert card |> Floki.find("p") |> Enum.map(&text/1) == ["New order", "Any channel"]
    assert [_] = Floki.find(card, ".lui-agent-flow-icon svg")
    assert Floki.attribute(chart() |> step("no"), "[data-part=box]", "aria-label") == ["Ship"]
    assert chart() |> step("no") |> Floki.find(".lui-agent-flow-kind") == []
  end

  test "a block takes the place of the texts, in the color of the step" do
    card = step(chart(), "size")
    assert Floki.find(card, "p") == []
    assert Floki.attribute(card, ".lui-agent-flow-card", "style") == ["--lui-agent-hue: #f09a2f"]
    assert Floki.attribute(chart() |> step("no"), ".lui-agent-flow-card", "style") == [""]
  end

  test "a step keeps its size, and the place the server gives it" do
    [size] = chart() |> step("size") |> Floki.attribute("style")
    assert size =~ "--w:356;--h:104"
    [place] = chart() |> step("yes") |> Floki.attribute("style")
    assert place =~ "--x:10;--y:400;"
  end

  test "the selected card and its lines light up" do
    html = chart(selected: "size", on_select: "select")
    assert Floki.attribute(html, "[data-node][data-selected]", "data-node") == ["size"]
    assert Floki.attribute(html, "g[data-lit]", "data-target") == ~w(size yes no)
    assert html |> Floki.attribute("#f", "data-on-select") == ["select"]
  end

  test "every optional attribute takes nil" do
    assigns = %{__changed__: nil, none: nil}

    html =
      ~H"""
      <.flowchart
        id="n"
        label="L"
        selected={@none}
        on_select={@none}
        on_move={@none}
        on_reset={@none}
        class={@none}
      >
        <:step id="a" title="A" />
        <:step
          id="b"
          title="B"
          kind={@none}
          caption={@none}
          icon={@none}
          color={@none}
          from={@none}
          from_label={@none}
          x={@none}
          y={@none}
          width={@none}
          height={@none}
        />
      </.flowchart>
      <.flowchart_rule id="r" word="If" subject={@none} icon={@none} on_change="c" class={@none}>
        x
      </.flowchart_rule>
      """
      |> rendered_to_string()
      |> Floki.parse_fragment!()

    assert Floki.attribute(html, "g[data-source]", "data-source") == ["a"]
    assert Floki.attribute(html, "form", "aria-label") == ["If"]
  end

  test "a rule is a form with a name, and its lists keep their labels" do
    [form] = Floki.find(chart(), "form#total")
    assert Floki.attribute(form, "phx-change") == ["rule"]
    assert Floki.attribute(form, "phx-target") == ["#t"]
    assert Floki.attribute(form, "aria-label") == ["If total"]
    assert form |> Floki.find("label") |> text() == "Total"
  end
end
