defmodule LanternUI.DenseAppTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  alias LanternUI.Components.Inspector
  alias LanternUI.Components.ListRow
  alias LanternUI.Components.SidePanel
  alias LanternUI.Components.StateGlyph

  defmodule ImporterFixture do
    use Phoenix.Component

    use LanternUI,
      only: [
        :list_row,
        :inspector,
        :state_glyph,
        :side_panel
      ]

    def representative(assigns) do
      ~H"""
      <.list_row title="Row" />
      <.inspector aria-label="Properties">
        <.inspector_section title="Meta">
          Body
        </.inspector_section>
      </.inspector>
      <.status_glyph status={:done} />
      <.priority_glyph priority={:high} />
      <.side_panel id="panel-imp" open>Body</.side_panel>
      """
    end
  end

  defp render(fun, assigns \\ %{}) do
    fun.(Map.put(assigns, :__changed__, nil)) |> rendered_to_string()
  end

  describe "list_row/1" do
    test "renders title, identifier, parent prefix, and slots" do
      html =
        render(fn assigns ->
          ~H"""
          <ListRow.list_row identifier="#241" title="Visible ring" parent="Primitives">
            <:leading><span class="lead">L</span></:leading>
            <:meta><span class="chip">ui</span></:meta>
            <:trailing>Sep 3</:trailing>
          </ListRow.list_row>
          """
        end)

      assert html =~ ~s(class="lui-list-row")
      assert html =~ ~s(class="lui-list-row-id")
      assert html =~ "#241"
      assert html =~ "Primitives ›"
      assert html =~ "Visible ring"
      assert html =~ "lead"
      assert html =~ "ui"
      assert html =~ "Sep 3"
      refute html =~ "<a"
    end

    test "navigate/patch/href make the row a link; selected sets data-selected" do
      nav =
        render(fn assigns ->
          ~H"""
          <ListRow.list_row title="Go" navigate="/t/1" selected />
          """
        end)

      doc = Floki.parse_fragment!(nav)
      assert Floki.find(doc, "a.lui-list-row") != []
      assert Floki.attribute(Floki.find(doc, "a.lui-list-row"), "href") == ["/t/1"]
      assert Floki.find(doc, "a.lui-list-row[data-selected]") != []
    end
  end

  describe "inspector/1" do
    test "section heading" do
      html =
        render(fn assigns ->
          ~H"""
          <Inspector.inspector aria-label="Ticket">
            <Inspector.inspector_section title="Properties">
              Body
            </Inspector.inspector_section>
          </Inspector.inspector>
          """
        end)

      doc = Floki.parse_fragment!(html)
      assert Floki.find(doc, "aside.lui-inspector") != []
      assert Floki.text(Floki.find(doc, ".lui-inspector-heading")) =~ "Properties"
    end
  end

  describe "state_glyph/1" do
    test "status set: backlog dotted, todo empty, in_progress half, done check, cancelled x" do
      backlog =
        render(fn assigns ->
          ~H"""
          <StateGlyph.state_glyph kind="status" value="backlog" />
          """
        end)

      todo =
        render(fn assigns ->
          ~H"""
          <StateGlyph.status_glyph status={:todo} />
          """
        end)

      selected =
        render(fn assigns ->
          ~H"""
          <StateGlyph.status_glyph status={:selected_for_dev} />
          """
        end)

      progress =
        render(fn assigns ->
          ~H"""
          <StateGlyph.state_glyph kind="status" value={:in_progress} />
          """
        end)

      done =
        render(fn assigns ->
          ~H"""
          <StateGlyph.state_glyph kind="status" value="done" />
          """
        end)

      cancelled =
        render(fn assigns ->
          ~H"""
          <StateGlyph.state_glyph kind="status" value="cancelled" />
          """
        end)

      assert backlog =~ ~s(stroke-dasharray="1.6 2.2")
      refute todo =~ "stroke-dasharray"
      refute todo =~ "M7 3.5"
      assert selected =~ ~s(data-value="selected_for_dev")
      refute selected =~ "stroke-dasharray"
      assert progress =~ "M7 3.5a3.5 3.5 0 0 1 0 7z"
      assert done =~ "M4.4 7.2l1.8 1.8"
      assert cancelled =~ "M5 5l4 4"
      assert backlog =~ ~s(aria-hidden="true")
    end

    test "priority set: urgent badge, bars, none dashes, flicker alias" do
      urgent =
        render(fn assigns ->
          ~H"""
          <StateGlyph.priority_glyph priority={:urgent} />
          """
        end)

      high =
        render(fn assigns ->
          ~H"""
          <StateGlyph.state_glyph kind="priority" value="high" />
          """
        end)

      none =
        render(fn assigns ->
          ~H"""
          <StateGlyph.state_glyph kind="priority" value="none" />
          """
        end)

      assert urgent =~ ~s(data-kind="priority")
      assert urgent =~ ~s(data-value="urgent")
      assert urgent =~ "M7 3.6v4.2"
      assert high =~ ~s(opacity="1")
      assert none =~ "M2 7h2.5"
    end

    test "run set: queued dotted, claiming inner dot, running half, verifying check, passed fill, failed x, blocked pause" do
      queued =
        render(fn assigns ->
          ~H"""
          <StateGlyph.run_glyph state={:queued} />
          """
        end)

      claiming =
        render(fn assigns ->
          ~H"""
          <StateGlyph.state_glyph kind="run" value="claiming_env" />
          """
        end)

      running =
        render(fn assigns ->
          ~H"""
          <StateGlyph.run_glyph state="running" />
          """
        end)

      verifying =
        render(fn assigns ->
          ~H"""
          <StateGlyph.state_glyph kind="run" value={:verifying} />
          """
        end)

      passed =
        render(fn assigns ->
          ~H"""
          <StateGlyph.run_glyph state={:passed} />
          """
        end)

      failed =
        render(fn assigns ->
          ~H"""
          <StateGlyph.run_glyph state={:failed} />
          """
        end)

      blocked =
        render(fn assigns ->
          ~H"""
          <StateGlyph.run_glyph state={:blocked} />
          """
        end)

      assert queued =~ ~s(data-kind="run")
      assert queued =~ ~s(data-value="queued")
      assert queued =~ ~s(stroke-dasharray="1.6 2.2")
      assert claiming =~ ~s(r="2.1")
      assert running =~ "M7 3.5a3.5 3.5 0 0 1 0 7z"
      assert verifying =~ "M4.6 7.2l1.7 1.7 3.3-3.5"
      assert passed =~ "M4.4 7.2l1.8 1.8"
      assert failed =~ ~s(r="6.25")
      assert failed =~ "M5 5l4 4"
      assert blocked =~ ~s(x="5" y="4.5")
      assert blocked =~ ~s(x="7.6" y="4.5")
    end

    test "sync set: empty dotted, syncing half, live check, failed x" do
      empty =
        render(fn assigns ->
          ~H"""
          <StateGlyph.sync_glyph state={:empty} />
          """
        end)

      syncing =
        render(fn assigns ->
          ~H"""
          <StateGlyph.state_glyph kind="sync" value="syncing" />
          """
        end)

      live =
        render(fn assigns ->
          ~H"""
          <StateGlyph.sync_glyph state="live" />
          """
        end)

      failed =
        render(fn assigns ->
          ~H"""
          <StateGlyph.state_glyph kind="sync" value={:failed} />
          """
        end)

      unknown =
        render(fn assigns ->
          ~H"""
          <StateGlyph.sync_glyph state={:nope} />
          """
        end)

      assert empty =~ ~s(data-kind="sync")
      assert empty =~ ~s(data-value="empty")
      assert empty =~ ~s(stroke-dasharray="1.6 2.2")
      assert syncing =~ "M7 3.5a3.5 3.5 0 0 1 0 7z"
      assert live =~ "M4.4 7.2l1.8 1.8"
      assert failed =~ ~s(r="6.25")
      assert failed =~ "M5 5l4 4"
      assert unknown =~ ~s(data-value="nope")
      assert unknown =~ ~s(stroke-dasharray="1.6 2.2")
    end

    test "source set: repo brackets, doc fold, ticket hole, upload arrow" do
      repo =
        render(fn assigns ->
          ~H"""
          <StateGlyph.source_glyph source={:repo} />
          """
        end)

      doc =
        render(fn assigns ->
          ~H"""
          <StateGlyph.state_glyph kind="source" value="doc" />
          """
        end)

      ticket =
        render(fn assigns ->
          ~H"""
          <StateGlyph.source_glyph source="ticket_memory" />
          """
        end)

      upload =
        render(fn assigns ->
          ~H"""
          <StateGlyph.state_glyph kind="source" value={:upload} />
          """
        end)

      unknown =
        render(fn assigns ->
          ~H"""
          <StateGlyph.source_glyph source={:slack} />
          """
        end)

      assert repo =~ ~s(data-kind="source")
      assert repo =~ ~s(data-value="repo")
      assert repo =~ "M5 3.5L2.5 7L5 10.5"
      assert doc =~ "M4 2.5h4.5L11.5 5.5V11.5H4V2.5z"
      assert ticket =~ ~s(cx="5" cy="7")
      assert ticket =~ "M8 5.5h2.5"
      assert upload =~ "M7 9.5V3.5"
      assert unknown =~ ~s(data-value="slack")
      assert unknown =~ "M4 2.5h4.5L11.5 5.5V11.5H4V2.5z"
    end
  end

  describe "side_panel/1" do
    test "open panel is visible; closed panel is hidden" do
      open =
        render(fn assigns ->
          ~H"""
          <SidePanel.side_panel id="p1" open aria-label="Project">Hello</SidePanel.side_panel>
          """
        end)

      closed =
        render(fn assigns ->
          ~H"""
          <SidePanel.side_panel id="p2">Hello</SidePanel.side_panel>
          """
        end)

      refute open =~ " hidden"
      assert closed =~ "hidden"
      assert open =~ "Hello"
    end

    test "toggle carries the hook, storage key, and aria-controls" do
      html =
        render(fn assigns ->
          ~H"""
          <SidePanel.side_panel_toggle
            id="tickets-panel-toggle"
            panel_id="tickets-panel"
            panel_key="tickets"
            open
          />
          """
        end)

      assert html =~ ~s(phx-hook="LanternSidePanel")
      assert html =~ ~s(data-panel-key="tickets")
      assert html =~ ~s(aria-pressed="true")
      assert html =~ ~s(aria-controls="tickets-panel")
      assert html =~ ~s(aria-label="Toggle panel")
      assert html =~ "viewBox=\"0 0 16 16\""
    end
  end

  describe "registry" do
    test "the primitives import through use LanternUI" do
      keys = LanternUI.__components__()
      assert keys[:list_row] == ListRow
      assert keys[:inspector] == Inspector
      assert keys[:state_glyph] == StateGlyph
      assert keys[:side_panel] == SidePanel

      html = render(&ImporterFixture.representative/1)
      assert html =~ "lui-list-row"
      assert html =~ "lui-inspector"
      assert html =~ "lui-state-glyph"
      assert html =~ "lui-side-panel"
    end

    test "CSS uses tokens, a visible ring track, and hidden side panels" do
      css = File.read!("assets/css/lantern_ui.css")
      assert css =~ ".lui-list-row"

      assert css =~ ".lui-inspector"
      assert css =~ ".lui-segmented"
      assert css =~ ".lui-state-glyph"
      assert css =~ ~s([data-kind="run"][data-value="verifying"])
      assert css =~ ~s([data-kind="sync"][data-value="live"])
      assert css =~ ~s([data-kind="source"])
      assert css =~ ".lui-progress-ring-track"
      assert css =~ "stroke: var(--lantern-border-strong)"
      assert css =~ ".lui-progress-ring-value"
      assert css =~ "stroke-width: 4"
      assert css =~ ".lui-side-panel[hidden]"
      assert css =~ "var(--lantern-accent-soft)"
      assert css =~ "var(--lantern-surface-hover)"
      refute css =~ ~r/\.lui-list-row[^{]*\{[^}]*#[0-9a-fA-F]{3,8}/
    end
  end
end
