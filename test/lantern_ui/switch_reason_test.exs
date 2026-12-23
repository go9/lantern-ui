defmodule LanternUI.SwitchReasonTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]
  import LanternUI.Components.Switch

  defp described(assigns) do
    html = rendered_to_string(~H|<.switch
  id="s"
  disabled={@disabled}
  disabled_reason={@reason}
  description="Asks for a code."
  errors={@errors}
/>|)
    {html, html |> Floki.parse_fragment!() |> Floki.attribute("input#s", "aria-describedby")}
  end

  test "the switch is described by its reason, next to an error" do
    {html, ids} = described(%{disabled: true, reason: "Only owners.", errors: []})
    assert html =~ ~r|<p id="s-description"[^>]*>\s*Asks for a code. Only owners.\s*</p>|
    assert ids == ["s-description"]
    {_, ids} = described(%{disabled: true, reason: "Only owners.", errors: ["Broken"]})
    assert ids == ["s-description s-error"]
  end

  test "only while disabled, and both can be nil" do
    for {disabled, reason} <- [{false, "No."}, {nil, "No."}, {true, nil}] do
      {html, ids} = described(%{disabled: disabled, reason: reason, errors: []})
      refute html =~ "No."
      assert ids == ["s-description"]
    end
  end
end
