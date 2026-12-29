defmodule LanternUI.ResultListTest do
  use ExUnit.Case, async: true
  use Phoenix.Component
  use LanternUI

  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  test "each line has a mark in words, what it is, and what stands at its end" do
    assigns = %{}

    doc =
      ~H"""
      <.result_list label="Known" class="mine" id="known">
        <:result title="Checks" status="done">3 passed</:result>
        <:result title="Tests" status="failed">1 failed</:result>
        <:result title="Speed" status="done" claimed>the author says</:result>
        <:result title="Review" />
      </.result_list>
      """
      |> rendered_to_string()
      |> Floki.parse_fragment!()

    assert Floki.attribute(doc, "ul#known.mine", "aria-label") == ["Known"]
    marks = Floki.attribute(doc, "li > [role=img]", "aria-label")
    assert marks == ["done", "failed", "said: done", "not started"]
    assert Floki.attribute(doc, "li", "data-status") == ["done", "failed", "done"]
    assert [_] = Floki.find(doc, "[data-claimed]")
    assert Floki.find(doc, "li:last-child > span") |> length() == 1, "no empty end"
    assert Floki.text(doc) =~ "3 passed"
  end
end
