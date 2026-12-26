defmodule LanternUI.BoardTest do
  use ExUnit.Case, async: true
  use Phoenix.Component
  use LanternUI

  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  defp doc(assigns) do
    ~H"""
    <.board
      :let={b}
      id="orders"
      label="Orders"
      on_drop="move"
      start="new"
      phx-target="#list"
      reorder={@reorder}
    >
      <.board_column board={b} key="new" title="New" count={3} empty="Nothing new">
        <:leading><i id="glyph"></i></:leading>
        <:actions><button id="add">Add</button></:actions>
        <.board_card id="o-1" value={1} patch="/orders/1" color="danger" fresh>
          <:header><b>Late</b></:header>
          Order 1
          <:footer><button id="ship">Ship</button></:footer>
        </.board_card>
        <.board_card id="o-2" value={2} on_click="open" busy>Order 2</.board_card>
        <.board_card id="o-3" value={3} locked>Order 3</.board_card>
        <:footer>Newest 3 of 9</:footer>
      </.board_column>
      <.board_column
        board={b}
        key="sent"
        title="Sent"
        count="90+"
        accepts={["new"]}
        shortcut="s"
        open={!@collapsed}
        on_collapse="toggle"
        empty="Nothing sent"
      />
    </.board>
    """
    |> rendered_to_string()
    |> Floki.parse_document!()
  end

  defp assigns(extra), do: Map.merge(%{collapsed: false, reorder: false, __changed__: nil}, extra)

  test "columns are named lists that exchange cards" do
    doc = doc(assigns(%{}))
    assert Floki.attribute(doc, "#orders", "aria-label") == ["Orders"]
    assert Floki.attribute(doc, "#orders", "data-start") == ["new"]
    assert Floki.attribute(doc, ".lui-sortable", "data-group") == ["orders", "orders"]
    assert Floki.attribute(doc, ".lui-sortable", "data-event") == ["move", "move"]
    assert Floki.attribute(doc, ".lui-sortable", "phx-target") == ["#list", "#list"]
    assert Floki.attribute(doc, ".lui-sortable", "data-key") == ["new", "sent"]
    assert Floki.attribute(doc, ".lui-sortable", "data-reorder") == []
    assert Floki.attribute(doc, "#orders-sent", "data-accepts") == ["new"]
    assert Floki.attribute(doc, "#orders-sent", "data-shortcut") == ["s"]
    assert doc |> Floki.find("#orders-new-title") |> Floki.text() == "New"
    assert doc |> Floki.find("section > footer") |> Floki.text() == "Newest 3 of 9"
    assert [_, _] = Floki.find(doc, "header #glyph, header #add")
    assert doc(assigns(%{reorder: true})) |> Floki.find("[data-reorder]") |> length() == 2
    assert LanternUI.ARIAConformance.audit(Floki.raw_html(doc)) == []
  end

  test "a card opens as a whole, and a busy or locked one stays" do
    doc = doc(assigns(%{}))
    assert Floki.attribute(doc, ".lui-board-card", "data-id") == ["1", "2", "3"]
    assert Floki.attribute(doc, "#o-1 > a", "href") == ["/orders/1"]
    assert Floki.attribute(doc, "#o-1", "data-color") == ["danger"]
    assert Floki.attribute(doc, "#o-1", "tabindex") == []
    assert [_] = Floki.find(doc, "#o-1[data-fresh][draggable=true] > div > #ship")
    assert Floki.attribute(doc, "#o-2 > button", "phx-click") == ["open"]
    assert Floki.attribute(doc, "#o-2 > button", "phx-value-id") == ["2"]
    assert Floki.attribute(doc, "#o-2", "aria-busy") == ["true"]
    assert Floki.find(doc, "#o-2[draggable], #o-3[draggable]") == []
    assert Floki.attribute(doc, "#o-3", "tabindex") == ["0"]
  end

  test "a collapsed column is a strip that still takes cards" do
    doc = doc(assigns(%{collapsed: true}))
    assert [_] = Floki.find(doc, "section[data-collapsed] #orders-sent[data-key=sent]")
    assert Floki.find(doc, "section[data-collapsed] ol, section[data-collapsed] p") == []

    assert [{"button", attrs, _}] = Floki.find(doc, "section[data-collapsed] button")
    assert {"aria-expanded", "false"} in attrs
    assert {"aria-label", "Show Sent"} in attrs
    assert {"phx-value-column", "sent"} in attrs

    assert Floki.attribute(doc(assigns(%{})), "section:last-of-type header button", "aria-label") ==
             ["Hide Sent"]
  end

  test "folding a column and opening a card go to the phx-target too" do
    assert doc(assigns(%{})) |> Floki.attribute("[phx-click=toggle]", "phx-target") == ["#list"]

    assigns = %{}

    card =
      ~H|<.board_card id="o" value={1} on_click="open" phx-target="#list">Order</.board_card>|
      |> rendered_to_string()
      |> Floki.parse_fragment!()

    assert Floki.attribute(card, "button", "phx-target") == ["#list"]
  end

  test "a card is a link or a button, not both" do
    assigns = %{}

    assert_raise ArgumentError, ~r/on_click/, fn ->
      rendered_to_string(
        ~H|<.board_card id="o" value={1} on_click="open" patch="/o">Order</.board_card>|
      )
    end
  end

  test "a column that loads holds the place of its cards and of its count" do
    assigns = %{}

    doc =
      ~H"""
      <.board :let={b} id="o" label="Orders" on_drop="move">
        <.board_column board={b} key="new" title="New" loading={3} empty="Nothing">Card</.board_column>
      </.board>
      """
      |> rendered_to_string()
      |> Floki.parse_fragment!()

    assert [_] = Floki.find(doc, "section[aria-busy=true]")
    assert [_, _, _] = cards = Floki.find(doc, "ol > li.lui-board-card[aria-hidden=true]")
    assert length(Floki.find(cards, ".lui-skeleton")) == 9
    assert [{"span", _, []}] = Floki.find(doc, "[data-part=count]")
    refute Floki.text(doc) =~ "Card"
  end

  test "flush marks the board for the style sheet" do
    assigns = %{}
    flush = ~H|<.board id="o" label="Orders" on_drop="move" flush>Columns</.board>|
    framed = ~H|<.board id="o" label="Orders" on_drop="move">Columns</.board>|
    assert rendered_to_string(flush) =~ "data-flush"
    refute rendered_to_string(framed) =~ "data-flush"
  end
end
