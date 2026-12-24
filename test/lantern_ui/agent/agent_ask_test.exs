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
    submit_label: nil,
    decline: nil,
    on_submit: nil,
    focus_next: nil,
    class: nil
  ]

  # Every optional attribute that a test leaves out is nil.
  defp html(assigns) do
    assigns = Map.new(__changed__: nil, attrs: Keyword.merge(@attrs, assigns))
    parse(~H|<.agent_ask id="q" {Keyword.put_new(@attrs, :title, "May I?")} />|)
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

    assert buttons(html(submit_label: "Connect", decline: "Not now")) == [
             {"answer", "approve", "Connect"},
             {"answer", "decline", "Not now"}
           ]
  end

  test "one line to write is one row with its buttons, by the type in the page" do
    assert [_] = Floki.find(html(type: "text"), "form[data-type=text]")
    assert File.read!("assets/agent/agent_ask.css") =~ ~s(.lui-agent-ask[data-type="text"])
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

  test "one press on an option answers, the recommended one first, and one that asks again" do
    html =
      html(
        type: "choice",
        press: true,
        options: [%{label: "Drop", value: "drop", confirm: "It is gone then."}, {"Keep", "keep"}],
        recommended: "keep",
        other: "Else"
      )

    assert [{"answer", "keep", "Keep" <> _}, {"answer", "drop", "Drop"}, {nil, nil, "Send"}] =
             buttons(html)

    assert Floki.find(html, "[type=radio]") == []
    assert [_] = Floki.find(html, "#q-confirm-1[hidden]")
    assert [_] = Floki.find(html, "#q-other[hidden] [name=answer_other]")
  end

  test "words go along with an answer, when they may or have to" do
    free = html(comment: "Add a comment")
    assert [_] = Floki.find(free, "textarea[name=comment][hidden]:not([required])")

    asked = html(submit_reason: "Why?", decline: "Send back…", decline_reason: "What is wrong?")
    assert [_] = Floki.find(asked, "#q-comment[required]:not([hidden])")
    assert [_] = Floki.find(asked, "fieldset[hidden][disabled] textarea[name=comment][required]")

    assert buttons(asked) == [
             {"answer", "decline", "Send back"},
             {"answer", "approve", "Approve"}
           ]

    off = html(disabled_reason: "Checks still run")
    assert [_] = Floki.find(off, "[value=approve][disabled][aria-describedby=q-off]")
    assert off |> Floki.find("#q-off") |> Floki.text() == "Checks still run"
  end

  test "a button that only opens or closes something does not send the form" do
    html = html(comment: "Add", decline_reason: "Why?")
    press = html(type: "choice", press: true, options: ["A"], other: "Else", recommended: "A")
    assert Floki.find(html ++ press, "button:not([type])") == []
  end

  test "a secret can want a word first, and says where it goes" do
    html = html(type: "secret", confirm_word: "pre-prod.eu", help_text: "Saved in pre-prod")
    assert Floki.attribute(html, "[name=confirm]", "pattern") == ["pre-prod\\.eu"]
    assert Floki.attribute(html, "[type=password]", "aria-describedby") == ["q-help"]
    assert [_] = Floki.find(html, "[type=password][required]")
  end

  test "a title with code, how long it waited, and the details" do
    assigns = %{since: DateTime.add(DateTime.utc_now(), -3 * 3600), __changed__: nil}

    html =
      parse(~H"""
      <.agent_ask
        id="q"
        type="choices"
        options={["A", "B", "C"]}
        min={1}
        max={2}
        title="Use `v1.4` now?"
        waiting_since={@since}
      >
        <:details label="More">Long text</:details>
        <:actions><a href="/run">View</a></:actions>
      </.agent_ask>
      """)

    assert html |> Floki.find("h3") |> Floki.text() == "Use v1.4 now?"
    assert html |> Floki.find("h3 code") |> Floki.text() == "v1.4"
    assert Floki.attribute(html, "fieldset", "aria-label") == ["Use v1.4 now?"]
    assert html |> Floki.find(".lui-agent-ask-head time") |> Floki.text() == "3h 0m"
    assert html |> Floki.find("details summary") |> Floki.text() |> String.trim() == "More"
    assert html |> Floki.find(".lui-agent-choices-hint") |> Floki.text() == "Pick 1 to 2"
    assert [_] = Floki.find(html, ".lui-agent-ask-foot a[href='/run']")
    assert html(title: "A ` alone") |> Floki.find("h3") |> Floki.text() == "A ` alone"
  end

  test "without a card only the note is left once it is done" do
    html = html(variant: "plain", state: "done", note: "Answered: Keep")
    assert Floki.find(html, "h3") == []

    assert html |> Floki.find("[role=status]") |> Floki.text() |> String.trim() ==
             "Answered: Keep"
  end

  test "an answer can be taken back while the app gives the words for it" do
    undo = {"action", "undo", "Take it back"}
    given = [undo: "Take it back", on_submit: "answer"]

    for more <- [[], [variant: "plain", type: "text"]] do
      html = html([state: "done"] ++ more ++ given)
      assert buttons(html) == [undo]

      # Else a patch makes it of the button that was pressed, and a second Enter takes the answer back.
      assert Floki.attribute(html, "button", "id") == ["q-undo"]
    end

    assert buttons(html(state: "done", undo: nil, on_submit: "answer")) == []
    # There is nowhere to send it.
    assert buttons(html(state: "done", undo: "Take it back")) == []

    for state <- ~w(waiting working), do: refute(undo in buttons(html([state: state] ++ given)))
  end

  test "what was typed waits for Undo, switched off, and a secret does not" do
    fields = fn type, undo ->
      [type: type, state: "done", undo: undo, on_submit: "answer"]
      |> html()
      |> Floki.find("[hidden] input, [hidden] fieldset")
    end

    assert [input] = fields.("text", "Undo")
    assert Floki.attribute([input], "disabled") != []
    assert [{"fieldset", _, _} | _] = fields.("choice", "Undo")
    assert fields.("text", nil) == []

    assert html(type: "secret", state: "done", undo: "Undo", on_submit: "s")
           |> Floki.find("input") == []
  end

  test "the words that went with yes or no wait for Undo in the same place" do
    words = fn more ->
      [on_submit: "answer", undo: "Undo"]
      |> Keyword.merge(more)
      |> html()
      |> Floki.find("fieldset.lui-agent-ask-said")
    end

    for given <- [[comment: "Add a comment"], [submit_reason: "Why?", decline_reason: "Why not?"]] do
      assert [waiting] = words.([state: "waiting"] ++ given)
      assert [_ | _] = Floki.find(waiting, "textarea")
      assert Floki.attribute([waiting], "hidden") == []
      assert Floki.attribute([waiting], "disabled") == []

      for state <- ~w(working done) do
        assert [later] = words.([state: state] ++ given)
        assert Floki.children(later) == Floki.children(waiting)
        assert Floki.attribute([later], "hidden") != []
        assert Floki.attribute([later], "disabled") != []
      end

      assert words.([state: "done", undo: nil] ++ given) == []
    end

    assert words.(state: "waiting") == []
  end

  # What was said is still in the page after the answer, hidden, with the reason for "no" open in it.
  test "the reason for no takes the buttons away only while it is asked for" do
    rules = Regex.scan(~r/\.lui-agent-ask-said[^\s{,]*/, File.read!("assets/agent/agent_ask.css"))
    assert [_ | _] = rules
    for [rule] <- rules, do: assert(rule =~ ~r/^\.lui-agent-ask-said:not\(\[hidden\]\)/)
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

  test "a button of your own puts the question off, with the others" do
    assigns = %{}

    html =
      parse(~H"""
      <.agent_ask id="q" type="text" title="May I?">
        <:actions><button type="submit" name="action" value="later">Later</button></:actions>
      </.agent_ask>
      """)

    assert buttons(html) == [{nil, nil, "Send"}, {"action", "later", "Later"}]
  end

  test "words and limits that this type of question cannot take raise" do
    for {given, words} <- [
          {[type: "text", confirm_word: "production"], ~r/`confirm_word`.*secret/},
          {[type: "text", decline: "No"], ~r/`decline`.*approve/},
          {[type: "choice", comment: "Add"], ~r/`comment`/},
          {[type: "choice", min: 2], ~r/`min`.*choices/},
          {[type: "choice", help_text: "Pick well"], ~r/`help_text`/},
          {[type: "choice", press: true, disabled_reason: "Wait"], ~r/`disabled_reason`/},
          {[comment: "Add", submit_reason: "Why?"], ~r/`submit_reason`/}
        ],
        do: assert_raise(ArgumentError, words, fn -> html(given) end)

    # A page that works out the type passes these along.
    assert html(type: "text", press: true, options: ["A"], other: "Other")
  end

  test "the form has a name in every state" do
    assert Floki.attribute(html([]), "form", "aria-labelledby") == ["q-title"]
    html = html(variant: "plain", state: "done", title: "Merge `v1`?")
    assert Floki.find(html, "#q-title") == []
    assert Floki.attribute(html, "form", "aria-labelledby") == []
    assert Floki.attribute(html, "form", "aria-label") == ["Merge v1?"]
  end

  test "a field is named by the question and points at its error" do
    html = html(type: "text", error: "Too short")

    assert Floki.attribute(html, "input", "aria-label") == [
             html |> Floki.find("#q-title") |> Floki.text() |> String.trim()
           ]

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
