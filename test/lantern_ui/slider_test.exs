defmodule LanternUI.SliderTest do
  use ExUnit.Case, async: true

  use Phoenix.Component
  import Phoenix.LiveViewTest, only: [render_component: 2]

  alias LanternUI.ARIAConformance
  alias LanternUI.Components.Slider

  defp render(attrs), do: render_component(&Slider.slider/1, attrs)
  defp parse(attrs), do: attrs |> render() |> Floki.parse_fragment!()

  defp range(doc, name), do: doc |> Floki.attribute("input[type=range]", name) |> List.first()
  defp posted(doc, name), do: doc |> Floki.attribute("input[type=hidden]", name) |> List.first()

  test "the value is clamped, shown, and in both inputs" do
    for {attrs, value} <- [
          {%{value: "40"}, "40"},
          {%{value: 0.5, max: 1}, "0.5"},
          {%{value: 500}, "100"},
          {%{value: -5}, "0"},
          {%{value: "x", min: 20}, "20"},
          {%{value: nil, min: nil, max: nil}, "0"}
        ] do
      doc = parse(Map.merge(%{name: "v", label: "V"}, attrs))
      assert range(doc, "value") == value
      assert posted(doc, "value") == value
      assert doc |> Floki.find(".lui-slider-value") |> Floki.text() == value
    end
  end

  test "one input posts and the other takes the keys and the pointer" do
    doc = parse(%{id: "vol", name: "volume", value: 40, step: 5, rest: %{form: "f"}})
    assert Floki.attribute(doc, "[name]", "name") == ["volume"]
    assert posted(doc, "name") == "volume"
    assert posted(doc, "form") == "f"
    assert range(doc, "id") == "vol"
    assert {range(doc, "min"), range(doc, "max"), range(doc, "step")} == {"0", "100", "5"}
    assert Floki.attribute(doc, "[phx-hook=LanternSlider]", "id") == ["vol-slider"]
  end

  test "the filled part follows the value, also when min is max" do
    assert range(parse(%{value: 50, max: 200}), "style") == "--lui-slider-pct: 25.0%"
    assert range(parse(%{min: 5, max: 5}), "style") == "--lui-slider-pct: 0%"
  end

  test "the label names it, else aria-label, else the name" do
    doc = parse(%{id: "v", name: "v", label: "Volume"})
    assert Floki.attribute(doc, "label", "for") == ["v"]
    assert range(doc, "aria-label") == nil

    assert range(parse(%{name: "v", rest: %{"aria-label": "Volume"}}), "aria-label") == "Volume"
    assert range(parse(%{name: "v"}), "aria-label") == "v"
  end

  test "value_text is shown and read out" do
    doc = parse(%{name: "v", value: 40, label: "V", value_text: "{value}%"})
    assert range(doc, "aria-valuetext") == "40%"
    assert doc |> Floki.find(".lui-slider-value") |> Floki.text() == "40%"
    assert range(parse(%{name: "v", value: 40}), "aria-valuetext") == nil
  end

  test "disabled stops both inputs" do
    assert length(Floki.attribute(parse(%{name: "v", disabled: true}), "input", "disabled")) == 2
  end

  test "a field gives the id, the name, the value and the errors" do
    form =
      to_form(%{"volume" => "60"}, as: :s, errors: [volume: {"too loud", []}], action: :validate)

    doc = parse(%{field: form[:volume], description: "D"})
    assert {range(doc, "id"), posted(doc, "name")} == {"s_volume", "s[volume]"}
    assert range(doc, "value") == "60"
    assert range(doc, "aria-invalid") == "true"
    assert range(doc, "aria-describedby") == "s_volume-description s_volume-error"
    assert doc |> Floki.find("#s_volume-error") |> Floki.text() =~ "too loud"
  end

  test "passes the ARIA check, and takes a class" do
    html = render(%{name: "v", value: 40, label: "V", value_text: "{value}%", class: "mt-2"})
    assert ARIAConformance.audit(html) == []
    assert html =~ ~s(class="lui-field mt-2")
  end
end
