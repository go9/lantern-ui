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

  test "the dismiss button hides its own alert, whatever the id, or does on_close" do
    assigns = %{js: Phoenix.LiveView.JS.push("bye")}
    click = fn rendered -> rendered |> parse() |> Floki.attribute("button", "phx-click") end

    assert [hide] = click.(~H'<Alert.alert id="sync:1.2" closable />')
    assert Jason.decode!(hide) == [["hide", %{"to" => %{"closest" => ".lui-alert"}}]]

    assert click.(~H'<Alert.alert on_close="bye" />') == ["bye"]
    assert click.(~H"<Alert.alert on_close={:bye} />") == ["bye"]
    assert [push] = click.(~H'<Alert.alert on_close={@js} />')
    assert Jason.decode!(push) == [["push", %{"event" => "bye"}]]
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
    css = File.read!("assets/css/lantern_ui.css")
    assert css =~ ~r/\.lui-alert \{[^}]*display: flex;/
    assert css =~ ~r/\.lui-alert-body \{ flex: 1; min-width: 0;[^}]*overflow-wrap: anywhere;/
    assert css =~ ~r/\.lui-alert-close:focus-visible \{ outline:/
  end

  test "text with a link in it stays one line of text, not a column of parts" do
    assigns = %{}

    for html <- [
          ~H|<Alert.alert title="T">Read the <a href="/a">guide</a> first.</Alert.alert>|,
          ~H|<Alert.alert>Read the <a href="/a">guide</a> first.</Alert.alert>|
        ] do
      html = html |> rendered_to_string() |> Floki.parse_fragment!()
      assert [{"div", _, _} = message] = Floki.find(html, ".lui-alert-body > div")
      assert message |> Floki.text() |> String.trim() == "Read the guide first."
    end

    html = ~H|<Alert.alert title="T" />| |> rendered_to_string() |> Floki.parse_fragment!()
    assert Floki.find(html, ".lui-alert-body > div") == []
  end

  test "quiet is a variant for the style sheet, and soft needs none" do
    assigns = %{}
    quiet = ~H|<Alert.alert variant="quiet">Two wait.</Alert.alert>|
    assert rendered_to_string(quiet) =~ ~s(data-variant="quiet")
    refute rendered_to_string(~H|<Alert.alert>Two wait.</Alert.alert>|) =~ "data-variant"
  end
end
