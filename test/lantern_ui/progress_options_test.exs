defmodule LanternUI.ProgressOptionsTest do
  use ExUnit.Case, async: true
  use Phoenix.Component
  use LanternUI

  import Phoenix.LiveViewTest

  alias LanternUI.ARIAConformance

  defp progress_html(assigns) do
    ~H"""
    <.progress
      shape={assigns[:shape] || "bar"}
      value={assigns[:value]}
      max={assigns[:max]}
      indeterminate={assigns[:indeterminate]}
      size={assigns[:size] || "md"}
      color={assigns[:color]}
      shimmer={assigns[:shimmer]}
      label={assigns[:label]}
      class={assigns[:class]}
      data-x="1"
    />
    """
  end

  defp doc(extra), do: render_component(&progress_html/1, extra) |> Floki.parse_fragment!()
  defp root(doc, name), do: doc |> Floki.find("[data-x]") |> Floki.attribute(name)
  defp width(doc), do: doc |> Floki.find(".lui-progress-fill") |> Floki.attribute("style")

  test "a value fills the bar and is read out" do
    doc = doc(value: 40, label: "Import", class: "mine", size: "lg", color: "success")
    assert root(doc, "class") == ["lui-progress mine"]
    assert root(doc, "role") == ["progressbar"]
    assert root(doc, "aria-label") == ["Import"]
    assert root(doc, "aria-valuenow") == ["40"]
    assert root(doc, "aria-valuemin") == ["0"]
    assert root(doc, "aria-valuemax") == ["100"]
    assert root(doc, "data-size") == ["lg"]
    assert root(doc, "data-color") == ["success"]
    assert root(doc, "data-state") == ["determinate"]
    assert root(doc, "data-shimmer") == []
    assert width(doc) == ["width: 40%"]
  end

  test "max counts on the bar too, and the value stays between 0 and max" do
    doc = doc(value: 7, max: 19)
    assert root(doc, "aria-valuemax") == ["19"]
    assert width(doc) == ["width: 36%"]
    assert root(doc(value: 150), "aria-valuenow") == ["100"]
    assert width(doc(value: -5)) == ["width: 0%"]
    assert width(doc(value: 5, max: 0)) == ["width: 0%"]
  end

  test "a value may have a fraction, and only a finished bar is full" do
    doc = doc(value: 33.5)
    assert root(doc, "aria-valuenow") == ["33.5"]
    assert width(doc) == ["width: 33%"]
    assert width(doc(value: 0.4, max: 0.5)) == ["width: 80%"]
    assert width(doc(value: 999, max: 1000)) == ["width: 99%"]
    assert width(doc(value: 1.5, max: 1.5)) == ["width: 100%"]
    assert root(doc(shape: "ring", value: 1.5, max: 3, label: "Used"), "aria-valuenow") == ["1.5"]
  end

  test "without a value, or when told to, the bar moves and claims no amount" do
    for extra <- [[], [value: 50, indeterminate: true]] do
      doc = doc(extra ++ [shimmer: true])
      assert root(doc, "data-state") == ["indeterminate"]
      assert root(doc, "aria-valuenow") == []
      assert root(doc, "data-shimmer") == []
      assert width(doc) == [""]
      assert root(doc, "aria-label") == ["Progress"]
    end

    assert root(doc(value: 5, shimmer: true), "data-shimmer") == ["true"]
  end

  test "a ring with a label is a progressbar; without one it is decoration" do
    doc = doc(shape: "ring", value: 7, max: 19, label: "Tests", color: "info", size: "sm")
    assert root(doc, "class") == ["lui-progress-ring"]
    assert root(doc, "role") == ["progressbar"]
    assert root(doc, "aria-label") == ["Tests"]
    assert root(doc, "aria-valuenow") == ["7"]
    assert root(doc, "aria-valuemax") == ["19"]
    assert root(doc, "data-color") == ["info"]
    assert root(doc, "data-size") == ["sm"]

    [dash] = doc |> Floki.find(".lui-progress-ring-value") |> Floki.attribute("stroke-dasharray")
    [filled, all] = dash |> String.split() |> Enum.map(&String.to_float/1)
    assert_in_delta filled / all, 7 / 19, 0.001

    plain = doc(shape: "ring")
    assert root(plain, "aria-hidden") == ["true"]
    assert root(plain, "role") == []
    assert root(plain, "aria-valuenow") == []
  end

  test "a ring with only text beside it still has a name" do
    assigns = %{}

    html =
      rendered_to_string(~H|<.progress shape="ring" value={1} max={4}>1/4</.progress>|)

    assert html =~ ~s(aria-label="Progress")
    assert ARIAConformance.audit(html, []) == []
  end

  describe "parts" do
    defp steps(size, legend) do
      assigns = %{size: size, legend: legend}

      rendered_to_string(~H"""
      <.progress label="Step 2 of 4" size={@size} legend={@legend}>
        <:part label="Build" value={1} color="success" value_text="done" />
        <:part label="No tests" value={1} hollow value_text="skipped" />
        <:part label="Approve" value={1} color="primary" value_text="waits" />
        <:part label="Ship" value={1} done={0} />
      </.progress>
      """)
      |> Floki.parse_fragment!()
    end

    test "a hollow part is an outline: it takes its place, and nothing in it is filled" do
      doc = steps("sm", "below")
      assert [_] = Floki.find(doc, "li[data-hollow]")
      assert Floki.find(doc, "li[data-hollow] .lui-progress-bar i") == []
      refute Floki.find(doc, "li[data-hollow][data-started]") != []
      assert [_, _] = Floki.find(doc, ".lui-progress-bar i[style^='width: 100']")
      assert Floki.attribute(doc, "li", "style") |> Enum.uniq() == ["width: 25.0%"]
      assert [_] = steps("sm", "list") |> Floki.find(".lui-progress > [data-hollow]")
    end

    test "value_text takes the place of the numbers" do
      text = fn legend -> steps("sm", legend) |> Floki.text() |> String.replace(~r/\s+/, " ") end
      assert text.("below") =~ "No tests, skipped"
      assert text.("none") =~ "skipped"
      refute text.("none") =~ "Build 1"
      assert text.("list") =~ "Build done"
    end

    test "xs is one picture with a mark for each part" do
      doc = steps("xs", "none")
      assert [{"span", _, marks}] = doc
      assert Floki.attribute(doc, "role") == ["img"]
      assert Floki.attribute(doc, "aria-label") == ["Step 2 of 4"]
      assert length(marks) == 4
      assert Floki.attribute(doc, "i[data-started]", "data-color") == ["success", "primary"]
      assert [_] = Floki.find(doc, "i[data-hollow]")
      assert Floki.text(doc) =~ ~r/^\s*$/
    end
  end
end
