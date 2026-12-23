defmodule LanternUI.Agent.AutomationSentenceTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  alias LanternUI.Agent.AutomationSentence

  defp sentence(attrs \\ []) do
    {first, attrs} = Keyword.pop(attrs, :first, [])
    assigns = %{__changed__: nil, first: first, attrs: [id: "s", on_change: "write"] ++ attrs}

    ~H"""
    <AutomationSentence.automation_sentence {@attrs}>
      <:option :for={value <- @first} value={value} label={value} kind="trigger" />
      <:option value="review" label="a review comes in" kind="trigger" after="when" />
      <:option value="order" label="an order ships" kind="trigger" after="when" />
      <:option value="mail" label="send an email" kind="action" after="," description="Mail">
        <img src="/mail.svg" alt="" />
      </:option>
    </AutomationSentence.automation_sentence>
    """
    |> rendered_to_string()
    |> Floki.parse_fragment!()
  end

  defp tags(html), do: Floki.attribute(html, ".lui-agent-sentence-tag", "aria-label")
  defp tail(html), do: html |> Floki.find("#s-editor") |> Floki.text()

  defp line(html) do
    [{_, _, parts}] = Floki.find(html, ".lui-agent-sentence-parts")

    Enum.map(parts, fn
      {"span", _, [text]} -> text
      tag -> {:tag, tag |> Floki.find(".lui-agent-sentence-tag") |> Floki.text() |> String.trim()}
    end)
  end

  test "draws the tags of the sentence, and leaves the end to write in" do
    html = sentence(value: "When {review}, {mail} at {noon}.")
    assert line(html) == ["When ", {:tag, "a review comes in"}, ", ", {:tag, "send an email"}]
    assert tags(html) == ["Trigger: a review comes in", "Action: send an email"]
    assert tail(html) == " at {noon}."
    assert Floki.attribute(html, "#s-editor", "data-tail") == [" at {noon}."]
    assert Floki.attribute(html, "#s", "data-value") == ["When {review}, {mail} at {noon}."]
  end

  test "a tag can become another of its kind, and go" do
    html = sentence(value: "{gone} {review} {mail} {order}")
    [review, mail, order] = Floki.find(html, "[role=menu]")

    assert Floki.attribute(order, "[role=menuitemradio]", "data-to") == ~w(review order)
    assert Floki.attribute(order, "[role=menuitemradio]", "aria-checked") == ~w(false true)
    assert Floki.attribute(mail, "[data-to]", "data-to") == ["mail"]

    # The numbers count every tag in the string, also one that has no option.
    assert review |> Floki.attribute("[data-tag]", "data-tag") |> Enum.uniq() == ["1"]
    assert mail |> Floki.attribute("[data-tag]", "data-tag") |> Enum.uniq() == ["2"]
    assert Floki.attribute(order, "[role=menuitem][data-tag]", "data-to") == []
  end

  test "offers every option, with a hint or its kind, and a picture in place of the icon" do
    html = sentence()
    assert Floki.attribute(html, "[role=option]", "data-value") == ~w(review order mail)
    assert Floki.attribute(html, "[role=option]", "data-after") == ["when", "when", ","]

    assert html |> Floki.find("[role=option] small") |> Enum.map(&Floki.text/1) ==
             ~w(Trigger Trigger Mail)

    assert [_] = Floki.find(html, "[role=option] i[data-kind=action] img")
    assert Floki.find(html, "i[data-kind=trigger] > *") == []
  end

  test "names the text field, and shows the placeholder as long as there is no tag" do
    html = sentence(title: "Rule", placeholder: "When it rains")

    field =
      ~s(#s-editor[role=combobox][aria-label="Rule"][aria-description="When it rains"][tabindex="0"])

    assert [_] = Floki.find(html, field)
    assert html |> Floki.find(".lui-agent-sentence-title") |> Floki.text() == "Rule"

    assert html |> Floki.find(".lui-agent-sentence-placeholder") |> Floki.text() ==
             "When it rains"

    assert Floki.find(sentence(value: "{review}"), ".lui-agent-sentence-placeholder") == []

    assert sentence() |> Floki.find(".lui-agent-sentence-title") |> Floki.text() ==
             "New automation"
  end

  test "is turned on with a button, and then with a switch" do
    assert Floki.find(sentence(), ".lui-agent-sentence-foot") == []

    html = sentence(on_toggle: "toggle")
    assert Floki.attribute(html, "#s", "data-on-toggle") == ["toggle"]
    assert [button] = Floki.find(html, "button.lui-agent-btn:not([disabled], [hidden])")
    assert Floki.text(button) =~ "Turn on"

    assert [_] =
             Floki.find(
               sentence(on_toggle: "toggle", ready: false),
               "button.lui-agent-btn[disabled]"
             )

    assert [_] = Floki.find(html, ".lui-agent-sentence-switch[hidden]")

    on = sentence(on_toggle: "toggle", enabled: true)
    assert [_] = Floki.find(on, "button.lui-agent-btn[hidden]")
    assert Floki.find(on, ".lui-agent-sentence-switch[hidden]") == []

    assert [_] =
             Floki.find(on, ~s([data-on] [type=checkbox][checked][aria-label="New automation"]))

    assert on |> Floki.find(".lui-agent-sentence-switch") |> Floki.text() =~ "On"

    off = sentence(on_toggle: "toggle", enabled: false)
    assert Floki.find(off, "[data-on], [checked]") == []
    assert off |> Floki.find(".lui-agent-sentence-switch") |> Floki.text() =~ "Off"
  end

  test "a tag keeps its id when a tag or an option comes in front, and its menu stays open" do
    ids = &(&1 |> sentence() |> Floki.attribute(".lui-agent-sentence-parts .lui-dropdown", "id"))

    [order] = ids.(value: "{order}")
    assert [review, ^order, again] = ids.(value: "{review} {order} {order}")
    assert Enum.uniq([review, order, again]) == [review, order, again]
    assert ids.(value: "{order}", first: ["new", "more"]) == [order]
  end

  test "is no part of a form around it" do
    html = sentence(on_toggle: "toggle", enabled: true, value: "{review}")
    assert Floki.attribute(html, "[form]", "form") == ["", ""]
    assert html |> Floki.attribute("button", "type") |> Enum.uniq() == ["button"]
  end

  test "an option without a kind, or with one it does not know, is drawn all the same" do
    assigns = %{__changed__: nil, options: [{"a", nil}, {"b", "webhook"}]}

    html =
      rendered_to_string(~H"""
      <AutomationSentence.automation_sentence id="s" on_change="write" value="{a} {b}">
        <:option :for={{value, kind} <- @options} value={value} label={value} kind={kind} />
      </AutomationSentence.automation_sentence>
      """)

    html = Floki.parse_fragment!(html)
    assert tags(html) == ["a", "Webhook: b"]
    assert Floki.attribute(html, "[role=option] i", "data-kind") == ["", "webhook"]
    assert [header] = Floki.find(html, ".lui-dropdown-header")
    assert Floki.text(header) =~ "Webhook"
  end

  test "carries its events, the class and the target" do
    html = sentence(class: "mine", writing: true, "phx-target": "#x")

    assert [_] =
             Floki.find(html, ~s(#s.mine[data-on-change="write"][data-writing][phx-target="#x"]))

    assert Floki.find(sentence(), "[data-writing]") == []
  end

  test "every optional attribute may be nil" do
    names = ~w(value title placeholder writing on_toggle ready enabled class)a
    html = sentence(Enum.map(names, &{&1, nil}))
    assert tail(html) == ""

    assert html |> Floki.find(".lui-agent-sentence-placeholder") |> Floki.text() =~
             "When something"
  end
end
