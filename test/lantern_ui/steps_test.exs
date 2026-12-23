defmodule LanternUI.StepsTest do
  use ExUnit.Case, async: true
  use Phoenix.Component
  use LanternUI

  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  defp parse(html), do: html |> rendered_to_string() |> Floki.parse_document!()

  test "says which step it is at, and what is up with it" do
    assigns = %{}

    doc =
      parse(~H"""
      <.steps label="Order">
        <:step state="done">Paid</:step>
        <:step state="waiting" pulse>Packed</:step>
        <:step>Sent</:step>
      </.steps>
      """)

    assert Floki.attribute(doc, "ol", "aria-label") == ["Order"]
    assert Floki.attribute(doc, "li", "data-state") == ~w(done waiting todo)
    assert [here] = Floki.find(doc, "[aria-current=step]")
    assert here |> Floki.text() |> String.split() == ["Packed", "(waiting)"]
    assert [_] = Floki.find(here, "[data-pulse]")
  end

  test "an alert with an edge has no icon of its own, and actions" do
    assigns = %{}

    doc =
      parse(~H"""
      <.alert variant="edge" color="danger" title="Stopped">
        Why
        <:actions><.button>Again</.button></:actions>
      </.alert>
      """)

    assert Floki.attribute(doc, ".lui-alert", "data-variant") == ["edge"]
    assert Floki.attribute(doc, ".lui-alert", "role") == ["alert"]
    assert Floki.find(doc, ".lui-alert-icon") == []
    assert [_] = Floki.find(doc, ".lui-alert-actions button")
  end

  test "a collapsible says in short what is inside" do
    assigns = %{}

    doc =
      parse(~H"""
      <.collapsible description="3 people">
        <:header>Readers</:header>
        <:trailing>new</:trailing>
        Mira
      </.collapsible>
      """)

    assert doc |> Floki.find("summary > .lui-accordion-subtitle") |> Floki.text() == "3 people"
    assert doc |> Floki.find("summary > .lui-accordion-trailing") |> Floki.text() == "new"
  end
end
