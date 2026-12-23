defmodule LanternUI.ZagWidgetsTest do
  @moduledoc """
  Zag-driven widget rollout A (flicker #3416, step 2, PR A + PR B).

  Accordion, tabs and pagination render Zag anatomy (`data-scope` + `data-part`) under the
  unchanged public attrs and `lui-*` styling, with `data-zag` marking roots
  the owning hook lazily upgrades to a `@zag-js/*` machine.
  """
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  alias LanternUI.Components.Accordion
  alias LanternUI.Components.Pagination
  alias LanternUI.Components.Tabs

  defp render(fun, assigns \\ %{}) do
    fun.(Map.put(assigns, :__changed__, nil)) |> rendered_to_string()
  end

  describe "accordion/1 zag markup" do
    test "hook root is the Zag root; items carry stable ids and anatomy" do
      html =
        render(fn assigns ->
          ~H"""
          <Accordion.accordion id="faq">
            <Accordion.accordion_item id="ship" expanded>
              <:header>Shipping</:header>
              <:panel>Worldwide.</:panel>
            </Accordion.accordion_item>
            <Accordion.accordion_item id="ret">
              <:header>Returns</:header>
              <:panel>Thirty days.</:panel>
            </Accordion.accordion_item>
          </Accordion.accordion>
          """
        end)

      assert html =~ ~s(phx-hook="LanternAccordion")
      assert html =~ ~s(data-zag)
      assert html =~ ~s(data-scope="accordion" data-part="root")
      assert html =~ ~s(data-scope="accordion" data-part="item")
      assert html =~ ~s(data-scope="accordion" data-part="item-trigger")
      assert html =~ ~s(data-scope="accordion" data-part="item-content")
      assert html =~ ~s(id="ship-trigger")
      assert html =~ ~s(id="ship-panel")
      assert html =~ ~s(data-value="ship")
    end

    test "controlled mode renders the server value" do
      html =
        render(fn assigns ->
          ~H"""
          <Accordion.accordion id="faq" controlled value={["ret"]}>
            <Accordion.accordion_item id="ship">
              <:header>Shipping</:header>
              <:panel>Worldwide.</:panel>
            </Accordion.accordion_item>
            <Accordion.accordion_item id="ret">
              <:header>Returns</:header>
              <:panel>Thirty days.</:panel>
            </Accordion.accordion_item>
          </Accordion.accordion>
          """
        end)

      assert html =~ ~s(data-controlled)
      assert html =~ ~s(data-value="[&quot;ret&quot;]")
    end
  end

  describe "tabs_list/1 zag markup" do
    test "hooked tablists carry data-zag and trigger anatomy; links intact" do
      html =
        render(fn assigns ->
          ~H"""
          <Tabs.tabs_list id="scope" active_tab="all">
            <:tab name="all" patch="/tickets">All</:tab>
            <:tab name="active" patch="/tickets?scope=active">Active</:tab>
          </Tabs.tabs_list>
          """
        end)

      assert html =~ ~s(phx-hook="LanternTabs")
      assert html =~ ~s(data-zag)
      assert html =~ ~s(data-scope="tabs")
      assert html =~ ~s(data-active-tab="all")
      assert html =~ ~s(data-part="trigger")
      assert html =~ ~s(data-value="all")
      assert html =~ ~s(href="/tickets")
      assert html =~ ~s(role="tab")
    end

    test "radiogroup lists stay off Zag on the legacy keyboard path" do
      html =
        render(fn assigns ->
          ~H"""
          <Tabs.tabs_list id="scope" role="radiogroup">
            <:tab name="all">All</:tab>
          </Tabs.tabs_list>
          """
        end)

      assert html =~ ~s(phx-hook="LanternTabs")
      refute html =~ ~s(data-zag)
    end
  end

  describe "pagination/1 zag markup" do
    test "nav root carries data-zag with URL-truth attrs; links intact" do
      html =
        render(fn assigns ->
          ~H"""
          <Pagination.pagination
            meta={%{current_page: 3, total_pages: 10, page_size: 10, total_count: 100}}
            patch_fn={fn params -> "/orders?#{URI.encode_query(params)}" end}
          />
          """
        end)

      assert html =~ ~s(phx-hook="LanternPagination")
      assert html =~ ~s(data-zag)
      assert html =~ ~s(data-scope="pagination" data-part="root")
      assert html =~ ~s(data-value="3")
      assert html =~ ~s(data-total-pages="10")
      assert html =~ ~s(aria-label="Pagination")
      assert html =~ ~s(data-part="item")
      assert html =~ ~s(href="/orders?page=4")
    end

    test "disabled prev exposes its name as text, not aria-label on a span" do
      html =
        render(fn assigns ->
          ~H"""
          <Pagination.pagination
            meta={%{current_page: 1, total_pages: 3, page_size: 10, total_count: 30}}
            patch_fn={fn params -> "/orders?#{URI.encode_query(params)}" end}
          />
          """
        end)

      assert html =~
               ~r/<span[^>]*lui-pg-disabled[^>]*>.*?<span class="lui-sr-only">Previous page<\/span>/s

      refute html =~ ~r/<span[^>]*lui-pg-disabled[^>]*aria-label/
    end
  end
end
