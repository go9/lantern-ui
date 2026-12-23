defmodule LanternUI.PriceCellTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  alias LanternUI.Components.PriceCell

  defp render(fun, assigns \\ %{}) do
    fun.(Map.put(assigns, :__changed__, nil)) |> rendered_to_string()
  end

  test "price_cell renders a pressed-state button with label and price" do
    html =
      render(fn assigns ->
        ~H"""
        <PriceCell.price_cell label="NM" price="$42" selected phx-click="pick" phx-value-id="1" />
        """
      end)

    assert html =~ ~s(type="button")
    assert html =~ ~s(class="lui-price-cell")
    assert html =~ ~s(aria-pressed="true")
    assert html =~ ~s(data-selected="true")
    assert html =~ ~s(phx-click="pick")
    assert html =~ ~s(phx-value-id="1")
    assert html =~ "NM"
    assert html =~ "$42"
  end

  test "an unpriced cell shows an em dash; show_price=false hides the price line" do
    html = render(fn assigns -> ~H|<PriceCell.price_cell label="LP" />| end)
    assert html =~ ~s(aria-pressed="false")
    refute html =~ "data-selected"
    assert html =~ "—"

    html =
      render(fn assigns -> ~H|<PriceCell.price_cell label="Standard" show_price={false} />| end)

    refute html =~ "lui-price-cell-price"
  end

  test "price_cell_group captions and names its row" do
    html =
      render(fn assigns ->
        ~H"""
        <PriceCell.price_cell_group label="Raw">
          <PriceCell.price_cell label="NM" price="$42" />
        </PriceCell.price_cell_group>
        """
      end)

    assert html =~ ~s(class="lui-price-caption")
    assert html =~ ~s(role="group" aria-label="Raw")
  end

  test "a held count marks the cell and is announced; nil and 0 render nothing" do
    html = render(fn assigns -> ~H|<PriceCell.price_cell label="NM" price="$42" count={3} />| end)
    assert html =~ ~s(data-counted="true")
    assert html =~ ~s(class="lui-price-cell-count")
    assert html =~ "×3"
    assert html =~ "3 held"

    for count <- [nil, 0] do
      html =
        render(fn assigns -> ~H|<PriceCell.price_cell label="NM" count={@count} />| end, %{
          count: count
        })

      refute html =~ "data-counted"
      refute html =~ "lui-price-cell-count"
    end
  end
end
