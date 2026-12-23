defmodule LanternUI.TranslateTest do
  # Not async: the config is global.
  use ExUnit.Case

  use LanternUI
  import Phoenix.Component
  import Phoenix.LiveViewTest

  def translate("Close"), do: "Schließen"
  def translate("Actions"), do: "Aktionen"

  test "an app translates the texts of the popups in one place" do
    Application.put_env(:lantern_ui, :translate, {__MODULE__, :translate})
    on_exit(fn -> Application.delete_env(:lantern_ui, :translate) end)
    assigns = %{}

    html =
      rendered_to_string(~H"""
      <.modal id="m">x</.modal>
      <.sheet id="s">x</.sheet>
      <.dropdown id="d">x</.dropdown>
      """)

    assert html |> Floki.parse_fragment!() |> Floki.attribute("button", "aria-label") ==
             ~w(Schließen Schließen Aktionen)
  end
end
