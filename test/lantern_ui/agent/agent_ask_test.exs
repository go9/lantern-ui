defmodule LanternUI.Agent.AgentAskTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]
  import LanternUI.Agent.AgentAsk

  @attrs [
    type: nil,
    options: nil,
    recommended: nil,
    other: nil,
    placeholder: nil,
    upload: nil,
    error: nil,
    state: nil,
    note: nil,
    submit: nil,
    decline: nil,
    dismiss: nil,
    discuss: nil,
    on_submit: nil,
    focus_next: nil,
    class: nil
  ]

  # Every optional attribute that a test leaves out is nil.
  defp html(assigns) do
    assigns = Map.new(__changed__: nil, attrs: Keyword.merge(@attrs, assigns))
    parse(~H|<.agent_ask id="q" title="May I?" {@attrs} />|)
  end

  defp parse(rendered), do: rendered |> rendered_to_string() |> Floki.parse_fragment!()

  defp buttons(html) do
    for button <- Floki.find(html, "button[type=submit]") do
      [name, value] =
        for attr <- ~w(name value),
            do: button |> List.wrap() |> Floki.attribute(attr) |> List.first()

      {name, value, button |> Floki.text() |> String.trim()}
    end
  end

  test "approve and yes_no answer with their buttons" do
    assert buttons(html([])) == [
             {"answer", "approve", "Approve"},
             {"answer", "decline", "Decline"}
           ]

    assert buttons(html(type: "yes_no")) == [{"answer", "yes", "Yes"}, {"answer", "no", "No"}]

    assert buttons(html(submit: "Connect", decline: "Not now")) == [
             {"answer", "approve", "Connect"},
             {"answer", "decline", "Not now"}
           ]
  end

  test "the other types have a field and one button to send it" do
    names = fn assigns ->
      html = html(assigns)
      assert [{nil, nil, "Send"}] = buttons(html)

      html
      |> Floki.find("input")
      |> Enum.map(&{hd(Floki.attribute(&1, "type")), hd(Floki.attribute(&1, "name"))})
    end

    options = ["A", "B"]
    assert names.(type: "text") == [{"text", "answer"}]
    assert names.(type: "secret") == [{"password", "password"}]
    assert names.(type: "file") == [{"file", "answer"}]

    assert names.(type: "choice", options: options, other: "Else") ==
             [{"radio", "answer"}, {"radio", "answer"}, {"text", "answer_other"}]

    assert names.(type: "choices", options: options) ==
             [{"checkbox", "answer[]"}, {"checkbox", "answer[]"}]
  end

  test "the recommended option is marked and not picked" do
    html = html(type: "choice", options: ["A", "B"], recommended: "B")
    assert html |> Floki.find("label") |> List.last() |> Floki.text() =~ "Recommended"
    assert Floki.find(html, "[checked]") == []
    assert Floki.attribute(html, "fieldset", "aria-label") == ["May I?"]
  end

  test "a file with an upload shows what was picked" do
    upload =
      %Phoenix.LiveView.UploadConfig{
        name: :menu,
        ref: "phx-1",
        accept: :any,
        max_entries: 1,
        entries: [%Phoenix.LiveView.UploadEntry{ref: "0", client_name: "menu.pdf", valid?: true}]
      }

    html = html(type: "file", upload: upload)
    assert Floki.attribute(html, "[type=file]", "name") == ["menu"]
    assert html |> Floki.find("[type=file] + p") |> Floki.text() == "menu.pdf"
    assert Floki.attribute(html, "form", "enctype") == ["multipart/form-data"]
  end

  test "dismiss and discuss are actions, not answers" do
    assert [{nil, nil, "Send"}, {"action", "discuss", "Talk"}, {"action", "dismiss", "Later"}] =
             buttons(html(type: "text", dismiss: "Later", discuss: "Talk"))
  end

  test "a field is named by the question and points at its error" do
    html = html(type: "text", error: "Too short")
    assert Floki.attribute(html, "input", "aria-labelledby") == ["q-title"]
    assert Floki.attribute(html, "input", "aria-describedby") == ["q-error"]
    assert Floki.attribute(html, "input", "aria-invalid") == ["true"]
    assert html |> Floki.find("#q-error[role=alert]") |> Floki.text() =~ "Too short"
    assert Floki.attribute(html(type: "text"), "input", "aria-invalid") == []
  end

  test "a secret never has a value on the page" do
    for state <- ~w(waiting working done), error <- [nil, "Wrong key"] do
      assert Floki.find(html(type: "secret", state: state, error: error), "input[value]") == []
    end

    refute Enum.any?(__components__(), &(&1.name == :value))
  end

  defp __components__, do: LanternUI.Agent.AgentAsk.__components__().agent_ask.attrs

  test "a secret never ends up in an address, a store of passwords or a second field" do
    html = html(type: "secret")
    assert Floki.attribute(html, "form", "method") == ["post"]
    assert Floki.attribute(html, "form", "autocomplete") == ["off"]
    assert Floki.attribute(html, "input", "autocomplete") == ["off"]
  end

  test "a file that is refused says why, and is marked" do
    entry = %Phoenix.LiveView.UploadEntry{ref: "0", client_name: "a.pdf", valid?: false}

    for {ref, reason, text} <- [
          {"0", :too_large, "Too large"},
          {"0", :not_accepted, "Not a type"},
          {"phx-1", :too_many_files, "Too many"},
          {"0", {:mine, "x"}, "could not"}
        ] do
      html =
        html(
          type: "file",
          upload: %Phoenix.LiveView.UploadConfig{
            name: :menu,
            ref: "phx-1",
            accept: :any,
            max_entries: 1,
            entries: [entry],
            errors: [{ref, reason}]
          }
        )

      assert Floki.text(html) =~ text
      assert Floki.attribute(html, "[type=file]", "aria-invalid") == ["true"]
    end
  end

  test "buttons give way to what goes on, and then to what was done" do
    status = &(&1 |> Floki.find("[role=status]") |> Floki.text() |> String.trim())
    assert status.(html([])) == ""

    working = html(type: "text", state: "working", note: "Connecting…")
    assert {buttons(working), status.(working)} == {[], "Connecting…"}

    for type <- ~w(choice text secret file) do
      html = html(type: type, options: ["A"], state: "working")
      assert Floki.find(html, "input[disabled], fieldset[disabled]") != []
    end

    done = html(type: "text", state: "done")
    assert {buttons(done), status.(done)} == {[], "Done"}
    assert Floki.find(done, "input") == []
  end

  test "reason, evidence and summary" do
    html =
      %{__changed__: nil}
      |> then(fn assigns ->
        ~H"""
        <.agent_ask id="q" title="May I?">
          Because.
          <:evidence title="# design" detail="today">two links</:evidence>
          <:evidence>more</:evidence>
          <:summary>38 links</:summary>
        </.agent_ask>
        """
      end)
      |> parse()

    text = html |> Floki.text() |> String.split() |> Enum.join(" ")
    assert text =~ "May I? Because."
    assert text =~ "# design · today two links more 38 links"
  end

  defp stack(ids, attrs \\ []) do
    parse(
      stack_of(%{
        __changed__: nil,
        ids: ids,
        attrs: Keyword.merge([label: nil, focus_next: nil, class: nil], attrs)
      })
    )
  end

  defp stack_of(assigns) do
    ~H"""
    <.agent_asks id="asks" {@attrs}>
      <:ask :for={id <- @ids} id={id} title={"Question #{id}"} icon={nil} image={id == 2 && "/a.png"}>
        <.agent_ask id={"ask-#{id}"} title={"Question #{id}"} />
      </:ask>
      <:empty>Nothing to answer</:empty>
    </.agent_asks>
    """
  end

  test "a stack keeps every question, the first in front, and a named button to bring one forward" do
    html = stack([1, 2, 3, 4, 5])
    assert Floki.attribute(html, ".lui-agent-asks-card", "data-depth") == ~w(0 1 2 3 3)

    assert html |> Floki.attribute(".lui-agent-asks-front", "aria-label") |> hd() ==
             "Bring forward: Question 1"

    assert html |> Floki.find("form") |> length() == 5
    assert Floki.attribute(html, "img", "src") == ["/a.png"]
  end

  test "the small button counts them" do
    pill = &(stack(&1, &2) |> Floki.attribute(".lui-agent-asks-pill", "aria-label"))
    assert pill.([1, 2], []) == ["Show 2 questions"]
    assert pill.([1], []) == ["Show 1 question"]
    assert pill.([1, 2], label: "suggestions") == ["Show 2 suggestions"]
    assert pill.([], []) == []
  end

  test "an id of a question never meets one of the stack" do
    ids = stack([1, 2]) |> Floki.attribute(".lui-agent-asks-card", "id")
    assert ids == ~w(asks-ask-1 asks-ask-2)
  end

  test "an empty stack says so" do
    assert [] |> stack() |> Floki.text() |> String.trim() == "Nothing to answer"
    refute [1] |> stack() |> Floki.text() =~ "Nothing to answer"
  end
end
