defmodule LanternUI.RecipesTest do
  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  alias LanternUI.Recipes

  @heex_dir Path.expand("../support/recipes", __DIR__)

  defp render_recipe(name) do
    assigns = Map.put(Recipes.fixture_assigns(), :__changed__, nil)
    apply(Recipes, name, [assigns]) |> rendered_to_string()
  end

  defp heex_body(name) do
    Path.join(@heex_dir, "#{name}.html.heex")
    |> File.read!()
    |> String.trim()
  end

  test "every recipe renders from the shared HEEx with fixture assigns" do
    for name <- Recipes.names() do
      html = render_recipe(name)
      assert is_binary(html) and html != "", "#{name} rendered empty"
    end
  end

  test "docs include every recipe HEEx verbatim" do
    docs = File.read!("docs/recipes.md")

    assert length(Recipes.names()) == 11

    for name <- Recipes.names() do
      body = heex_body(name)
      assert docs =~ body, "#{name} HEEx missing from docs/recipes.md"
    end
  end

  test "linear list row is a flat row with the Linear field set" do
    html = render_recipe(:linear_list_row)
    refute html =~ "lui-group-band"
    refute html =~ "group_band"
    assert html =~ "lui-list-row"
    assert html =~ "#241"
    assert html =~ "Visible progress ring"
    assert html =~ "lui-status-glyph"
    assert html =~ "lui-priority-glyph"
    assert html =~ "lui-badge"
    assert html =~ "lui-progress-ring"
    assert html =~ "Sep 3"
  end

  test "flat table is sortable, filterable, has cards, and a real add row" do
    html = render_recipe(:flat_table)
    assert html =~ "lui-datatable"
    assert html =~ "lui-datatable-fill"
    assert html =~ ~r/<label[^>]*>Kind</
    assert html =~ "Secret (1)"
    assert html =~ "order_by[]=name"
    assert html =~ "API_KEY"
    assert html =~ "lui-tr-placeholder"
    assert html =~ ~s(phx-click="add_entity")
    doc = Floki.parse_fragment!(html)
    [button] = Floki.find(doc, "tr.lui-tr-placeholder button")
    assert Floki.attribute(button, "disabled") == []
    assert Floki.attribute(button, "aria-disabled") == []
    refute html =~ "lui-group-band"
    refute html =~ "data-lantern-group"
    assert html =~ ~s(data-view="table")
    assert html =~ "Grid"
  end

  test "ticket list is one flat data_table with a status column and filter" do
    html = render_recipe(:ticket_list)
    assert html =~ "lui-datatable"
    # status filter with counts, search, and no tabs or group bands
    assert html =~ ~r/<label[^>]*>Status</
    assert html =~ "In progress (1)"
    assert html =~ "All statuses"
    assert html =~ ~s(aria-label="Search…")
    refute html =~ "lui-group-band"
    refute html =~ "data-lantern-collapse"
    refute html =~ "data-lantern-group"
    # every row carries its own status glyph + name and links to its record
    assert html =~ "lui-list-row"
    assert html =~ "in progress"
    assert html =~ "todo"
    assert html =~ ~s(href="/tickets/241")
    assert html =~ ~s(href="/tickets/240")
    assert html =~ "data-lantern-list-item"
  end

  test "inbox is list, reading pane, and properties" do
    html = render_recipe(:inbox)
    assert html =~ "Inbox · 12"
    assert html =~ "lui-card-grid"
    assert html =~ "Inbox three-column layout"
    assert html =~ "Promote this suggestion"
    assert html =~ "lui-side-panel"
  end

  test "project overview combines header, ring, stats, and flat children" do
    html = render_recipe(:project_overview)
    assert html =~ "lantern-ui"
    assert length(Regex.scan(~r/data-page-shell/, html)) == 1
    assert html =~ "lui-progress-ring"
    assert html =~ "7 / 19"
    assert html =~ "lui-stat-grid"
    assert html =~ "Apps"
    refute html =~ "lui-group-band"
    assert html =~ "#241"
  end

  test "icon toolbar exposes kbd hints" do
    html = render_recipe(:icon_toolbar)
    assert html =~ ~s(aria-label="Promote to ticket")
    assert html =~ ">P</kbd>"
    assert html =~ ">H</kbd>"
    assert html =~ ">E</kbd>"
  end

  test "capacity strip is stats plus badges" do
    html = render_recipe(:capacity_strip)
    assert html =~ "Slots"
    assert html =~ "Busy"
    assert html =~ "Waiting"
    assert html =~ "Cost"
    assert html =~ "$12"
    assert html =~ "3 waiting"
    assert html =~ "5 busy"
  end

  test "conversation composes list, scroller, action card, and kept draft" do
    html = render_recipe(:conversation)
    refute html =~ "lui-group-band"
    assert html =~ "lui-message-scroller"
    assert html =~ ~s(phx-hook="LanternMessageScroller")
    assert html =~ "<span>Jump to latest</span>"
    assert html =~ ~s(data-follow="true")
    assert html =~ "lui-message"
    assert html =~ "lui-avatar"
    assert html =~ "lui-list-row"
    assert html =~ "Index the docs bucket"
    assert html =~ ~s(id="action-plan-4-approve")
    assert html =~ ~s(id="action-plan-4-reject")
    assert html =~ "Ship the plan as written."
    assert html =~ "The run rejected this message"
    assert html =~ ~s(id="composer")
    assert html =~ ~s(phx-submit="send")
  end

  test "trace composes follow-aware timeline items with disclosure and live state" do
    html = render_recipe(:trace)
    refute html =~ "lui-group-band"
    assert html =~ "lui-message-scroller"
    assert html =~ ~s(aria-busy="true")
    assert html =~ "Live"
    assert html =~ "lui-loading"
    assert html =~ "lui-timeline"
    assert html =~ ~s(id="event-e2")
    assert html =~ ~s(data-part="item")
    assert html =~ ~s(data-message-id="e2")
    assert html =~ "data-scroll-anchor"
    assert html =~ "lui-timeline-details"
    assert html =~ "ignore_attrs"
    assert html =~ "embedded 4/12 files"
    assert html =~ "lui-log-view"
    assert html =~ "Pause run"
  end

  defp render_with(name, assigns) do
    Recipes.fixture_assigns()
    |> Map.merge(Map.new(assigns))
    |> Map.put(:__changed__, nil)
    |> then(&apply(Recipes, name, [&1]))
    |> rendered_to_string()
    |> Floki.parse_fragment!()
  end

  test "editor page saves text and settings with one button, once something changed" do
    doc = render_with(:editor_page, %{})

    assert [text] =
             Floki.find(
               doc,
               "#template-form .lui-detail-main div:not([hidden]) > * textarea[name='template[text]']"
             )

    assert Floki.attribute(text, "data-lantern-draft") == ["template-welcome"]
    assert [_] = Floki.find(doc, ".lui-detail-rail [data-variant=solid][disabled]")
    assert [_] = Floki.find(doc, "#versions a[aria-current]")
    assert Floki.find(doc, ".lui-alert, textarea[readonly]") == []

    doc = render_with(:editor_page, changed?: true)
    assert [_] = Floki.find(doc, ".lui-detail-rail [data-variant=solid]:not([disabled])")
  end

  test "an old version is read beside the hidden form, which keeps what people typed" do
    old = %{number: 1, saved_at: ~U[2026-09-02 12:00:00Z], text: "An old text"}
    versions = [%{old | number: 2}, old]
    doc = render_with(:editor_page, version: old, versions: versions, changed?: true)

    assert doc |> Floki.find("textarea[readonly]:not([name])") |> Floki.text() =~ "An old text"
    assert [_] = Floki.find(doc, "div[hidden] textarea[name='template[text]']:not([disabled])")
    assert [_] = Floki.find(doc, "[data-variant=solid][disabled]")
    assert [row] = Floki.find(doc, "#versions a[aria-current]")
    assert Floki.text(row) =~ "Version 1"

    # The focus goes to the note, so a phone shows it, and back to the row.
    assert [note] = Floki.attribute(doc, "#version-1", "phx-mounted")
    assert note =~ ~s("focus") and note =~ "#back-to-your-text"
    assert [back] = Floki.attribute(doc, "#back-to-your-text", "phx-click")
    assert back =~ ~s("focus") and back =~ ~s("/templates/welcome")

    assert [use_it] = Floki.find(doc, "[phx-value-number='1']")
    assert [restore] = Floki.attribute(use_it, "phx-click")
    assert restore =~ ~s("restore")
    # It asks only when there is something to lose.
    assert [_] = Floki.attribute(use_it, "data-confirm")
    doc = render_with(:editor_page, version: old, versions: versions)
    assert Floki.find(doc, "[data-confirm]") == []
  end

  test "request log keeps the page in the address of a row, and marks the open one" do
    doc = render_with(:request_log, %{})
    assert "/requests?page=2&request=req_2" in Floki.attribute(doc, "a.lui-row-link", "href")
    assert [row] = Floki.find(doc, "tr[aria-current]")
    assert Floki.text(row) =~ "/v1/orders"
    assert [panel] = Floki.find(doc, "#requests + #request:not([hidden])")
    assert Floki.text(panel) =~ "The address has no postcode."
    assert Floki.attribute(doc, "#request a[aria-label=Close]", "href") == ["/requests?page=2"]
    assert [close] = Floki.attribute(doc, "#request", "data-on-close")
    assert close =~ "/requests?page=2"
  end

  test "request log hides the panel without an open request, and says when one is gone" do
    doc = render_with(:request_log, params: %{}, request: nil)
    assert [_] = Floki.find(doc, "#request[hidden]")
    assert Floki.find(doc, "tr[aria-current]") == []

    doc = render_with(:request_log, params: %{"request" => "gone"}, request: nil)
    assert [panel] = Floki.find(doc, "#request:not([hidden])")
    assert Floki.text(panel) =~ "not in the log any more"
    assert [_] = Floki.find(panel, "a[aria-label=Close]")
  end
end
