defmodule LanternUI.Agent.CredentialSetupTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]
  import LanternUI.Agent.CredentialSetup

  @secret "xoxb-000000-scoopOpsSecret3f9a"

  # Every optional attribute that a test leaves out is nil.
  defp html(assigns \\ []) do
    assigns =
      Enum.into(assigns, %{
        __changed__: nil,
        state: nil,
        note: nil,
        submit: nil,
        on_submit: nil,
        error: nil,
        ending: nil
      })

    ~H"""
    <.credential_setup
      id="chat"
      title="Connect chat"
      state={@state}
      note={@note}
      submit={@submit}
      on_submit={@on_submit}
      class={nil}
    >
      <:link href="https://example.com">Open chat</:link>
      <:field
        name="bot_token"
        label="Bot token"
        prefix="xoxb-"
        error={@error}
        ending={@ending}
        hint={nil}
        placeholder={nil}
        pattern={nil}
      />
      <:field name="secret" label="Signing secret" pattern="[a-f0-9]{32}" placeholder="32 characters" />
    </.credential_setup>
    """
    |> rendered_to_string()
    |> Floki.parse_fragment!()
  end

  defp open?(html, part), do: Floki.attribute(html, "#chat-#{part}", "data-open") == ["true"]

  defp actions(html),
    do: Floki.attribute(html, "button[type=submit][name=action]", "value")

  test "a form with a labelled field for each key" do
    html = html(on_submit: "connect")
    assert Floki.attribute(html, "form", "phx-submit") == ["connect"]
    assert Floki.attribute(html, "input", "name") == ~w(bot_token secret)
    assert Floki.attribute(html, "label", "for") == Floki.attribute(html, "input", "id")
    assert Floki.attribute(html, "input", "placeholder") == ["xoxb-…", "32 characters"]
    assert Floki.attribute(html, "input", "autocomplete") == ~w(off off)
    assert open?(html, "form") and not open?(html, "saved")
    [title] = Floki.attribute(html, "form", "aria-labelledby")
    assert html |> Floki.find("##{title}") |> Floki.text() == "Connect chat"
    assert html |> Floki.find("button[type=submit]") |> Floki.text() |> String.trim() == "Connect"
  end

  test "no key ever comes back to the page" do
    for state <- ~w(editing checking connected) do
      html = html(state: state, ending: @secret)
      assert Floki.find(html, "input[value]") == []
      raw = Floki.raw_html(html)
      refute raw =~ "scoopOps"
      assert raw =~ "3f9a"
      refute raw =~ "t3f9a"
    end
  end

  test "connected folds the form away and offers to replace the keys" do
    html = html(state: "connected", ending: "3f9a")
    assert open?(html, "saved") and not open?(html, "form")
    assert actions(html) == ["replace"]
    assert html |> Floki.find("dd") |> hd() |> Floki.text() =~ ~r/ends in\s*xoxb-•+3f9a/u
    assert Floki.find(html, "a") == []
  end

  test "keys that are saved can be kept" do
    assert actions(html()) == []
    assert actions(html(ending: "3f9a")) == ["cancel"]
  end

  test "nothing can be changed while the keys are tried" do
    html = html(state: "checking", note: "Asking…", ending: "3f9a")
    assert [_, _] = Floki.find(html, "input[readonly]")
    assert Floki.find(html, "button[type=submit]:not([disabled])") == []
    assert html |> Floki.find("[role=status]") |> Floki.text() |> String.trim() == "Asking…"
    assert Floki.find(html(), "input[readonly], button[disabled]") == []
  end

  test "an error belongs to its field" do
    html = html(error: "Copy the bot token")
    assert Floki.attribute(html, "[aria-invalid]", "name") == ["bot_token"]
    assert Floki.attribute(html, "[aria-invalid]", "aria-describedby") == ["chat-bot_token-note"]
    assert html |> Floki.find("#chat-bot_token-note") |> Floki.text() =~ "Copy the bot token"
    assert Floki.find(html(), "[aria-invalid], .lui-agent-credential-error") == []
  end

  test "the browser learns what each key looks like" do
    assert Floki.attribute(html(), ".lui-agent-credential-key", "data-prefix") == ["xoxb-"]

    assert Floki.attribute(html(), ".lui-agent-credential-key", "data-pattern") == [
             "[a-f0-9]{32}"
           ]
  end
end
