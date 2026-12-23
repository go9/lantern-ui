defmodule LanternUI.SortableTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]
  require Phoenix.LiveViewTest

  alias LanternUI.Components.Sortable

  defp render(fun), do: fun.(%{__changed__: nil}) |> rendered_to_string()

  test "sortable/1 renders the hook root contract" do
    html =
      render(fn assigns ->
        ~H"""
        <Sortable.sortable id="col-1" key="1" group="board" on_drop="drop" reorder phx-target="#x">
          <div data-part="item" data-id="9" draggable="true">x</div>
        </Sortable.sortable>
        """
      end)

    assert html =~ ~s(id="col-1")
    assert html =~ ~s(class="lui-sortable")
    assert html =~ ~s(phx-hook="LanternSortable")
    assert html =~ ~s(data-key="1")
    assert html =~ ~s(data-group="board")
    assert html =~ ~s(data-event="drop")
    assert html =~ ~s(data-reorder)
    assert html =~ ~s(phx-target="#x")
    assert html =~ ~s(data-id="9")
  end

  test "every optional attribute may be nil, and reorder is off" do
    html =
      render(fn assigns ->
        ~H"""
        <Sortable.sortable id="a" key="a" group={nil} on_drop={nil} reorder={nil} class={nil}>
          x
        </Sortable.sortable>
        <Sortable.drop_zone variant={nil}>here</Sortable.drop_zone>
        """
      end)

    assert html =~ ~s(data-group="default")
    assert html =~ ~s(data-event="sortable:drop")
    assert html =~ ~s(data-variant="default")
    refute html =~ "data-reorder"
  end

  test "event, the old name of on_drop, still works" do
    {html, _log} =
      ExUnit.CaptureLog.with_log(fn ->
        render(fn assigns ->
          ~H"""
          <Sortable.sortable id="a" key="a" event="old">x</Sortable.sortable>
          """
        end)
      end)

    assert html =~ ~s(data-event="old")
  end

  defmodule Live do
    use Phoenix.LiveView
    use LanternUI

    def mount(_params, _session, socket), do: {:ok, assign(socket, :reorder, false)}
    def handle_event("toggle", _params, socket), do: {:noreply, assign(socket, :reorder, true)}

    def render(assigns) do
      ~H"""
      <button phx-click="toggle">Toggle</button>
      <.sortable id="list" key="list" reorder={@reorder}>
        <div id="row" data-part="item" data-id="1">one</div>
      </.sortable>
      """
    end
  end

  @endpoint LanternUI.TestEndpoint

  test "a patch keeps the ids, so the hook stays" do
    {:ok, view, html} = Phoenix.LiveViewTest.live_isolated(Phoenix.ConnTest.build_conn(), Live)

    patched =
      view |> Phoenix.LiveViewTest.element("button") |> Phoenix.LiveViewTest.render_click()

    for page <- [html, patched] do
      assert page =~ ~s(id="list")
      assert page =~ ~s(id="row")
    end

    assert patched =~ "data-reorder"
  end

  test "drop_zone/1 renders the landing part, variants and the action slot" do
    html =
      render(fn assigns ->
        ~H"""
        <Sortable.drop_zone variant="target">
          Scans land here
          <:actions><button>x</button></:actions>
        </Sortable.drop_zone>
        <Sortable.drop_zone>Drop here</Sortable.drop_zone>
        """
      end)

    assert html =~ ~s(data-part="drop-zone")
    assert html =~ ~s(data-variant="target")
    assert html =~ ~s(data-variant="default")
    assert html =~ ~s(class="lui-drop-zone-action")
    assert html =~ "Scans land here"
  end

  test "the module is registered, so `use LanternUI` imports sortable/1 and drop_zone/1" do
    assert LanternUI.__components__()[:sortable] == Sortable
  end

  test "list_row subtitle renders a second line and a draggable row passes through" do
    html =
      render(fn assigns ->
        ~H"""
        <LanternUI.Components.ListRow.list_row
          title="Splinter Cell"
          description="Xbox · Good · ITM-1"
          data-part="item"
          data-id="7"
          draggable="true"
        />
        <LanternUI.Components.ListRow.list_row title="Plain" />
        """
      end)

    assert html =~ ~s(data-lines="2")
    assert html =~ ~s(<span class="lui-list-row-subtitle">Xbox · Good · ITM-1</span>)
    assert html =~ ~s(draggable="true")
    assert html =~ ~s(<span class="lui-list-row-name">Plain</span>)
    assert length(String.split(html, "data-lines")) == 2
  end

  test "accepts is written for the hook only when set" do
    accepts = fn list ->
      assigns = %{accepts: list}

      ~H"""
      <Sortable.sortable id="s" key="done" accepts={@accepts}>x</Sortable.sortable>
      """
      |> rendered_to_string()
      |> Floki.parse_fragment!()
      |> Floki.attribute("data-accepts")
    end

    assert accepts.(["todo", "doing"]) == ["todo doing"]
    assert accepts.([]) == [""]
    assert accepts.(nil) == []
  end

  test "a screen reader hears the name, the keys and a place for what moved" do
    assigns = %{}

    html =
      rendered_to_string(~H"""
      <Sortable.sortable id="s" key="done" aria-label="Done">x</Sortable.sortable>
      """)

    doc = Floki.parse_fragment!(html)
    assert Floki.attribute(doc, "aria-label") == ["Done"]
    assert Floki.attribute(doc, "role") == ["group"]
    assert Floki.attribute(doc, "aria-describedby") == ["s-help"]
    assert doc |> Floki.find("#s-help[hidden]") |> Floki.text() =~ "Alt with an arrow key"
    assert [_] = Floki.find(doc, "[role=status][data-moved][data-same][data-gone]")
    assert LanternUI.ARIAConformance.audit(html) == []
  end
end
