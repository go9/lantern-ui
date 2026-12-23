defmodule LanternUI.SheetTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  alias LanternUI.Components.Sheet

  defp render(fun, assigns \\ %{}) do
    fun.(Map.put(assigns, :__changed__, nil)) |> rendered_to_string()
  end

  test "anatomy nodes carry Zag's ids so a LiveView morph keeps them (flicker #3453)" do
    html =
      render(fn assigns ->
        ~H"""
        <Sheet.sheet id="edit" title="Edit theme">BODY</Sheet.sheet>
        """
      end)

    for part <- ~w(backdrop positioner content close) do
      assert html =~ ~s(id="dialog:edit:#{part}")
    end
  end

  test "renders hook, placement, dialog wiring, header/body/footer" do
    html =
      render(fn assigns ->
        ~H"""
        <Sheet.sheet id="edit" placement="right" title="Edit theme">
          BODY
          <:footer>FOOT</:footer>
        </Sheet.sheet>
        """
      end)

    assert html =~ ~s(id="edit")
    assert html =~ ~s(class="lui-sheet")
    assert html =~ ~s(phx-hook="LanternSheet")
    assert html =~ ~s(data-zag)
    assert html =~ ~s(data-placement="right")
    assert html =~ "data-close-on-outside"
    assert html =~ ~s(data-scope="dialog" data-part="backdrop")
    assert html =~ ~s(data-scope="dialog" data-part="positioner")
    assert html =~ ~s(data-scope="dialog" data-part="content")
    assert html =~ ~s(role="dialog")
    assert html =~ ~s(aria-modal="true")
    assert html =~ "Edit theme"
    assert html =~ "BODY"
    assert html =~ "FOOT"

    document = Floki.parse_fragment!(html)
    assert Floki.attribute(document, "#edit", "hidden") != []
    assert Floki.attribute(document, "#edit", "data-open") == []
    assert Floki.attribute(document, "[role=dialog]", "aria-label") == ["Edit theme"]
    assert Floki.attribute(document, "button[data-part=close-trigger]", "aria-label") == ["Close"]
  end

  test "open renders visible; prevent_closing drops the close button + dismissals" do
    html =
      render(fn assigns ->
        ~H"""
        <Sheet.sheet id="s" title="T" open prevent_closing>X</Sheet.sheet>
        """
      end)

    document = Floki.parse_fragment!(html)
    assert Floki.attribute(document, "#s", "hidden") == []
    assert Floki.attribute(document, "#s", "data-open") != []
    assert Floki.attribute(document, "#s", "data-prevent-closing") != []
    assert Floki.find(document, "[data-part=close-trigger]") == []
  end

  test "placement, and a title without the close button" do
    html =
      render(fn assigns ->
        ~H"""
        <Sheet.sheet id="s" placement="left" title="Edit" hide_close_button>X</Sheet.sheet>
        """
      end)

    document = Floki.parse_fragment!(html)
    assert Floki.attribute(document, "#s", "data-placement") == ["left"]
    assert document |> Floki.find("header > h2") |> Floki.text() == "Edit"
    assert Floki.find(document, "[data-part=close-trigger]") == []
  end

  test "the close button and closing with a click outside can be taken away" do
    html =
      render(fn assigns ->
        ~H"""
        <Sheet.sheet id="s" hide_close_button close_on_outside_click={false} class="wide" data-x="1">
          X
        </Sheet.sheet>
        """
      end)

    document = Floki.parse_fragment!(html)
    assert Floki.find(document, "header, [data-part=close-trigger]") == []
    assert Floki.attribute(document, "#s", "data-close-on-outside") == []
    assert Floki.attribute(document, "#s", "data-prevent-closing") == []
    assert Floki.attribute(document, "#s", "data-x") == ["1"]
    assert Floki.attribute(document, "[role=dialog]", "class") == ["lui-sheet-panel wide"]
  end

  test "modal={false} leaves the page in use, and nil is the default" do
    for {modal, blocks?} <- [{true, true}, {nil, true}, {false, false}] do
      document =
        render(
          fn assigns ->
            ~H"""
            <Sheet.sheet id="s" title="T" modal={@modal}>X</Sheet.sheet>
            """
          end,
          %{modal: modal}
        )
        |> Floki.parse_fragment!()

      assert Floki.find(document, ".lui-sheet-backdrop") != [] == blocks?
      assert Floki.attribute(document, "[role=dialog]", "aria-modal") != [] == blocks?
      assert Floki.attribute(document, "#s", "data-close-on-outside") != [] == blocks?
      assert Floki.attribute(document, "#s", "data-modal") == [] == blocks?
    end
  end

  test "controlled and on_change still work, with a warning" do
    for attr <- [:controlled, :on_change],
        do: :persistent_term.erase({LanternUI.Deprecated, {:sheet, attr}})

    log =
      ExUnit.CaptureLog.capture_log(fn ->
        for open <- [true, false, nil] do
          document =
            render(
              fn assigns ->
                ~H"""
                <Sheet.sheet id="s" controlled open={@open} on_change="toggled">X</Sheet.sheet>
                """
              end,
              %{open: open}
            )
            |> Floki.parse_fragment!()

          assert Floki.attribute(document, "#s", "data-open") != [] == (open == true)
          assert Floki.attribute(document, "#s", "data-on-change") == ["toggled"]
        end
      end)

    assert log =~ "sheet/1 controlled is deprecated"
    assert log =~ "sheet/1 on_change is deprecated"
  end

  test "on_close renders a JS command marker and nil on_close renders nothing" do
    with_close =
      render(fn assigns ->
        ~H"""
        <Sheet.sheet id="s" on_close={Phoenix.LiveView.JS.push("close_settings")}>X</Sheet.sheet>
        """
      end)

    without_close =
      render(fn assigns ->
        ~H"""
        <Sheet.sheet id="s">X</Sheet.sheet>
        """
      end)

    assert with_close =~ ~s(data-on-close=)
    refute without_close =~ ~s(data-on-close=)
  end

  test "custom header slot replaces the title" do
    html =
      render(fn assigns ->
        ~H"""
        <Sheet.sheet id="s" title="ignored">
          <:header>CUSTOM</:header>
          B
        </Sheet.sheet>
        """
      end)

    assert html =~ "CUSTOM"
    refute html =~ "lui-sheet-title"
  end

  test "left/right sheet panels size against the containing block, not the viewport" do
    css = File.read!("priv/static/lantern_ui.css")

    assert css =~
             ~r/\.lui-sheet\[data-placement="right"\] \.lui-sheet-panel \{[^}]*width: min\(28rem, 85%\);/

    assert css =~
             ~r/\.lui-sheet\[data-placement="left"\] \.lui-sheet-panel \{[^}]*width: min\(28rem, 85%\);/

    refute css =~ ~r/width: min\(28rem, 100vw\)/
  end

  test "role and names go to the panel, other attributes around it" do
    html =
      render(fn assigns ->
        ~H"""
        <Sheet.sheet id="s" title="Order" aria-label="Order 12" aria-describedby="help" data-x="1">
          x
        </Sheet.sheet>
        """
      end)

    doc = Floki.parse_fragment!(html)
    assert Floki.attribute(doc, "[role=dialog]", "aria-label") == ["Order 12"]
    assert Floki.attribute(doc, "[role=dialog]", "aria-describedby") == ["help"]
    assert Floki.attribute(doc, "#s", "data-x") == ["1"]

    for name <- ~w(aria-label aria-describedby),
        do: assert(Floki.attribute(doc, "#s", name) == [])
  end
end
