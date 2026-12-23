defmodule LanternUI.ToggleGroupTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]
  import LanternUI.Components.Checkbox
  import LanternUI.Components.ToggleGroup

  defp parse(rendered), do: rendered |> rendered_to_string() |> Floki.parse_fragment!()
  defp attribute(doc, selector, name), do: Floki.attribute(doc, selector, name)

  test "sends a list, with an empty string for when nothing is on" do
    assigns = %{form: to_form(%{"days" => ["", "mon"]}, as: :shop)}

    doc =
      parse(~H"""
      <.toggle_group field={@form[:days]} label="Open on">
        <:toggle value={:mon}>Mon</:toggle>
        <:toggle value="tue">Tue</:toggle>
        <:toggle value="sun" disabled>Sun</:toggle>
      </.toggle_group>
      """)

    assert attribute(doc, "input", "name") |> Enum.uniq() == ["shop[days][]"]
    assert attribute(doc, "input", "value") == ["", "mon", "tue", "sun"]
    assert attribute(doc, "input[checked]", "value") == ["mon"]
    assert attribute(doc, "input[disabled]", "value") == ["sun"]
    assert attribute(doc, "[role=group]", "aria-labelledby") == attribute(doc, ".lui-label", "id")
  end

  test "every optional attribute takes nil, and errors replace the help" do
    assigns = %{nothing: nil, errors: ["pick one"]}

    doc =
      parse(~H"""
      <.toggle_group
        field={@nothing}
        id={@nothing}
        name="t"
        value={@nothing}
        label={@nothing}
        help_text={@nothing}
        errors={@nothing}
        size={@nothing}
        disabled={@nothing}
        class={@nothing}
      >
        <:toggle value="a" disabled={@nothing}>A</:toggle>
      </.toggle_group>
      """)

    assert attribute(doc, "input[checked], input[disabled]", "value") == []

    doc =
      parse(~H"""
      <.toggle_group id="t" name="t" help_text="Help" errors={@errors}>
        <:toggle value="a">A</:toggle>
      </.toggle_group>
      """)

    assert attribute(doc, "[role=group]", "aria-describedby") == ["t-error"]
    assert Floki.find(doc, "#t-help") == []
  end

  test "a checkbox with some of its list on has the hook, any other has not" do
    assigns = %{nothing: nil}
    some = parse(~H|<.checkbox name="all" label="All" indeterminate />|)

    assert attribute(some, "[type=checkbox][data-indeterminate]", "phx-hook") == [
             "LanternCheckbox"
           ]

    assert ["lui-checkbox-" <> _] = attribute(some, "[type=checkbox]", "id")

    none = parse(~H|<.checkbox id="all" name="all" label="All" indeterminate={false} />|)
    assert attribute(none, "#all", "phx-hook") == ["LanternCheckbox"]
    assert attribute(none, "#all", "data-indeterminate") == []

    plain = parse(~H|<.checkbox name="all" label="All" indeterminate={@nothing} />|)
    assert attribute(plain, "[type=checkbox]", "phx-hook") == []
  end

  test "without an id there are no ids to clash, and the group keeps its name and help" do
    assigns = %{}

    html =
      rendered_to_string(~H"""
      <.toggle_group :for={_ <- 1..2} name="t" label="Days" help_text="Pick some.">
        <:toggle value="a">A</:toggle>
      </.toggle_group>
      """)

    doc = Floki.parse_fragment!(html)
    assert attribute(doc, "[id]", "id") == []
    assert attribute(doc, "[role=group]", "aria-label") == ["Days", "Days"]
    assert attribute(doc, "[role=group]", "aria-description") == ["Pick some.", "Pick some."]
    assert LanternUI.ARIAConformance.audit(html) == []
  end
end
