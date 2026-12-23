defmodule LanternUI.AlertTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  alias LanternUI.Components.Alert

  defp render_alert(assigns) do
    assigns = Map.put(assigns, :__changed__, nil)

    ~H"""
    <Alert.alert
      id={@id}
      color={@color}
      title={@title}
      tone_slots={@tone_slots}
      role={@role}
    />
    """
    |> rendered_to_string()
  end

  test "only danger interrupts a screen reader, unless the caller says otherwise" do
    attribute = fn color, role, name ->
      %{id: "a", color: color, title: "T", tone_slots: false, role: role}
      |> render_alert()
      |> Floki.parse_fragment!()
      |> Floki.attribute(name)
    end

    assert attribute.("danger", nil, "role") == ["alert"]

    for color <- ["neutral", "info", "success", "warning", "promo", nil],
        do: assert(attribute.(color, nil, "role") == ["status"])

    assert attribute.("info", "alert", "role") == ["alert"]
    assert attribute.("danger", "status", "role") == ["status"]
    assert attribute.("info", nil, "data-color") == ["info"]
    assert attribute.("info", nil, "data-tone-slots") == []
  end

  test "semantic tone slots and custom announcement role are explicit opt-ins" do
    html =
      render_alert(%{
        id: "status",
        color: "promo",
        title: "Update",
        tone_slots: true,
        role: "status"
      })

    [alert] = Floki.parse_fragment!(html) |> Floki.find("#status")
    assert Floki.attribute(alert, "data-tone-slots") == ["data-tone-slots"]
    assert Floki.attribute(alert, "role") == ["status"]
    assert Floki.find(alert, ".lui-alert-icon svg") != []
  end

  defp parse(rendered), do: rendered |> rendered_to_string() |> Floki.parse_fragment!()

  test "the dismiss button is opt-in, or implied by on_close" do
    assigns = %{}
    assert parse(~H'<Alert.alert title="A" />') |> Floki.find("button") == []

    [open] = parse(~H'<Alert.alert id="a" closable on_close={false} />') |> Floki.find("button")
    assert Floki.attribute(open, "aria-label") == ["Close"]

    [server] =
      parse(~H'<Alert.alert on_close="dismiss" dismiss_label={nil} />') |> Floki.find("button")

    assert Floki.attribute(server, "aria-label") == ["Close"]
  end

  test "dismissing moves the focus to what comes next, then hides the alert or does on_close" do
    assigns = %{js: Phoenix.LiveView.JS.push("bye")}

    ops = fn rendered ->
      [click] = rendered |> parse() |> Floki.attribute("button", "phx-click")
      Jason.decode!(click)
    end

    focus = [["focus", %{"to" => "#a + *"}], ["focus_first", %{"to" => "#a + *"}]]

    assert ops.(~H'<Alert.alert id="a" closable />') == focus ++ [["hide", %{"to" => "#a"}]]

    assert ops.(~H'<Alert.alert id="a" on_close="bye" />') ==
             focus ++ [["push", %{"event" => "bye"}]]

    assert ops.(~H'<Alert.alert id="a" on_close={@js} />') ==
             focus ++ [["push", %{"event" => "bye"}]]
  end

  test "hide_close={false} still shows the button, and says to use closable" do
    :persistent_term.erase({LanternUI.Deprecated, :alert_hide_close})
    assigns = %{}

    log =
      ExUnit.CaptureLog.capture_log(fn ->
        assert [_] = parse(~H'<Alert.alert hide_close={false} />') |> Floki.find("button")
        assert [] = parse(~H'<Alert.alert hide_close />') |> Floki.find("button")
      end)

    assert log =~ "use closable"
  end

  test "the color picks the icon" do
    icon = fn color ->
      assigns = %{color: color}
      parse(~H"<Alert.alert color={@color} />") |> Floki.find(".lui-alert-icon path")
    end

    assert icon.("success") != icon.("info")
    assert icon.("danger") != icon.("info")
    assert icon.("warning") == icon.("danger")
  end

  test "the body takes the free width, with or without an icon" do
    css = File.read!("priv/static/lantern_ui.css")
    assert css =~ ~r/\.lui-alert \{[^}]*display: flex;/
    assert css =~ ~r/\.lui-alert-body \{ flex: 1; min-width: 0;[^}]*overflow-wrap: anywhere;/
    assert css =~ ~r/\.lui-alert-close:focus-visible \{ outline:/
  end
end
