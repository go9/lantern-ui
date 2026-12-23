defmodule LanternUI.CopyButtonTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]
  import LanternUI.Components.CopyButton

  defp parse(rendered), do: rendered |> rendered_to_string() |> Floki.parse_fragment!()

  defp attribute(html, selector, name),
    do: html |> Floki.attribute(selector, name) |> List.first()

  test "without text it is an icon with a name, a tooltip and a place to say Copied" do
    assigns = %{}
    html = parse(~H|<.copy_button id="c" value="ORD-1047" label="Copy order number" size="sm" />|)

    assert attribute(html, "#c", "data-value") == "ORD-1047"
    assert attribute(html, "button", "aria-label") == "Copy order number"
    assert attribute(html, "button", "data-size") == "icon-sm"
    assert attribute(html, "button", "type") == "button"
    assert Floki.find(html, "[role=tooltip]") |> Floki.text() =~ "Copy order number"
    assert Floki.find(html, "[role=status]") |> Floki.text() == ""
  end

  test "with text it is a normal button" do
    assigns = %{}
    html = parse(~H|<.copy_button value="x" variant="outline">Copy link</.copy_button>|)
    assert attribute(html, "button", "aria-label") == nil
    assert attribute(html, "button", "data-size") == "md"
    assert attribute(html, "button", "data-variant") == "outline"
    assert Floki.find(html, "button") |> Floki.text() =~ "Copy link"
  end

  test "a field shows the text, and the button says what it copies" do
    assigns = %{}
    html = parse(~H|<.copy_field id="f" label="Invite link" value="https://a.test" prompt="$" />|)

    assert Floki.find(html, "code") |> Floki.text() == "https://a.test"
    assert attribute(html, "#f", "aria-label") == "Invite link"
    assert Floki.find(html, ".lui-label") |> Floki.text() == "Invite link"
    assert attribute(html, ".lui-copy", "data-value") == "https://a.test"
    assert attribute(html, "button", "aria-label") == "Copy Invite link"
    assert attribute(html, ".lui-copy-prompt", "aria-hidden") == "true"
    assert attribute(html, "#f", "phx-hook") == nil
  end

  test "a secret is not shown, only in the button that copies it" do
    assigns = %{}
    html = parse(~H|<.copy_field value="sk_live_1" secret />|)

    refute Floki.text(html) =~ "sk_live_1"
    assert Floki.find(html, "code") |> Floki.text() =~ "Hidden"
    assert Floki.attribute(html, "button", "aria-label") == ["Show", "Copy"]
    assert Floki.attribute(html, "button", "aria-pressed") == ["false"]
    assert attribute(html, "[data-value]", "data-value") == "sk_live_1"
  end

  test "a secret can be shown when there is a value or an event, and only then" do
    for {secret, off} <- [{[value: "k"], []}, {[on_reveal: "reveal"], []}, {[value: nil], [""]}] do
      assigns = %{secret: Map.new(secret)}
      html = parse(~H|<.copy_field secret {@secret} />|)

      assert html |> Floki.attribute("[data-part=show]", "disabled") |> Enum.map(fn _ -> "" end) ==
               off
    end
  end

  test "every optional attribute can be nil" do
    assigns = %{nothing: nil}

    html =
      parse(~H"""
      <.copy_button value="x" label={@nothing} size={@nothing} id={@nothing} class={@nothing} />
      <.copy_field
        value="x"
        label={@nothing}
        prompt={@nothing}
        secret={@nothing}
        id={@nothing}
        class={@nothing}
      />
      """)

    assert Floki.attribute(html, "button", "aria-label") == ["Copy", "Copy"]
  end

  test "without a value the buttons are off, and nothing says undefined" do
    assigns = %{nothing: nil}

    html =
      parse(~H"""
      <.copy_button value={@nothing} />
      <.copy_field value={@nothing} secret />
      """)

    assert Floki.attribute(html, "[data-value]", "data-value") == []
    assert length(Floki.find(html, "button:not([disabled])")) == 0
    assert length(Floki.find(html, "button")) == 3
  end

  test "the eye is crossed out while the secret shows" do
    assigns = %{}
    html = parse(~H|<.copy_field value="sk_live_1" secret />|)
    assert length(Floki.find(html, "[data-part=show] svg")) == 2
  end

  test "with on_reveal the page has no value, but both buttons work" do
    assigns = %{}
    html = parse(~H|<.copy_field label="Password" on_reveal="reveal" phx-value-id="7" />|)

    assert attribute(html, "[phx-hook=LanternSecret]", "data-reveal") == "reveal"
    assert attribute(html, "[phx-hook=LanternSecret]", "phx-value-id") == "7"
    assert attribute(html, ".lui-copy", "data-value") == ""
    assert Floki.attribute(html, "button", "disabled") == []
  end

  test "show_secret goes to the browser and leaves no trace in the assigns" do
    socket = LanternUI.show_secret(%Phoenix.LiveView.Socket{}, "new-key", "sk_1")

    assert socket.private.live_temp.push_events == [
             ["lantern:secret", %{id: "new-key", value: "sk_1"}]
           ]

    refute inspect(socket.assigns) =~ "sk_1"
  end

  test "a secret_dialog closes only with its button" do
    assigns = %{}

    html =
      parse(~H"""
      <LanternUI.Components.SecretDialog.secret_dialog id="new-key" title="Copy your key">
        Only once.
      </LanternUI.Components.SecretDialog.secret_dialog>
      """)

    assert Floki.find(html, "[data-prevent-closing]") != []
    assert Floki.find(html, "#new-key-secret-value[phx-update=ignore]") |> Floki.text() == ""
    assert Floki.find(html, ".lui-modal-footer button") |> Floki.text() =~ "I have copied it"
  end
end
