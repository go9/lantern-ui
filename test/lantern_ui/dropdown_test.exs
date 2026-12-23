defmodule LanternUI.DropdownTest do
  use ExUnit.Case, async: true

  use Phoenix.Component
  import ExUnit.CaptureLog
  import LanternUI.Components.Dropdown
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  defp parse(rendered), do: rendered |> rendered_to_string() |> Floki.parse_fragment!()
  defp root(doc, name), do: Floki.attribute(doc, "#d", name)
  defp item(doc, name), do: Floki.attribute(doc, "[role^=menuitem]", name)

  describe "dropdown/1" do
    test "is a labelled button with a hidden list" do
      assigns = %{}

      doc =
        parse(~H"""
        <.dropdown id="d" label="Actions" class="wide" data-x="1">
          <.dropdown_button>Go</.dropdown_button>
        </.dropdown>
        """)

      assert root(doc, "phx-hook") == ["LanternDropdown"]
      assert root(doc, "data-placement") == ["bottom-start"]
      assert root(doc, "data-x") == ["1"]

      button = Floki.find(doc, "[data-part=trigger] > button")
      assert Floki.text(button) =~ "Actions"
      assert Floki.attribute(button, "type") == ["button"]
      assert Floki.attribute(button, "aria-haspopup") == ["menu"]
      assert Floki.attribute(button, "aria-expanded") == ["false"]
      assert Floki.attribute(button, "disabled") == []

      list = Floki.find(doc, "[role=menu]")
      assert Floki.attribute(list, "class") == ["lui-dropdown-menu wide"]
      assert Floki.attribute(list, "hidden") != []
      assert Floki.text(list) =~ "Go"
    end

    # It has no role, so it may not carry these.
    test "the element around the button has no menu attributes" do
      assigns = %{}
      doc = parse(~H|<.dropdown id="d" label="Actions">x</.dropdown>|)

      for name <- ~w(role aria-haspopup aria-expanded aria-controls),
          do: assert(Floki.attribute(doc, "[data-part=trigger]", name) == [], name)
    end

    test "disabled and placement" do
      assigns = %{}
      doc = parse(~H|<.dropdown id="d" label="A" disabled placement="top-end">x</.dropdown>|)
      assert Floki.attribute(doc, "[data-part=trigger] > button", "disabled") != []
      assert root(doc, "data-placement") == ["top-end"]
    end

    test "a button without a label has a name" do
      assigns = %{none: nil}
      doc = parse(~H|<.dropdown id="d" label={@none}>x</.dropdown>|)
      assert Floki.attribute(doc, "[data-part=trigger] > button", "aria-label") == ["Actions"]
      doc = parse(~H|<.dropdown id="d" label="Sort">x</.dropdown>|)
      assert Floki.attribute(doc, "[data-part=trigger] > button", "aria-label") == []
    end

    test "the toggle slot replaces the button" do
      assigns = %{}
      doc = parse(~H|<.dropdown id="d" label="No"><:toggle><b>Mine</b></:toggle>x</.dropdown>|)
      assert [_] = Floki.find(doc, "[data-part=trigger] > b")
      assert Floki.find(doc, "button") == []
    end

    test "toggle_class still works, with a warning" do
      :persistent_term.erase({LanternUI.Deprecated, {:dropdown, :toggle_class}})

      log =
        capture_log(fn ->
          assigns = %{}
          doc = parse(~H|<.dropdown id="d" label="A" toggle_class="mine">x</.dropdown>|)
          assert Floki.attribute(doc, "button", "class") == ["lui-btn mine"]
        end)

      assert log =~ "dropdown/1 toggle_class is deprecated"
    end
  end

  describe "items" do
    test "a button and a link are menu items outside the tab order" do
      assigns = %{}

      for doc <- [
            parse(~H|<.dropdown_button class="x" phx-click="go">Go</.dropdown_button>|),
            parse(~H|<.dropdown_link class="x" phx-click="go" navigate="/x">Go</.dropdown_link>|)
          ] do
        assert item(doc, "tabindex") == ["-1"]
        assert item(doc, "class") == ["lui-dropdown-item x"]
        assert item(doc, "phx-click") == ["go"]
        for name <- ~w(disabled data-disabled data-danger), do: assert(item(doc, name) == [])
      end

      doc = parse(~H|<.dropdown_button>Go</.dropdown_button>|)
      assert item(doc, "type") == ["button"]
    end

    test "color danger marks both" do
      assigns = %{}

      for doc <- [
            parse(~H|<.dropdown_button color="danger">Go</.dropdown_button>|),
            parse(~H|<.dropdown_link color="danger" href="/x">Go</.dropdown_link>|),
            parse(~H|<.dropdown_link color="danger" href="/x" disabled>Go</.dropdown_link>|),
            parse(~H|<.dropdown_button data-danger>Go</.dropdown_button>|)
          ],
          do: assert(item(doc, "data-danger") != [])
    end

    test "navigate, patch and href" do
      assigns = %{}

      for {doc, kind} <- [
            {parse(~H|<.dropdown_link navigate="/x">Go</.dropdown_link>|), ["redirect"]},
            {parse(~H|<.dropdown_link patch="/x">Go</.dropdown_link>|), ["patch"]},
            {parse(~H|<.dropdown_link href="/x">Go</.dropdown_link>|), []}
          ] do
        assert item(doc, "href") == ["/x"]
        assert item(doc, "data-phx-link") == kind
      end

      doc = parse(~H|<.dropdown_link href="/x" method="delete">Go</.dropdown_link>|)
      assert item(doc, "data-method") == ["delete"]
    end

    test "a choice has the role, the state and room for a check mark" do
      assigns = %{nothing: nil}
      doc = parse(~H|<.dropdown_button checked keep_open>A</.dropdown_button>|)
      assert item(doc, "role") == ["menuitemcheckbox"]
      assert item(doc, "aria-checked") == ["true"]
      assert item(doc, "data-keep-open") != []

      doc = parse(~H|<.dropdown_button checked={false} radio>A</.dropdown_button>|)
      assert item(doc, "role") == ["menuitemradio"]
      assert item(doc, "aria-checked") == ["false"]
      assert item(doc, "data-keep-open") == []
      assert [_] = Floki.find(doc, ".lui-dropdown-check")

      doc =
        parse(
          ~H|<.dropdown_button checked={@nothing} radio={@nothing} keep_open={@nothing}>A</.dropdown_button>|
        )

      assert item(doc, "role") == ["menuitem"]
      assert item(doc, "aria-checked") == []
      assert Floki.find(doc, "svg") == []
    end

    test "disabled with a reason: reachable, says why, does nothing" do
      assigns = %{nothing: nil}

      for doc <- [
            parse(
              ~H|<.dropdown_button disabled disabled_reason="Only owners." phx-click="x">Go</.dropdown_button>|
            ),
            parse(
              ~H|<.dropdown_link disabled disabled_reason="Only owners." href="/x">Go</.dropdown_link>|
            )
          ] do
        assert item(doc, "aria-disabled") == ["true"]
        assert Floki.text(doc) =~ "Only owners."
        for name <- ~w(disabled data-disabled phx-click href), do: assert(item(doc, name) == [])
      end

      doc =
        parse(
          ~H|<.dropdown_button disabled={@nothing} disabled_reason="No.">Go</.dropdown_button>|
        )

      refute Floki.text(doc) =~ "No."
      doc = parse(~H|<.dropdown_button disabled disabled_reason={@nothing}>Go</.dropdown_button>|)
      assert item(doc, "disabled") != []
    end

    test "disabled" do
      assigns = %{}
      doc = parse(~H|<.dropdown_button disabled>Go</.dropdown_button>|)
      assert item(doc, "disabled") != []

      # An `a` has no native disabled: without a target there is nothing to follow.
      doc = parse(~H|<.dropdown_link navigate="/x" class="x" disabled>Go</.dropdown_link>|)
      assert Floki.text(doc) =~ "Go"
      assert item(doc, "class") == ["lui-dropdown-item x"]
      assert item(doc, "aria-disabled") == ["true"]
      assert item(doc, "data-disabled") != []
      assert item(doc, "tabindex") == ["-1"]
      for name <- ~w(href data-phx-link), do: assert(item(doc, name) == [])
    end

    test "a disabled link does nothing" do
      assigns = %{}

      doc =
        parse(~H"""
        <.dropdown_link id="go" title="Not yet" data-x="1" phx-click="go" target="_blank" disabled>
          Go
        </.dropdown_link>
        """)

      for name <- ~w(phx-click target), do: assert(item(doc, name) == [])

      for {name, value} <- [id: "go", title: "Not yet", "data-x": "1"],
          do: assert(item(doc, to_string(name)) == [value])
    end
  end

  test "header, separator and custom are not menu items" do
    assigns = %{}

    doc =
      parse(~H"""
      <.dropdown_header class="x" id="h">report.pdf</.dropdown_header>
      <.dropdown_separator class="x" id="s" />
      <.dropdown_custom class="x" id="c">Signed in as Priya</.dropdown_custom>
      """)

    assert Floki.attribute(doc, "#h", "class") == ["lui-dropdown-header x"]
    assert Floki.attribute(doc, "#s", "class") == ["lui-dropdown-separator x"]
    assert Floki.attribute(doc, "#s", "role") == ["separator"]
    assert Floki.attribute(doc, "#c", "class") == ["lui-dropdown-custom x"]
    assert Floki.text(doc) =~ ~r/report.pdf.*Signed in as Priya/s
    assert Floki.find(doc, "[role^=menuitem]") == []
  end
end
