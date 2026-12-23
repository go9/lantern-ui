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

  test "legacy info alert keeps its default role and does not opt in to tone slots" do
    html =
      render_alert(%{
        id: "legacy-info",
        color: "info",
        title: "Saved",
        tone_slots: false,
        role: "alert"
      })

    [alert] = Floki.parse_fragment!(html) |> Floki.find("#legacy-info")
    assert Floki.attribute(alert, "data-color") == ["info"]
    assert Floki.attribute(alert, "data-tone") == ["info"]
    assert Floki.attribute(alert, "data-tone-slots") == []
    assert Floki.attribute(alert, "role") == ["alert"]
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

    [open] = parse(~H'<Alert.alert id="a" hide_close={false} />') |> Floki.find("button")
    assert Floki.attribute(open, "aria-label") == ["Close"]
    assert open |> Floki.attribute("phx-click") |> hd() =~ "#a"

    [server] =
      parse(~H'<Alert.alert on_close="dismiss" dismiss_label={nil} />') |> Floki.find("button")

    assert Floki.attribute(server, "phx-click") == ["dismiss"]
    assert Floki.attribute(server, "aria-label") == ["Close"]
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
