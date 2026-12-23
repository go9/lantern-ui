defmodule LanternUI.AlertDialogTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  alias LanternUI.ARIAConformance
  alias LanternUI.Components.AlertDialog

  defp render(fun, assigns \\ %{}) do
    fun.(Map.put(assigns, :__changed__, nil)) |> rendered_to_string()
  end

  defp dialog_html do
    render(fn assigns ->
      ~H"""
      <AlertDialog.alert_dialog id="delete-project">
        <:title>Delete this project?</:title>
        <:description>This action cannot be undone.</:description>
        <:cancel><button phx-click="cancel-delete">Keep project</button></:cancel>
        <:action><button phx-click="confirm-delete">Delete project</button></:action>
      </AlertDialog.alert_dialog>
      """
    end)
  end

  test "anatomy nodes carry Zag's ids so a LiveView morph keeps them (flicker #3453)" do
    html = dialog_html()

    for part <- ~w(backdrop positioner content) do
      assert html =~ ~s(id="dialog:delete-project:#{part}")
    end
  end

  test "renders required anatomy in safe, stable order on the shared modal hook" do
    html = dialog_html()
    document = Floki.parse_fragment!(html)

    assert html =~ ~s(phx-hook="LanternModal")
    assert html =~ ~s(data-zag)
    assert html =~ ~s(role="alertdialog")
    assert html =~ ~s(data-scope="dialog" data-part="content")
    refute html =~ "data-close-on-outside"
    refute html =~ "data-prevent-closing"
    refute html =~ ~s(data-part="close-trigger")
    assert [focus] = Floki.attribute(document, "#delete-project", "data-initial-focus")
    # `:is` is for the browser: the JS tests follow it to the button.
    assert focus == ".lui-alert-dialog-cancel :is(a, button)"

    assert document |> Floki.find(".lui-alert-dialog-cancel button") |> Floki.text() ==
             "Keep project"

    assert Floki.find(document, ".lui-modal-title") |> Floki.text() =~
             "Delete this project?"

    assert Floki.find(document, ".lui-alert-dialog-description") |> Floki.text() =~
             "This action cannot be undone."

    assert Floki.find(document, ".lui-alert-dialog-actions button")
           |> Enum.map(&Floki.text/1) == ["Keep project", "Delete project"]

    assert html =~ ~s(phx-click="cancel-delete")
    assert html =~ ~s(phx-click="confirm-delete")
  end

  test "renders resolvable alertdialog title and description relationships" do
    html = dialog_html()
    document = Floki.parse_fragment!(html)
    [panel] = Floki.find(document, ~s([role="alertdialog"]))

    assert Floki.attribute(panel, "aria-modal") == ["true"]
    assert Floki.attribute(panel, "aria-labelledby") == ["delete-project-title"]
    assert Floki.attribute(panel, "aria-describedby") == ["delete-project-description"]
    assert Floki.find(document, "#delete-project-title") != []
    assert Floki.find(document, "#delete-project-description") != []
    assert ARIAConformance.audit(html) == []
  end

  test "open, on_close, class and the rest" do
    for open <- [true, false] do
      document =
        render(
          fn assigns ->
            ~H"""
            <AlertDialog.alert_dialog
              id="a"
              open={@open}
              on_close={Phoenix.LiveView.JS.push("closed")}
              class="wide"
              data-x="1"
            >
              <:title>T</:title>
              <:description>D</:description>
              <:cancel>C</:cancel>
              <:action>A</:action>
            </AlertDialog.alert_dialog>
            """
          end,
          %{open: open}
        )
        |> Floki.parse_fragment!()

      assert Floki.attribute(document, "#a", "hidden") == [] == open
      assert Floki.attribute(document, "#a", "data-open") != [] == open
      assert Floki.attribute(document, "#a", "data-x") == ["1"]
      assert document |> Floki.attribute("#a", "data-on-close") |> hd() =~ "closed"

      assert Floki.attribute(document, "[role=alertdialog]", "class") ==
               ["lui-modal-panel lui-alert-dialog wide"]
    end
  end

  test "all four semantic slots are declared required" do
    required_slots =
      AlertDialog.__components__()
      |> get_in([:alert_dialog, :slots])
      |> Enum.filter(& &1.required)
      |> Enum.map(& &1.name)
      |> Enum.sort()

    assert required_slots == Enum.sort([:title, :description, :cancel, :action])
  end

  test "CSS uses theme and density tokens and includes a narrow layout" do
    css = File.read!(Path.join(:code.priv_dir(:lantern_ui), "static/lantern_ui.css"))

    assert css =~ ".lui-alert-dialog"
    assert css =~ "color: var(--lantern-fg)"
    assert css =~ "color: var(--lantern-fg-muted)"
    assert css =~ "gap: var(--lantern-gap"
    assert css =~ "@media (max-width: 480px)"
  end

  describe "confirm" do
    defp confirm_dialog(assigns) do
      render(
        fn assigns ->
          ~H"""
          <AlertDialog.alert_dialog id="d" confirm={@confirm} on_confirm={@on_confirm} error={@error}>
            <:title>Delete?</:title>
            <:description>Gone.</:description>
            <:cancel><button>Keep</button></:cancel>
            <:action><button>Delete</button></:action>
          </AlertDialog.alert_dialog>
          """
        end,
        assigns
      )
      |> Floki.parse_fragment!()
    end

    test "asks for the name in a form that holds no button, and says what went wrong" do
      doc = confirm_dialog(%{confirm: "Website", on_confirm: "delete", error: "Try again."})
      assert Floki.attribute(doc, "form", "phx-submit") == ["delete"]
      assert Floki.attribute(doc, "form input", "name") == ["confirm"]

      assert Floki.find(doc, "label[for=d-confirm]") |> Floki.text() =~
               "Type “Website” to confirm"

      assert Floki.attribute(doc, "form input", "aria-describedby") == ["d-confirm-error"]
      assert Floki.find(doc, "#d-confirm-error") |> Floki.text() =~ "Try again."
      assert Floki.find(doc, "form button") == []
      assert Floki.attribute(doc, "#d", "data-initial-focus") == ["input"]
      assert Floki.attribute(doc, "#d-answer", "phx-hook") == ["LanternConfirm"]
    end

    test "without an event it says so, instead of loading the page again" do
      assert_raise ArgumentError, ~r/on_confirm/, fn ->
        confirm_dialog(%{confirm: "Website", on_confirm: nil, error: nil})
      end
    end

    test "without one there is no form, also with nil" do
      doc = confirm_dialog(%{confirm: nil, on_confirm: nil, error: nil})
      assert Floki.find(doc, "form") == []
      assert Floki.attribute(doc, "#d-answer", "phx-hook") == []
    end
  end
end
