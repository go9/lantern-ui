defmodule LanternUI.EditableTest do
  use ExUnit.Case, async: true
  use Phoenix.Component
  use LanternUI

  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  defp doc(attrs) do
    assigns = %{attrs: Keyword.merge([id: "t", label: "Title", on_save: "rename"], attrs)}

    ~H"<.editable {@attrs} />"
    |> rendered_to_string()
    |> Floki.parse_fragment!()
  end

  test "the text is a button, and the field starts with it" do
    doc = doc(value: "Plan", tag: "h1", "phx-value-id": 3)
    assert doc |> Floki.find("h1 > button") |> Floki.text() |> String.trim() == "Plan"
    assert Floki.attribute(doc, "input#t-input[hidden]", "value") == ["Plan"]
    assert Floki.attribute(doc, "input", "aria-label") == ["Title"]
    assert Floki.attribute(doc, "input", "phx-value-id") == ["3"]
    assert Floki.attribute(doc, "#t", "data-event") == ["rename"]
  end

  test "without a text it asks for one, by name" do
    doc = doc(value: "", placeholder: "Add a title")
    text = doc |> Floki.find("button[data-empty]") |> Floki.text()
    assert text =~ "Title"
    assert text =~ "Add a title"
  end

  test "an error belongs to the field" do
    doc = doc(value: "x", error: "Too short")
    assert Floki.attribute(doc, "input", "aria-describedby") == ["t-error"]
    assert Floki.attribute(doc, "input", "aria-invalid") == ["true"]
    assert doc |> Floki.find("#t-error[role=alert]") |> Floki.text() =~ "Too short"
  end

  test "disabled is only the text" do
    doc = doc(value: "Plan", disabled: true)
    assert Floki.find(doc, "button, input, [phx-hook]") == []
    assert doc |> Floki.find("#t") |> Floki.text() |> String.trim() == "Plan"
  end

  test "without an id each gets its own" do
    ids = for _ <- 1..2, do: doc(id: nil) |> Floki.attribute(".lui-editable", "id")
    assert ids |> List.flatten() |> Enum.uniq() |> length() == 2
  end
end
