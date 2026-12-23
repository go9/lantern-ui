defmodule LanternUI.Agent.ApprovalCardTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]
  import LanternUI.Agent.ApprovalCard

  defp render(fun, assigns \\ %{}) do
    fun.(Map.put(assigns, :__changed__, nil)) |> rendered_to_string() |> Floki.parse_fragment!()
  end

  defp card(assigns) do
    ~H"""
    <.approval_card
      id="launch"
      label="Launch"
      on_submit={@on_submit}
      on_dismiss={@on_dismiss}
      done={@done}
      submit={nil}
      class={nil}
    >
      <:page :for={id <- @pages} id={id} title={"Question #{id}"}>
        <input name={id} />
      </:page>
    </.approval_card>
    """
  end

  defp card_html(assigns \\ []) do
    render(
      &card/1,
      Enum.into(assigns, %{on_submit: "answer", on_dismiss: nil, done: nil, pages: [1, 2, 3]})
    )
  end

  defp picker(assigns) do
    ~H"""
    <.choices
      name={@name}
      options={@options}
      value={@value}
      multiple={@multiple}
      recommended={@recommended}
      other={@other}
      id={nil}
      label={nil}
      class={nil}
    />
    """
  end

  defp choices_html(assigns) do
    render(
      &picker/1,
      Enum.into(assigns, %{
        name: "plan",
        options: ["Now", {"Later", "wait"}],
        value: nil,
        multiple: nil,
        recommended: nil,
        other: nil
      })
    )
  end

  defp checked(html), do: html |> Floki.find("input[checked]") |> Floki.attribute("value")

  test "all pages are in the document, each named by its question, and the first one shows" do
    html = card_html()

    assert html |> Floki.find("section") |> Floki.attribute("id") ==
             ~w(launch-1 launch-2 launch-3)

    assert html |> Floki.find("section[hidden]") |> Floki.attribute("id") == ~w(launch-2 launch-3)

    assert html |> Floki.find("section") |> Floki.attribute("aria-labelledby") ==
             ~w(launch-1-title launch-2-title launch-3-title)

    assert html |> Floki.find("#launch-2-title") |> Floki.text() == "Question 2"
  end

  test "with on_submit it is a form that sends all fields" do
    html = card_html()
    assert Floki.attribute(html, "form", "phx-submit") == ["answer"]
    assert html |> Floki.find("form [type=submit]") |> Floki.text() |> String.trim() == "Send"
    assert html |> Floki.find("form input") |> Floki.attribute("name") == ~w(1 2 3)
  end

  test "with an action it is a form that works without JavaScript" do
    html =
      render(fn assigns ->
        ~H"""
        <.approval_card id="a" label="A" action="/answer">
          <:page id="1">One</:page>
        </.approval_card>
        """
      end)

    assert Floki.attribute(html, "form", "action") == ["/answer"]
    assert Floki.attribute(html, "form", "method") == ["post"]
    assert Floki.find(html, "[type=submit]") != []
  end

  test "without either it is a named group and sends nothing itself" do
    html = card_html(on_submit: nil)
    assert Floki.find(html, "form, [type=submit]") == []
    assert Floki.attribute(html, "#launch", "role") == ["group"]
    assert Floki.attribute(html, "#launch", "aria-label") == ["Launch"]
  end

  test "one question has nothing to turn" do
    html = card_html(pages: [1])
    assert Floki.find(html, "[data-step]") == []
    assert Floki.attribute(html, "#launch", "data-last") != []
    assert Floki.find(html, "[type=submit]") != []
  end

  test "on_dismiss adds a named button" do
    assert Floki.find(card_html(), ~s([aria-label="Dismiss"])) == []

    assert card_html(on_dismiss: "close")
           |> Floki.attribute(~s([aria-label="Dismiss"]), "phx-click") == ["close"]
  end

  test "done takes the place of the questions, in a status that was there before" do
    assert card_html() |> Floki.find("p[role=status]") |> Floki.text() |> String.trim() == ""
    html = card_html(done: "Answers sent", on_dismiss: "close")

    assert html |> Floki.find("p[role=status]") |> Floki.text() |> String.trim() ==
             "Answers sent"

    assert Floki.find(html, "section, button") == []
  end

  test "choices are radio buttons, or checkboxes that make a list" do
    html = choices_html(value: "wait")
    assert Floki.attribute(html, "[type=radio]", "name") == ~w(plan plan)
    assert Floki.attribute(html, "[type=radio]", "value") == ~w(Now wait)
    assert checked(html) == ["wait"]

    html = choices_html(multiple: true, value: ["Now", :wait])
    assert Floki.attribute(html, "[type=checkbox]", "name") == ["plan[]", "plan[]"]
    assert checked(html) == ~w(Now wait)
  end

  test "the recommended choice says so and is not picked" do
    html = choices_html(recommended: "wait")
    [now, later] = html |> Floki.find("label") |> Enum.map(&Floki.text/1)
    refute now =~ "Recommended"
    assert later =~ "Recommended"
    assert checked(html) == []
    refute choices_html([]) |> Floki.text() =~ "Recommended"
  end

  test "an option can have a description" do
    html = choices_html(options: [%{label: "Now", value: 1, description: "Ships today"}])
    assert html |> Floki.find("small") |> Floki.text() == "Ships today"
    assert Floki.attribute(html, "[type=radio]", "value") == ["1"]
  end

  test "an answer of one's own has a name of its own" do
    assert Floki.find(choices_html([]), "[type=text]") == []
    html = choices_html(other: "Else…")
    assert Floki.attribute(html, "[type=text]", "name") == ["plan_other"]
    assert Floki.attribute(html, "[type=text]", "aria-label") == ["Else…"]

    assert choices_html(other: "Else…", name: "order[plan]")
           |> Floki.attribute("[type=text]", "name") == ["order[plan_other]"]
  end
end
