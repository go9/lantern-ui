defmodule LanternUI.Agent.ContextCardsTest do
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

  import LanternUI.Agent.ContextCards

  test "names the list, counts it and says where each piece comes from" do
    html =
      render(fn assigns ->
        ~H"""
        <.context_cards label="All chunks" count={32} class="mine" data-x="1">
          <:card
            title="Rule"
            detail="290 characters"
            source="SOP.pdf"
            badge="PDF"
            color="danger"
            href="https://e.com"
          >
            Verify.
          </:card>
          <:card title="Row" source="Sales.csv" navigate="/a">Table.</:card>
          <:card title="Row" source="Sales.csv" patch="/b">Table.</:card>
          <:card title="Note" source="Memory">Said once.</:card>
          <:card title="Bare">Nothing else.</:card>
        </.context_cards>
        """
      end)

    assert [_] = Floki.find(html, ~s(.mine[data-x][role="group"][aria-label="All chunks"]))
    assert text(html, ".lui-agent-context-head") == "All chunks 32"
    assert text(html, "li:first-child .lui-agent-context-title") == "Rule290 characters"
    assert text(html, "li:first-child .lui-agent-context-text") == "Verify."

    assert [_] =
             Floki.find(
               html,
               ~s(li:first-child a[href="https://e.com"][target="_blank"][rel="noreferrer"])
             )

    assert text(html, ~s(b[data-color="danger"][aria-hidden="true"])) == "PDF"
    assert [_] = Floki.find(html, ~s|a[href="/a"][data-phx-link="redirect"]:not([target])|)
    assert [_] = Floki.find(html, ~s(a[href="/b"][data-phx-link="patch"]))
    assert text(html, "li:nth-child(4) span.lui-agent-context-source") == "Memory"

    assert Floki.find(
             html,
             "li:nth-child(4) a, li:nth-child(5) .lui-agent-context-source, li:nth-child(5) small"
           ) == []

    assert Floki.attribute(html, "li", "style") == for(i <- [0, 1, 2, 3, 3], do: "--i: #{i}")
  end

  test "a source with an address that is no page is only text" do
    html =
      render(fn assigns ->
        ~H"""
        <.context_cards>
          <:card title="A" source="SOP.pdf" href="javascript:alert(1)">a</:card>
        </.context_cards>
        """
      end)

    assert Floki.find(html, "a") == []
    assert text(html, "span.lui-agent-context-source") == "SOP.pdf"
  end

  test "every optional attribute accepts nil" do
    html =
      render(fn assigns ->
        ~H"""
        <.context_cards label={nil} count={nil} class={nil}>
          <:card
            title="A"
            detail={nil}
            source={nil}
            badge={nil}
            color={nil}
            href={nil}
            navigate={nil}
            patch={nil}
          >
            a
          </:card>
          <:card title="B" source="b" badge={nil} href={nil} navigate={nil} patch={nil}>b</:card>
        </.context_cards>
        """
      end)

    assert text(html, ".lui-agent-context-head") == "Context"
    assert Floki.find(html, "a, b, small, .lui-agent-context-head span") == []
  end

  test "no cards yet is an empty list" do
    html = render(fn assigns -> ~H|<.context_cards count={0} />| end)
    assert text(html, ".lui-agent-context-head") == "Context 0"
    assert Floki.find(html, "li") == []
  end
end
