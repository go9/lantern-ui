defmodule LanternUI.EpicPiecesTest do
  use ExUnit.Case, async: true
  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  use LanternUI,
    only: [
      :message,
      :data_table
    ]

  alias LanternUI.ARIAConformance

  defp html(rendered), do: rendered_to_string(rendered)

  test "message renders the quote slot" do
    assigns = %{__changed__: nil}

    out =
      html(~H"""
      <.message><:quote>old text</:quote>reply</.message>
      """)

    assert out =~ ~s(<blockquote class="lui-message-quote">)
    assert out =~ "old text"
    refute html(~H|<.message>reply</.message>|) =~ "blockquote"
  end

  test "data_table expandable rows toggle with aria-expanded and show detail" do
    meta = %{
      flop: %{page_size: 25, order_by: [:name], order_directions: [:asc]},
      params: %{},
      current_page: 1,
      total_pages: 1,
      page_size: 25,
      total_count: 2
    }

    assigns = %{__changed__: nil, meta: meta, rows: [%{id: 1, name: "A"}, %{id: 2, name: "B"}]}

    out =
      html(~H"""
      <.data_table
        id="t"
        rows={@rows}
        meta={@meta}
        path="/x"
        pagination={false}
        row_toggle={fn _ -> %Phoenix.LiveView.JS{} end}
        row_expanded={&(&1.id == 2)}
      >
        <:col :let={r} label="Name">{r.name}</:col>
        <:row_detail :let={r}>detail for {r.name}</:row_detail>
      </.data_table>
      """)

    assert out =~ ~s(aria-expanded="true")
    assert out =~ ~s(aria-expanded="false")
    assert out =~ "detail for B"
    refute out =~ "detail for A"
    assert out =~ ~s(id="t-row-2-detail")
  end
end
