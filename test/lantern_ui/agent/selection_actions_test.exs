defmodule LanternUI.Agent.SelectionActionsTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  defp render(fun, assigns \\ %{}) do
    fun.(Map.put(assigns, :__changed__, nil)) |> rendered_to_string() |> Floki.parse_fragment!()
  end

  defp text(html, selector),
    do:
      html
      |> Floki.find(selector)
      |> Floki.text()
      |> String.trim()
      |> String.replace(~r/\s+/, " ")

  import LanternUI.Agent.SelectionActions

  defp bar(assigns) do
    render(
      fn assigns ->
        ~H"""
        <.selection_actions id="s" on_action="edit" state={@state} label={@label} prompt={@prompt}>
          <p id="p">Some text</p>
          <:action name="explain">Explain</:action>
          <:action name="shorten" more>Shorten</:action>
        </.selection_actions>
        """
      end,
      Enum.into(assigns, %{state: "idle", label: nil, prompt: true})
    )
  end

  test "the text is one stop for the keyboard and says how it works" do
    html = bar(%{})
    assert [_] = Floki.find(html, ~s|#s[data-event="edit"][data-state="idle"]:not([data-target])|)
    assert text(html, ~s([tabindex="0"][role="group"][aria-describedby="s-hint"])) == "Some text"
    assert text(html, "#s-hint[hidden]") =~ "Shift"
  end

  test "idle offers the field and the actions, with some behind the arrow" do
    html = bar(%{})

    assert [_] =
             Floki.find(
               html,
               ~s(form#s-prompt[phx-update="ignore"] input[name="prompt"][aria-label="Describe edits"])
             )

    assert Floki.attribute(html, "[data-action]", "data-action") == ["explain", "shorten"]
    assert Floki.attribute(html, "#s-more [data-action]", "data-action") == ["shorten"]
    assert [_] = Floki.find(html, ~s([aria-expanded="false"][aria-controls="s-more"][aria-label]))
    assert text(html, ~s([role="status"])) == ""
    assert Floki.find(bar(%{prompt: false}), "form") == []
  end

  test "working says what it does, and review asks what to do with it" do
    html = bar(%{state: "working", label: "Shortening…"})
    assert text(html, ".lui-agent-selection-busy") == "Shortening…"
    assert text(html, ~s([role="status"])) == "Shortening…"
    assert Floki.find(html, "form, [data-action]") == []
    assert text(bar(%{state: "working"}), ".lui-agent-selection-busy") == "Editing…"

    html = bar(%{state: "review"})
    assert Floki.attribute(html, "[data-action]", "data-action") == ["keep", "discard", "retry"]
    assert Floki.attribute(html, "[data-action=retry]", "aria-label") == ["Try again"]
    assert text(html, ~s([role="status"])) =~ "ready"
    assert Floki.find(html, "form, .lui-agent-selection-busy") == []
  end

  test "every optional attribute accepts nil" do
    html =
      render(fn assigns ->
        ~H"""
        <.selection_actions
          id={nil}
          on_action="edit"
          target={nil}
          state={nil}
          label={nil}
          prompt={nil}
          placeholder={nil}
          class={nil}
          data-x="1"
        >
          <.selected_text id="mark" text="Text" streaming={nil} class={nil} />
          <:action name="go" more={nil}>Go</:action>
        </.selection_actions>
        """
      end)

    assert [_] = Floki.find(html, ~s([data-x][data-state="idle"] [data-action="go"]))
    assert Floki.find(html, "form, .lui-agent-selection-arrow, .lui-agent-selection-more") == []

    assert text(html, ~s|#mark.lui-agent-selected[data-text="Text"]:not([data-streaming])|) ==
             "Text"
  end

  test "a target, a hint and a passage that streams" do
    html =
      render(fn assigns ->
        ~H"""
        <.selection_actions
          on_action="edit"
          target={%Phoenix.LiveComponent.CID{cid: 3}}
          placeholder="Ask"
          class="mine"
        >
          <.selected_text id="mark" text="Text" streaming class="own" data-x="1" />
        </.selection_actions>
        """
      end)

    assert [_] =
             Floki.find(
               html,
               ~s(.mine[data-target="3"] input[placeholder="Ask"][aria-label="Ask"])
             )

    assert [_] = Floki.find(html, "#mark.own[data-streaming][data-x]")
    assert Floki.find(html, ".lui-agent-selection-actions") == []
  end
end
