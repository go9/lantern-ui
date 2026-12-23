defmodule LanternUI.SettingEventTest do
  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest

  defmodule Store do
    def save(settings, "city", ""), do: if(settings, do: {:error, "Not empty."})
    def save(settings, name, value), do: {:ok, Map.put(settings, name, value)}
  end

  defmodule Live do
    use Phoenix.LiveView
    use LanternUI
    alias LanternUI.SettingEventTest.Store, as: Settings

    def mount(_params, _session, socket),
      do: {:ok, assign(socket, settings: %{"city" => "Rome"}, saved: nil, errors: %{})}

    # The handler from the docs of `setting/1`, word for word.
    @external_resource "lib/lantern_ui/components/settings.ex"
    source = File.read!("lib/lantern_ui/components/settings.ex")
    [handler] = Regex.run(~r/ {6}def handle_event\("save-setting".*?\n {6}end\n/s, source)
    Code.eval_string(handler, [], __ENV__)

    def render(assigns) do
      ~H"""
      <.setting
        for="city"
        label="City"
        on_change="save-setting"
        saved={@saved == "city"}
        error={@errors["city"]}
      >
        <.input id="city" name="city" value={@settings["city"]} phx-debounce="blur" />
      </.setting>
      <output>{@settings["city"]}</output>
      """
    end
  end

  @endpoint LanternUI.TestEndpoint
  @moduletag :capture_log

  test "the documented handler takes a change, Enter in the field, and a refusal" do
    {:ok, view, _html} = live_isolated(Phoenix.ConnTest.build_conn(), Live)
    form = element(view, "#city-setting")

    assert render_change(form, %{"_target" => ["city"], "city" => "Oslo"}) =~ "Oslo</output>"
    html = render_submit(form, %{"city" => "Lima"})
    assert html =~ "Lima</output>"
    assert html =~ "Saved"
    html = render_submit(form, %{"city" => ""})
    assert html =~ "Not empty."
    assert html =~ "Lima</output>"
  end
end
