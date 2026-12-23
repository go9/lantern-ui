defmodule LanternUI.PaginationTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  alias LanternUI.ARIAConformance
  alias LanternUI.Components.Pagination

  @meta %{current_page: 2, total_pages: 3, page_size: 25, total_count: 60}

  defp pager(assigns) do
    ~H"""
    <Pagination.pagination meta={@meta} patch_fn={&"/o?#{URI.encode_query(&1)}"} />
    """
  end

  defp doc(meta),
    do: pager(%{meta: meta, __changed__: nil}) |> rendered_to_string() |> Floki.parse_fragment!()

  defp read(doc, selector, name), do: doc |> Floki.find(selector) |> Floki.attribute(name)

  test "links to the page before and after, and marks the current page and size" do
    doc = doc(@meta)

    assert read(doc, ~s([aria-label="Previous page"]), "href") == ["/o?page=1"]
    assert read(doc, ~s([aria-label="Next page"]), "href") == ["/o?page=3"]
    assert read(doc, ".lui-pg-current", "aria-current") == ["page"]
    assert doc |> Floki.find(".lui-pg-current") |> Floki.text() |> String.trim() == "2"
    assert doc |> Floki.find("[data-selected]") |> Floki.text() |> String.trim() == "25 / page"
    assert read(doc, "[data-selected]", "aria-current") == ["true"]
  end

  # The same element in both states, so focus stays on it when a patch disables it.
  test "a control at either end is out of the tab order and goes nowhere new" do
    for {page, label} <- [{1, "Previous page"}, {3, "Next page"}] do
      control = Floki.find(doc(%{@meta | current_page: page}), ~s(a[aria-label="#{label}"]))

      assert Floki.attribute(control, "aria-disabled") == ["true"]
      assert Floki.attribute(control, "tabindex") == ["-1"]
      assert Floki.attribute(control, "href") == ["/o?page=#{page}"]
      assert Floki.attribute(control, "class") == ["lui-pg lui-pg-disabled"]
    end
  end

  # LiveView pairs unkeyed elements by position: the numbers must not sit between
  # prev and next, or focus jumps when their count changes.
  test "previous and next keep their place whatever the page numbers are" do
    for meta <- [@meta, %{@meta | current_page: 9, total_pages: 20}] do
      assert [{"a", _, _}, {"span", [{"class", "lui-pages"} | _], _}, {"a", _, _}] =
               doc(meta) |> Floki.find(".lui-pager") |> hd() |> Floki.children()
    end
  end

  test "a phone shows the page and the total instead of the numbers" do
    doc = doc(%{@meta | current_page: 9, total_pages: 20})
    assert Floki.attribute(doc, ".lui-pages", "data-short") == ["9 of 20"]

    css = File.read!("priv/static/lantern_ui.css")
    assert css =~ ".lui-pager .lui-pages > * { display: none; }"
    assert css =~ ".lui-pages::before { content: attr(data-short);"
  end

  test "a page outside the range shows the nearest one" do
    doc = doc(%{@meta | current_page: 99})

    assert doc |> Floki.find(".lui-pg-current") |> Floki.text() |> String.trim() == "3"
    assert read(doc, ~s([aria-label="Previous page"]), "href") == ["/o?page=2"]
  end

  # A generated id would reach the menu's links and change on every patch.
  test "no id is made up, and a given one names the menu" do
    refute pager(%{meta: @meta, __changed__: nil}) |> rendered_to_string() =~
             ~s(id="lui-pagination-)

    html =
      rendered_to_string(
        (fn assigns ->
           ~H"""
           <Pagination.pagination id="orders" meta={@meta} patch_fn={fn _ -> "/o" end} />
           """
         end).(%{meta: @meta, __changed__: nil})
      )

    assert html =~ ~s(id="orders-size")
  end

  test "optional attributes accept nil" do
    html =
      rendered_to_string(
        (fn assigns ->
           ~H"""
           <Pagination.pagination
             meta={%{current_page: nil, total_pages: nil, page_size: 10, total_count: nil}}
             patch_fn={fn _ -> "/o" end}
             id={nil}
             class={nil}
             page_size_options={nil}
             show_page_size={nil}
             sibling_count={nil}
           />
           """
         end).(%{__changed__: nil})
      )

    assert html =~ "10 / page"
    assert html =~ "100 / page"
    refute html =~ "results"
  end

  # The page size menu is `dropdown/1`, which the hook names at runtime.
  test "passes the structural ARIA conformance gate" do
    html =
      rendered_to_string(
        (fn assigns ->
           ~H"""
           <Pagination.pagination meta={@meta} patch_fn={fn _ -> "/o" end} show_page_size={false} />
           """
         end).(%{meta: %{@meta | current_page: 1}, __changed__: nil})
      )

    assert ARIAConformance.audit(html) == []
  end

  test "sizes, neighbours and id follow the attributes" do
    assigns = %{__changed__: nil, meta: %{current_page: 10, total_pages: 20, page_size: 5}}

    doc =
      ~H"""
      <Pagination.pagination
        id="orders"
        meta={@meta}
        patch_fn={fn _ -> "/o" end}
        page_size_options={[5]}
        sibling_count={2}
      />
      """
      |> rendered_to_string()
      |> Floki.parse_fragment!()

    pages = doc |> Floki.find(".lui-pages") |> Floki.text() |> String.split()
    assert pages == ~w(1 … 8 9 10 11 12 … 20)
    assert Floki.text(doc) =~ "5 / page"
    refute Floki.text(doc) =~ "25 / page"
    assert Floki.find(doc, "#orders.lui-pagination") != []
  end
end
