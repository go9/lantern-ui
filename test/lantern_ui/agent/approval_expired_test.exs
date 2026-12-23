defmodule LanternUI.Agent.ApprovalExpiredTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]
  import LanternUI.Agent.ApprovalExpired

  @attrs [
    state: nil,
    reason: nil,
    note: nil,
    expires_at: nil,
    on_submit: nil,
    approve: nil,
    decline: nil,
    retry: nil,
    undo: nil,
    focus_next: nil,
    class: nil
  ]

  # Every optional attribute that a test leaves out is nil.
  defp html(assigns) do
    assigns = Map.new(__changed__: nil, attrs: Keyword.merge(@attrs, assigns))

    ~H"""
    <.approval_expired id="a" title="Send the order?" {@attrs}>12 tubs</.approval_expired>
    """
    |> rendered_to_string()
    |> Floki.parse_fragment!()
  end

  defp words(html, selector),
    do: html |> Floki.find(selector) |> Floki.text(sep: " ") |> String.split() |> Enum.join(" ")

  defp answers(html), do: Floki.attribute(html, "button[type=submit][name=answer]", "value")
  defp in_seconds(seconds), do: DateTime.add(DateTime.utc_now(), seconds)

  test "every button is a submit button with its own answer" do
    assert answers(html([])) == ~w(decline approve)

    for state <- ~w(expired timed_out failed),
        do: assert(answers(html(state: state)) == ["retry"])

    assert answers(html(state: "approved")) == []
    assert answers(html(state: "approved", undo: "Undo")) == ["undo"]
    assert Floki.attribute(html(on_submit: "go"), "form", "phx-submit") == ["go"]
  end

  test "an answer never ends up in an address" do
    assert Floki.attribute(html([]), "form", "method") == ["post"]
  end

  test "the title is on the card and names the form" do
    assert words(html([]), "h3") == "Send the order?"
    assert Floki.attribute(html(state: "approved"), "form", "aria-label") == ["Send the order?"]
  end

  test "the button of a lapsed request fits the state, and can be changed" do
    for {state, text} <- [{"expired", "Ask again"}, {"timed_out", "Resume"}, {"failed", "Retry"}] do
      assert words(html(state: state), "button") == text
      assert words(html(state: state, retry: "Once more"), "button") == "Once more"
    end
  end

  test "nothing can be pressed while it is sent" do
    html = html(state: "sending", note: "Sending order…")
    assert [_, _] = Floki.find(html, "button[disabled]")
    assert words(html, ".lui-agent-expired-foot > :first-child") == "Sending order…"
  end

  test "the countdown is there while it waits, and nowhere else" do
    html = html(expires_at: in_seconds(100))
    # Some seconds late on a busy machine.
    assert words(html, ".lui-agent-timer") =~ ~r/^1:(40|3\d)$/

    for state <- ~w(sending expired timed_out failed approved),
        do:
          assert(
            Floki.find(html(state: state, expires_at: in_seconds(9)), ".lui-agent-timer") == []
          )
  end

  test "it stands at zero after the deadline, until the server says that it expired" do
    html = html(expires_at: in_seconds(-60))
    assert words(html, ".lui-agent-timer") == "0:00"
    assert answers(html) == ~w(decline approve)
  end

  test "screen readers hear each state, with what went wrong" do
    news = &words(html(&1), "[role=status]")
    assert news.([]) == "Waiting for an answer."
    assert news.(expires_at: in_seconds(330)) == "Waiting for an answer. Expires in 5 minutes."
    assert news.(state: "sending") == "Sending…"
    assert news.(state: "expired", reason: "Nobody answered") == "Expired. Nobody answered"
    assert news.(state: "timed_out") == "Timed out"
    assert news.(state: "approved") == "Approved"
    assert news.(state: "declined", note: "Declined the order") == "Declined the order"
  end

  test "the time that is left is not said again with every patch" do
    at = in_seconds(90)
    status = Floki.find(html(expires_at: at), "[role=status] [phx-update=ignore]")
    assert [id] = Floki.attribute(status, "id")
    assert id =~ to_string(DateTime.to_unix(at))
  end

  test "the strip says why, and later what went wrong" do
    assert Floki.find(html([]), ".lui-agent-expired-strip") == []
    assert words(html(reason: "Low stock"), ".lui-agent-expired-strip") == "Why · Low stock"

    assert words(html(state: "failed", reason: "No reply"), ".lui-agent-expired-strip") ==
             "Failed · No reply"
  end

  test "one line is left when it is over" do
    html = html(state: "declined", note: "Declined the order")
    assert words(html, ".lui-agent-expired-over") == "Declined the order"
    refute words(html, "form") =~ "12 tubs"
  end

  test "the key on Approve is there while Enter approves" do
    assert words(html([]), "button[value=approve][aria-keyshortcuts=Enter] kbd") == "⏎"
    for state <- ~w(sending expired), do: assert(Floki.find(html(state: state), "kbd") == [])
  end

  test "the card itself can take the focus, without a tab stop" do
    assert Floki.attribute(html(focus_next: "composer"), "form", "tabindex") == ["-1"]

    assert Floki.attribute(html(focus_next: "composer"), "form", "data-focus-next") == [
             "composer"
           ]
  end
end
