defmodule LanternUI.ModalTest do
  use ExUnit.Case, async: true

  use Phoenix.Component
  import ExUnit.CaptureLog
  import LanternUI.Components.Modal
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]
  alias Phoenix.LiveView.JS

  defp parse(rendered), do: rendered |> rendered_to_string() |> Floki.parse_fragment!()
  defp root(doc, name), do: Floki.attribute(doc, "#m", name)
  defp panel(doc, name), do: Floki.attribute(doc, "[data-part=content]", name)

  test "is a closed, dismissible window with a close button by default" do
    assigns = %{}
    doc = parse(~H|<.modal id="m">Hello</.modal>|)

    assert root(doc, "phx-hook") == ["LanternModal"]
    assert root(doc, "hidden") != []
    assert root(doc, "data-open") == []
    assert root(doc, "data-close-on-outside") != []
    assert root(doc, "data-placement") == ["center"]
    assert panel(doc, "role") == ["dialog"]
    assert panel(doc, "aria-modal") == ["true"]
    assert Floki.attribute(doc, "button[data-part=close-trigger]", "aria-label") == ["Close"]
    assert Floki.text(doc) =~ "Hello"
  end

  # LiveView would replace nodes without the ids Zag gives them, and lose their state.
  test "the parts have the ids Zag uses" do
    assigns = %{}
    doc = parse(~H|<.modal id="m">Hello</.modal>|)

    for part <- ~w(backdrop positioner content) do
      assert Floki.attribute(doc, "[data-part=#{part}]", "id") == ["dialog:m:#{part}"]
    end
  end

  test "open shows it" do
    for open <- [true, false] do
      assigns = %{open: open}
      doc = parse(~H|<.modal id="m" open={@open}>Hello</.modal>|)
      assert root(doc, "hidden") == [] == open
      assert root(doc, "data-open") != [] == open
    end
  end

  test "the title is the heading and the name" do
    assigns = %{}
    doc = parse(~H|<.modal id="m" title="Rename">Hello</.modal>|)
    [id] = panel(doc, "aria-labelledby")
    assert doc |> Floki.find(~s(h2[id="#{id}"])) |> Floki.text() == "Rename"
  end

  test "role and names go to the window, other attributes around it" do
    assigns = %{}

    doc =
      parse(~H"""
      <.modal
        id="m"
        class="wide"
        role="alertdialog"
        aria-label="Rename"
        aria-labelledby="own"
        aria-describedby="help"
        data-x="1"
      >
        Hello
      </.modal>
      """)

    for {name, value} <- [
          {"role", "alertdialog"},
          {"aria-label", "Rename"},
          {"aria-labelledby", "own"},
          {"aria-describedby", "help"}
        ] do
      assert panel(doc, name) == [value]
      assert root(doc, name) == []
    end

    assert root(doc, "data-x") == ["1"]
    assert panel(doc, "class") == ["lui-modal-panel wide"]
  end

  test "the ways to close it can be taken away" do
    assigns = %{}
    close = "[data-part=close-trigger]"

    doc = parse(~H|<.modal id="m" prevent_closing>Hello</.modal>|)
    assert root(doc, "data-prevent-closing") != []
    assert Floki.find(doc, close) == []

    doc = parse(~H|<.modal id="m" hide_close_button>Hello</.modal>|)
    assert root(doc, "data-prevent-closing") == []
    assert Floki.find(doc, close) == []

    doc = parse(~H|<.modal id="m" close_on_outside_click={false}>Hello</.modal>|)
    assert root(doc, "data-close-on-outside") == []
    assert [_] = Floki.find(doc, close)
  end

  test "placement and on_close reach the hook" do
    assigns = %{}
    doc = parse(~H|<.modal id="m" placement="top" on_close={JS.push("closed")}>Hello</.modal>|)
    assert root(doc, "data-placement") == ["top"]
    assert [command] = root(doc, "data-on-close")
    assert command =~ "closed"
  end

  test "the old names for the name still work, with a warning" do
    for attr <- [:aria_label, :aria_labelledby],
        do: :persistent_term.erase({LanternUI.Deprecated, {:modal, attr}})

    log =
      capture_log(fn ->
        assigns = %{}
        doc = parse(~H|<.modal id="m" aria_label="Rename" aria_labelledby="own">Hello</.modal>|)
        assert panel(doc, "aria-label") == ["Rename"]
        assert panel(doc, "aria-labelledby") == ["own"]
      end)

    assert log =~ "modal/1 aria_label is deprecated"
    assert log =~ "use aria-labelledby instead"
  end

  test "open_dialog and close_dialog send the hook its events" do
    assert inspect(LanternUI.open_dialog("m").ops) =~ "lantern:dialog:open"
    assert inspect(LanternUI.close_dialog("m").ops) =~ "lantern:dialog:close"
  end

  test "hidden wins over the display of the component" do
    css = File.read!(Path.join(:code.priv_dir(:lantern_ui), "static/lantern_ui.css"))
    assert css =~ ".lui-modal[hidden], .lui-sheet[hidden] { display: none; }"
  end
end
