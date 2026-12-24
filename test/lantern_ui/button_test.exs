defmodule LanternUI.ButtonTest do
  use ExUnit.Case, async: true

  use Phoenix.Component
  import LanternUI.Components.Button
  alias LanternUI.Components.Button
  import Phoenix.LiveViewTest, only: [render_component: 2, rendered_to_string: 1]

  defp parse(rendered), do: rendered |> rendered_to_string() |> Floki.parse_fragment!()
  defp html_attr(doc, selector \\ ".lui-btn", name), do: doc |> Floki.attribute(selector, name)

  test "is a plain outline button by default" do
    assigns = %{}
    doc = parse(~H"<.button>Save</.button>")

    assert [{"button", _, _}] = doc
    assert html_attr(doc, "data-variant") == ["outline"]
    assert html_attr(doc, "data-color") == ["primary"]
    assert html_attr(doc, "data-size") == ["md"]
    assert Floki.text(doc) =~ "Save"

    for name <- ~w(disabled aria-pressed aria-label type), do: assert(html_attr(doc, name) == [])
  end

  test "a count sits at the corner and in the name" do
    assigns = %{}
    doc = parse(~H|<.button size="icon" label="Messages" count={3}>i</.button>|)
    assert html_attr(doc, "aria-label") == ["Messages, 3"]
    assert doc |> Floki.find(".lui-btn > .lui-btn-count") |> Floki.text() == "3"
    # The tooltip says the name alone.
    assert doc |> Floki.find("[role=tooltip]") |> Floki.text() |> String.trim() == "Messages"

    assert parse(~H|<.button count={120}>Inbox</.button>|) |> Floki.text() =~ "99+"

    for none <- [0, nil] do
      assigns = %{none: none}
      doc = parse(~H|<.button label="Messages" count={@none}>i</.button>|)
      assert Floki.find(doc, ".lui-btn-count") == []
      assert html_attr(doc, "aria-label") == ["Messages"]
    end
  end

  test "variant, color, size and class reach the element" do
    assigns = %{}

    doc =
      parse(~H"""
      <.button variant="solid" color="danger" size="sm" class={["wide", nil]}>Delete</.button>
      """)

    assert html_attr(doc, "data-variant") == ["solid"]
    assert html_attr(doc, "data-color") == ["danger"]
    assert html_attr(doc, "data-size") == ["sm"]
    assert html_attr(doc, "class") == ["lui-btn wide"]
  end

  test "with phx-click it does not submit the form around it, unless it says so" do
    assigns = %{off: nil}
    type = fn doc -> html_attr(parse(doc), ".lui-btn", "type") end

    assert type.(~H|<.button phx-click="add">Add</.button>|) == ["button"]
    assert type.(~H|<.button phx-click="add" type={nil}>Add</.button>|) == ["button"]
    assert type.(~H|<.button phx-click="add" type="submit">Add</.button>|) == ["submit"]
    assert type.(~H|<.button phx-click="add" type="reset">Add</.button>|) == ["reset"]
    assert type.(~H|<.button phx-click={@off}>Save</.button>|) == []
    assert type.(~H|<.button navigate="/x" phx-click="add">Go</.button>|) == []

    # Off with a reason: there is no submit to stand in for.
    doc = parse(~H|<.button phx-click="add" disabled disabled_reason="No.">Add</.button>|)
    assert html_attr(doc, ".lui-btn", "type") == ["button"]
    assert Floki.find(doc, "button[hidden]") == []
  end

  test "native button attributes are accepted and passed on" do
    assigns = %{}

    doc =
      parse(~H"""
      <.button type="button" form="f" formnovalidate popovertarget="help" popovertargetaction="show">
        Help
      </.button>
      """)

    assert html_attr(doc, "type") == ["button"]
    assert html_attr(doc, "form") == ["f"]
    assert html_attr(doc, "formnovalidate") != []
    assert html_attr(doc, "popovertarget") == ["help"]
    assert html_attr(doc, "popovertargetaction") == ["show"]
  end

  describe "links" do
    test "navigate, patch and href render a link" do
      assigns = %{}

      for {doc, kind} <- [
            {parse(~H|<.button navigate="/x">Go</.button>|), ["redirect"]},
            {parse(~H|<.button patch="/x">Go</.button>|), ["patch"]},
            {parse(~H|<.button href="/x">Go</.button>|), []}
          ] do
        assert Floki.find(doc, "button") == []
        assert html_attr(doc, "a.lui-btn", "href") == ["/x"]
        assert html_attr(doc, "data-phx-link") == kind
        assert html_attr(doc, "aria-disabled") == []
      end
    end

    test "a link looks like the button with the same attributes" do
      for disabled <- [nil, false, true] do
        assigns = %{disabled: disabled}

        doc =
          parse(~H"""
          <.button
            navigate="/x"
            variant="soft"
            color="info"
            size="lg"
            label="Go on"
            class="wide"
            id="go"
            disabled={@disabled}
          >
            Go
          </.button>
          """)

        for {name, value} <- [
              {"data-variant", "soft"},
              {"data-color", "info"},
              {"data-size", "lg"},
              {"aria-label", "Go on"},
              {"class", "lui-btn wide"},
              {"id", "go"}
            ],
            do: assert(html_attr(doc, name) == [value])
      end
    end

    # Pointer events are off, but a screen reader can still follow an href.
    test "a disabled link has no target, is announced and is not a tab stop" do
      assigns = %{}

      for doc <- [
            parse(~H|<.button navigate="/x" disabled>Go</.button>|),
            parse(~H|<.button navigate="/x" disabled size="icon" label="Go">x</.button>|)
          ] do
        assert [_] = Floki.find(doc, "a.lui-btn")
        assert html_attr(doc, "href") == []
        assert html_attr(doc, "data-phx-link") == []
        assert html_attr(doc, "role") == ["link"]
        assert html_attr(doc, "aria-disabled") == ["true"]
        assert html_attr(doc, "data-disabled") != []
      end
    end

    test "a disabled link has no events left for a script to fire" do
      assigns = %{}

      doc =
        parse(
          ~H|<.button href="#" disabled id="go" phx-click="go" phx-value-id="1" onclick="go()">Go</.button>|
        )

      assert html_attr(doc, "id") == ["go"]
      for name <- ~w(phx-click phx-value-id onclick), do: assert(html_attr(doc, name) == [])
    end
  end

  test "disabled sets the native attribute, with and without a tooltip" do
    assigns = %{}

    for doc <- [
          parse(~H|<.button disabled>Save</.button>|),
          parse(~H|<.button disabled size="icon" label="Save">x</.button>|)
        ] do
      assert html_attr(doc, "button.lui-btn", "disabled") != []
    end
  end

  describe "disabled_reason" do
    test "stays in the tab order, does nothing, and says why" do
      assigns = %{}

      doc =
        parse(~H"""
        <.button
          disabled
          disabled_reason="Only owners."
          type="submit"
          phx-click="go"
          name="a"
          form="f"
          id="b"
          data-x="1"
        >
          Go
        </.button>
        """)

      for {name, value} <- [
            {"type", "button"},
            {"aria-disabled", "true"},
            {"id", "b"},
            {"data-x", "1"}
          ],
          do: assert(html_attr(doc, "button.lui-btn", name) == [value])

      for name <- ~w(disabled phx-click name form),
          do: assert(html_attr(doc, "button.lui-btn", name) == [])

      assert doc |> Floki.find("[role=tooltip]") |> Floki.text() =~ "Only owners."
      # Enter in a field presses the first submit button of its form, and this one is off.
      assert html_attr(doc, "button[hidden]", "form") == ["f"]
      assert html_attr(doc, "button[hidden]", "disabled") != []
    end

    test "on a link and on an icon, whose tooltip keeps the name" do
      assigns = %{}
      doc = parse(~H|<.button navigate="/x" disabled disabled_reason="No.">Go</.button>|)
      assert html_attr(doc, "a.lui-btn", "tabindex") == ["0"]
      assert html_attr(doc, "a.lui-btn", "href") == []

      doc =
        parse(
          ~H|<.button type="button" size="icon" label="Pin" disabled disabled_reason="No.">x</.button>|
        )

      assert doc |> Floki.find("[role=tooltip] span") |> Enum.map(&Floki.text/1) == [
               "Pin:",
               "No."
             ]

      assert Floki.find(doc, "button[hidden]") == []
    end

    test "counts only while disabled" do
      assigns = %{nothing: nil}

      doc =
        parse(~H|<.button disabled={@nothing} disabled_reason="No." phx-click="go">Go</.button>|)

      assert html_attr(doc, "phx-click") == ["go"]
      assert html_attr(doc, "aria-disabled") == []
      assert Floki.find(doc, "[role=tooltip]") == []

      doc = parse(~H|<.button disabled disabled_reason={@nothing}>Go</.button>|)
      assert html_attr(doc, "disabled") != []
    end
  end

  describe "label and kbd" do
    test "on an icon size the label is the name and the tooltip, with the shortcut" do
      assigns = %{}
      doc = parse(~H|<.button size="icon-sm" label="Filter" kbd="F">x</.button>|)

      assert html_attr(doc, "aria-label") == ["Filter"]
      assert doc |> Floki.find("[role=tooltip]") |> Floki.text() =~ ~r/Filter\s*F/
      assert Floki.find(doc, ".lui-btn kbd") == []
    end

    test "an aria-label is written once" do
      assigns = %{}

      for button <- [
            ~H|<.button aria-label="Go">x</.button>|,
            ~H|<.button aria-label="Go" href="/">x</.button>|,
            ~H|<.button aria-label="Go" href="/" disabled>x</.button>|
          ] do
        assert button |> rendered_to_string() |> String.split("aria-label=") |> length() == 2
      end
    end

    test "on a text size the shortcut follows the text and is not read out" do
      assigns = %{}
      doc = parse(~H|<.button label="Approve ticket" kbd="A">Approve</.button>|)

      assert html_attr(doc, "aria-label") == ["Approve ticket"]
      assert Floki.find(doc, "[role=tooltip]") == []
      assert html_attr(doc, ".lui-btn > kbd", "aria-hidden") == ["true"]
      assert doc |> Floki.find(".lui-btn > kbd") |> Floki.text() == "A"
    end

    test "an icon size without a label has no tooltip" do
      assigns = %{}
      doc = parse(~H|<.button size="icon" aria-label="Filter" kbd="F">x</.button>|)

      assert html_attr(doc, "aria-label") == ["Filter"]
      assert Floki.find(doc, "[role=tooltip], kbd") == []
    end
  end

  describe "saved" do
    defp save(assigns) do
      ~H"""
      <form id="f" phx-submit="save">
        <Button.button saved={@saved} disabled={@disabled} phx-value-x="1">Save</Button.button>
      </form>
      """
    end

    defp save_button(assigns),
      do: %{saved: false, disabled: false} |> Map.merge(assigns) |> save() |> parse()

    test "the answer lies over the text, and only the text is the name" do
      doc = save_button(%{saved: true})
      assert Floki.attribute(doc, "button", "data-saved") == ["true"]
      assert Floki.attribute(save_button(%{}), "button", "data-saved") == ["false"]

      assert ["Save", "", "Saved"] =
               doc
               |> Floki.find(".lui-btn-answer > span")
               |> Enum.map(&String.trim(Floki.text(&1)))

      assert doc |> Floki.find(".lui-btn-answer > [aria-hidden=true]") |> length() == 2
    end

    test "a screen reader gets an empty status beside it, which a patch leaves alone" do
      doc = save_button(%{saved: true})
      [id] = Floki.attribute(doc, "button", "id")
      assert Floki.attribute(doc, "[role=status]", "id") == [id <> "-status"]
      assert Floki.attribute(doc, "[role=status]", "phx-update") == ["ignore"]
      assert doc |> Floki.find("[role=status]") |> Floki.text() |> String.trim() == ""
    end

    test "while it is off it keeps the focus, and nothing submits" do
      doc = save_button(%{disabled: true})
      assert [button] = Floki.find(doc, "button:not([hidden])")
      assert Floki.attribute(button, "disabled") == []
      assert Floki.attribute(button, "aria-disabled") == ["true"]
      assert Floki.attribute(button, "type") == ["button"]
      assert Floki.attribute(button, "phx-hook") == ["LanternSave"]
      # After the button: one before it would make LiveView move the button, without its focus.
      assert Floki.attribute(doc, ".lui-btn + button[type=submit][hidden]", "disabled") == [
               "disabled"
             ]
    end

    test "it needs no phx-disable-with, whose text would replace the check mark" do
      assigns = %{}
      doc = parse(~H|<Button.button saved={false} phx-disable-with="Saving">Save</Button.button>|)
      assert Floki.attribute(doc, "button", "phx-disable-with") == []
    end

    test "without saved, on a link and on an icon there is nothing of it" do
      assigns = %{}
      link = ~H|<Button.button saved={true} href="/">Go</Button.button>|
      icon = ~H|<Button.button saved={true} size="icon" aria-label="Save">x</Button.button>|

      for html <- [save(%{saved: nil, disabled: true}), link, icon] do
        doc = parse(html)
        assert Floki.find(doc, ".lui-btn-answer, [role=status], [phx-hook], [data-saved]") == []
      end
    end

    test "your own id stays" do
      assigns = %{}
      doc = parse(~H|<Button.button saved={false} id="mine">Save</Button.button>|)

      assert Floki.attribute(doc, "button", "id") == ["mine"]
    end
  end

  test "pressed and reveal make a toggle that shows on hover" do
    for pressed <- [true, false] do
      assigns = %{pressed: pressed}
      doc = parse(~H|<.button pressed={@pressed} reveal>Pin</.button>|)

      assert html_attr(doc, "aria-pressed") == [to_string(pressed)]
      assert html_attr(doc, "class") == ["lui-btn lui-reveal"]
    end
  end

  # Callers pass `disabled={@x && ...}`, which can be nil. The types do not stop that.
  for {name, %{attrs: attrs}} <- Button.__components__(),
      %{required: false, type: type, name: attr} <- attrs,
      type != :global do
    test "#{name} renders with #{attr}={nil}, as a button, a link and an icon" do
      slot = [%{__slot__: :inner_block, inner_block: fn _, _ -> "Save" end}]

      for base <- [%{}, %{href: "/x"}, %{size: "icon", label: "Save", kbd: "S"}] do
        assigns = Map.merge(base, %{unquote(attr) => nil, inner_block: slot})
        assert render_component(&(Button.unquote(name) / 1), assigns) =~ "Save"
      end
    end
  end

  test "button_group is a named group around its buttons" do
    assigns = %{}

    doc =
      parse(~H"""
      <.button_group aria-label="History" class="end" id="history">
        <.button>Undo</.button>
      </.button_group>
      """)

    assert html_attr(doc, "#history", "role") == ["group"]
    assert html_attr(doc, "#history", "aria-label") == ["History"]
    assert html_attr(doc, "#history", "class") == ["lui-btn-group end"]
    assert [_] = Floki.find(doc, "#history > button.lui-btn")
  end
end
