defmodule LanternUI.TagsInputTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]
  import LanternUI.Components.TagsInput

  defp parse(rendered), do: rendered |> rendered_to_string() |> Floki.parse_fragment!()
  defp attribute(doc, selector, name), do: Floki.attribute(doc, selector, name)

  test "sends a list from a form field, with an empty string for when there is nothing" do
    assigns = %{form: to_form(%{"labels" => ["", "urgent", "bug", "bug"]}, as: :ticket)}
    doc = parse(~H|<.tags_input field={@form[:labels]} label="Labels" placeholder="Add" />|)

    # Floki reads the template too, which the browser does not.
    doc = Floki.filter_out(doc, "template")
    assert attribute(doc, "input[type=hidden]", "value") == ["", "urgent", "bug"]
    assert doc |> attribute("input[type=hidden]", "name") |> Enum.uniq() == ["ticket[labels][]"]
    assert attribute(doc, "input[type=text]", "name") == []
    assert attribute(doc, "input[type=text]", "placeholder") == ["Add"]
    assert attribute(doc, "label", "for") == attribute(doc, "input[type=text]", "id")
    assert attribute(doc, "li button", "aria-label") == ["Remove urgent", "Remove bug"]
    assert attribute(doc, "li button", "tabindex") == ["-1", "-1"]
  end

  test "help, errors and disabled" do
    assigns = %{}
    doc = parse(~H|<.tags_input id="t" name="t" value={["a"]} help_text="Commas." />|)
    assert attribute(doc, "input[type=text]", "aria-describedby") == ["t-help"]
    assert Floki.find(doc, "#t-help") |> Floki.text() == "Commas."

    doc =
      parse(
        ~H|<.tags_input id="t" name="t" value={["a"]} help_text="x" errors={["No.", "Nope."]} />|
      )

    assert attribute(doc, "input[type=text]", "aria-describedby") == ["t-error t-error-2"]
    assert Floki.find(doc, "#t-error") |> Floki.text() =~ "No."
    assert Floki.find(doc, "#t-error-2") |> Floki.text() =~ "Nope."

    doc =
      parse(~H|<.tags_input name="t" value={["a"]} disabled />|) |> Floki.filter_out("template")

    assert length(attribute(doc, "input, button", "disabled")) == 4
  end

  test "every optional attribute can be nil, and the ARIA is sound" do
    assigns = %{nothing: nil}

    html =
      rendered_to_string(~H"""
      <.tags_input
        name="t"
        id={@nothing}
        value={@nothing}
        label={@nothing}
        help_text={@nothing}
        errors={@nothing}
        disabled={@nothing}
        class={@nothing}
      />
      """)

    assert html =~ ~s(data-value="[]")
    assert LanternUI.ARIAConformance.audit(html) == []
  end

  test "two with the same name have their own ids, and the label and the help still belong to them" do
    assigns = %{}

    html =
      rendered_to_string(~H"""
      <.tags_input name="t" label="Labels" help_text="Commas." />
      <.tags_input name="t" label="Labels" help_text="Commas." />
      """)

    doc = Floki.parse_fragment!(html)
    ids = attribute(doc, "[id]", "id")
    assert ids == Enum.uniq(ids)
    assert ids != []
    assert attribute(doc, "label", "for") == attribute(doc, "input[type=text]", "id")
    assert attribute(doc, "input[type=text]", "aria-description") == ["Commas.", "Commas."]
    assert LanternUI.ARIAConformance.audit(html) == []
  end
end
