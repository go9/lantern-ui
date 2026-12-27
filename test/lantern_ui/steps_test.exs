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

  test "with a title they are numbered, with content under it, and a mark for what is done" do
    assigns = %{}

    doc =
      parse(~H"""
      <.steps label="Connect">
        <:step title="Create a token" description="Read only" state="done">
          <a href="/new">Open</a>
        </:step>
        <:step title="Paste it" state="current"><input name="token" /></:step>
        <:step title="Check it" />
        <:step title="Use it" state="failed" />
        <:step title="Approve it" state="waiting" />
        <:step title="Share it" state="stopped" />
      </.steps>
      """)

    assert Floki.attribute(doc, "ol", "data-list") != []
    marks = doc |> Floki.find(".lui-steps-mark") |> Enum.map(&String.trim(Floki.text(&1)))
    assert marks == ["", "2", "3", "!", "5", "6"]
    assert [_] = Floki.find(doc, "li[data-state=done] > .lui-steps-mark .lui-icon")

    assert doc |> Floki.find("li:first-child .lui-steps-title") |> Floki.text() |> String.split() ==
             ~w[Create a token (done)]

    assert doc |> Floki.find(".lui-steps-desc") |> Floki.text() == "Read only"
    assert [_] = Floki.find(doc, "li:first-child > .lui-steps-body > a")
    assert [_] = Floki.find(doc, "li[aria-current=step] > .lui-steps-body > input")
  end

  test "it stands at one step, also when others wait, failed or say the same" do
    for size <- ~w(sm md lg) do
      assigns = %{size: size}

      doc =
        parse(~H"""
        <.steps label="Release" size={@size}>
          <:step title="Tests" state="failed" />
          <:step title="Build" state="current" />
          <:step title="Build" state="current" />
          <:step title="Approve" state="waiting" />
        </.steps>
        """)

      assert Floki.attribute(doc, "li", "aria-current") == ["step"]
      assert [_] = Floki.find(doc, "li:nth-child(2)[aria-current=step]")
    end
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
