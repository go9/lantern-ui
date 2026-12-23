defmodule LanternUI.CommandTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [render_component: 2, rendered_to_string: 1]

  alias LanternUI.Components.Command

  defp render(fun, assigns \\ %{}) do
    fun.(Map.put(assigns, :__changed__, nil)) |> rendered_to_string()
  end

  defp palette(assigns \\ %{}) do
    render(
      fn assigns ->
        ~H"""
        <Command.command id="cmd">
          <Command.command_group label="Tickets">
            <Command.command_item value="t-1">Fix the proxy</Command.command_item>
            <Command.command_item value="t-2">Rotate the key</Command.command_item>
          </Command.command_group>
          <Command.command_separator />
          <Command.command_empty>No results</Command.command_empty>
        </Command.command>
        """
      end,
      assigns
    )
  end

  describe "root" do
    test "renders the hook, dialog chrome, and the closed default" do
      html = palette()

      assert html =~ ~s(id="cmd")
      assert html =~ ~s(class="lui-command")
      assert html =~ ~s(phx-hook="LanternCommand")
      assert html =~ ~s(data-part="backdrop")
      assert html =~ ~s(data-part="panel")
      assert html =~ ~s(data-part="input")
      assert html =~ ~s(data-part="list")
      assert html =~ ~s(role="dialog")
      assert html =~ ~s(aria-modal="true")
      assert html =~ ~s(aria-label="Command palette")
      # closed until open_dialog/1 fires
      assert html =~ "hidden"
      refute html =~ "data-open"
    end

    test "hook configuration rides on data-* with command_* event defaults" do
      html = palette()

      assert html =~ ~s(data-on-search="command_search")
      assert html =~ ~s(data-on-select="command_select")
      assert html =~ ~s(data-debounce="200")
      assert html =~ ~s(data-hotkey="k")
      for name <- ~w(esc outside select), do: assert(html =~ "data-close-on-#{name}")
    end

    test "on_tab is on the hook and named on the field" do
      html = render_component(&Command.command/1, id: "x", on_tab: "ask", inner_block: [])
      assert html =~ ~s(data-on-tab="ask")
      assert html =~ ~s(aria-keyshortcuts="Tab")
      html = render_component(&Command.command/1, id: "x", inner_block: [])
      refute html =~ "on-tab"
      refute html =~ "keyshortcuts"
    end

    test "opt-outs are absent, never a silently ignored attr" do
      html =
        render(fn assigns ->
          ~H"""
          <Command.command
            id="cmd"
            open
            hotkey={nil}
            on_search={nil}
            on_select={nil}
            debounce={50}
            close_on_esc={false}
            close_on_outside_click={false}
            close_on_select={false}
          >
            <Command.command_empty>None</Command.command_empty>
          </Command.command>
          """
        end)

      assert html =~ "data-open"
      assert html |> Floki.parse_fragment!() |> Floki.attribute("#cmd", "hidden") == []
      assert html =~ ~s(data-debounce="50")
      refute html =~ "data-close-on"
      refute html =~ "data-hotkey"
      refute html =~ "data-on-search"
      refute html =~ "data-on-select"
    end

    test "label names both the dialog and the listbox; placeholder reaches the input" do
      html =
        render(fn assigns ->
          ~H"""
          <Command.command id="cmd" label="Search tickets" placeholder="Find anything…">
            <Command.command_empty>None</Command.command_empty>
          </Command.command>
          """
        end)

      [dialog] = Floki.parse_fragment!(html) |> Floki.find(~s([role="dialog"]))
      [listbox] = Floki.parse_fragment!(html) |> Floki.find(~s([role="listbox"]))

      assert Floki.attribute(dialog, "aria-label") == ["Search tickets"]
      assert Floki.attribute(listbox, "aria-label") == ["Search tickets"]

      assert html |> Floki.parse_fragment!() |> Floki.attribute("input", "aria-label") == [
               "Search tickets"
             ]

      assert html =~ ~s(placeholder="Find anything…")
    end

    test "loading row is hidden until loading is set" do
      assert palette() =~ ~s(data-part="loading")

      assert Floki.parse_fragment!(palette()) |> Floki.find(~s([data-part="loading"][hidden])) !=
               []

      html =
        render(fn assigns ->
          ~H"""
          <Command.command id="cmd" loading>
            <Command.command_empty>None</Command.command_empty>
          </Command.command>
          """
        end)

      assert Floki.parse_fragment!(html) |> Floki.find(~s([data-part="loading"][hidden])) == []
    end

    test "a page takes the place of the field and the list" do
      html =
        render(fn assigns ->
          ~H"""
          <Command.command id="cmd">
            <Command.command_item id="ask" keep_open phx-click="ask">Ask</Command.command_item>
            <:page>
              <p>An answer</p>
            </:page>
          </Command.command>
          """
        end)
        |> Floki.parse_fragment!()

      assert html |> Floki.find("[data-part=page]") |> Floki.text() =~ "An answer"
      assert [_] = Floki.find(html, "[data-part=list][hidden] #ask[data-keep-open]")
      assert [_] = Floki.find(html, ".lui-command-header[hidden] input")
      refute palette() =~ ~s(data-part="page")
    end

    test "footer slot renders only when given" do
      refute palette() =~ "lui-command-footer"

      html =
        render(fn assigns ->
          ~H"""
          <Command.command id="cmd">
            <Command.command_empty>None</Command.command_empty>
            <:footer>↑↓ to navigate</:footer>
          </Command.command>
          """
        end)

      assert html =~ "lui-command-footer"
      assert html =~ "↑↓ to navigate"
    end
  end

  describe "global-mount safety " do
    test "renders no form element and no phx-change/phx-submit binding" do
      html = palette()

      assert Floki.parse_fragment!(html) |> Floki.find("form") == []
      refute html =~ "phx-change"
      refute html =~ "phx-submit"
      refute html =~ "phx-keyup"
    end

    test "default event names are namespaced, not generic" do
      [root] = palette() |> Floki.parse_fragment!() |> Floki.find(~s([phx-hook="LanternCommand"]))

      assert Floki.attribute(root, "data-on-search") == ["command_search"]
      assert Floki.attribute(root, "data-on-select") == ["command_select"]
      refute Floki.attribute(root, "data-on-search") == ["search"]
      refute Floki.attribute(root, "data-on-select") == ["select"]
    end
  end

  describe "consumer-driven filtering" do
    test "renders every item it is handed, in order, with no client-side matching config" do
      html = palette()

      items = Floki.parse_fragment!(html) |> Floki.find(~s([data-part="item"]))

      assert length(items) == 2
      assert html =~ "Fix the proxy"
      assert html =~ "Rotate the key"
      # No search-mode/threshold knobs: the component never decides what matches.
      refute html =~ "data-search-mode"
      refute html =~ "data-search-threshold"
    end
  end

  describe "group" do
    test "carries its label as its accessible name and auto-generates an id" do
      html = palette()
      doc = Floki.parse_fragment!(html)

      [group] = Floki.find(doc, ~s([data-part="group"]))
      [id] = Floki.attribute(group, "id")

      assert String.starts_with?(id, "lui-cmd-group-")
      assert Floki.attribute(group, "aria-label") == ["Tickets"]
      assert Floki.text(Floki.find(group, ".lui-command-group-label")) == "Tickets"
      assert Floki.attribute(group, "role") == ["group"]
    end

    test "an unlabelled group carries no accessible name" do
      html =
        render(fn assigns ->
          ~H"""
          <Command.command id="cmd">
            <Command.command_group>
              <Command.command_item value="a">A</Command.command_item>
            </Command.command_group>
          </Command.command>
          """
        end)

      [group] = Floki.parse_fragment!(html) |> Floki.find(~s([data-part="group"]))

      assert Floki.attribute(group, "aria-label") == []
      refute html =~ "lui-command-group-label"
    end

    test "an explicit id wins over the generated one" do
      html =
        render(fn assigns ->
          ~H"""
          <Command.command id="cmd">
            <Command.command_group id="grp" label="Pages">
              <Command.command_item value="a">A</Command.command_item>
            </Command.command_group>
          </Command.command>
          """
        end)

      assert html =~ ~s(id="grp")
    end
  end

  describe "item" do
    test "is an option button carrying its value and an addressable id" do
      html = palette()
      doc = Floki.parse_fragment!(html)

      [first, _second] = Floki.find(doc, ~s([data-part="item"]))

      assert Floki.attribute(first, "role") == ["option"]
      # server-rendered literal; LanternCommand flips it with the highlight
      assert Floki.attribute(first, "aria-selected") == ["false"]
      assert Floki.attribute(first, "data-value") == ["t-1"]
      assert Floki.attribute(first, "type") == ["button"]
      assert Floki.attribute(first, "tabindex") == ["-1"]
      assert [id] = Floki.attribute(first, "id")
      assert String.starts_with?(id, "lui-cmd-item-")
    end

    test "items get distinct ids so aria-activedescendant can address each one" do
      ids =
        palette()
        |> Floki.parse_fragment!()
        |> Floki.find(~s([data-part="item"]))
        |> Floki.attribute("id")

      assert length(ids) == 2
      assert Enum.uniq(ids) == ids
    end

    test "non-string values are stringified for the select payload" do
      html =
        render(fn assigns ->
          ~H"""
          <Command.command id="cmd">
            <Command.command_item value={42}>Answer</Command.command_item>
          </Command.command>
          """
        end)

      assert html =~ ~s(data-value="42")
    end

    test "disabled items are marked for both the browser and assistive tech" do
      html =
        render(fn assigns ->
          ~H"""
          <Command.command id="cmd">
            <Command.command_item value="a" disabled>Nope</Command.command_item>
          </Command.command>
          """
        end)

      [item] = Floki.parse_fragment!(html) |> Floki.find(~s([data-part="item"]))

      assert Floki.attribute(item, "disabled") == ["disabled"]
      assert Floki.attribute(item, "aria-disabled") == ["true"]
    end

    test "icon, description, and shortcut slots render into their own parts" do
      html =
        render(fn assigns ->
          ~H"""
          <Command.command id="cmd">
            <Command.command_item value="t-1">
              Fix the proxy
              <:icon>ICON</:icon>
              <:description>Shop #1234</:description>
              <:shortcut>⌘1</:shortcut>
            </Command.command_item>
          </Command.command>
          """
        end)

      assert html =~ "lui-command-item-icon"
      assert html =~ "ICON"
      assert html =~ "lui-command-item-description"
      assert html =~ "Shop #1234"
      assert html =~ "lui-command-shortcut"
      assert html =~ "⌘1"
    end

    test "per-item phx-click passes through (the hook suppresses its own push)" do
      html =
        render(fn assigns ->
          ~H"""
          <Command.command id="cmd">
            <Command.command_item value="a" phx-click="go" phx-value-id="7">Go</Command.command_item>
          </Command.command>
          """
        end)

      assert html =~ ~s(phx-click="go")
      assert html =~ ~s(phx-value-id="7")
    end
  end

  describe "empty and separator" do
    # The hook repeats the text in the status region outside of the listbox.
    test "the empty text and the line are no options, so they have no role in the list" do
      doc = Floki.parse_fragment!(palette())

      assert Floki.attribute(doc, ~s([data-part="empty"]), "role") == ["presentation"]
      assert Floki.text(Floki.find(doc, ~s([data-part="empty"]))) =~ "No results"
      assert Floki.attribute(doc, ~s([data-part="separator"]), "aria-hidden") == ["true"]
      assert Floki.find(doc, "[role=listbox] [role=status]") == []
      assert [_] = Floki.find(doc, ~s(p[role="status"][data-part="status"]))
    end
  end

  describe "class merge order" do
    test "consumer classes land last on every surface they target" do
      html =
        render(fn assigns ->
          ~H"""
          <Command.command
            id="cmd"
            container_class="mine-root"
            class="mine-panel"
            backdrop_class="mine-backdrop"
          >
            <Command.command_group label="G" class="mine-group">
              <Command.command_item value="a" class="mine-item">A</Command.command_item>
            </Command.command_group>
            <Command.command_separator class="mine-sep" />
            <Command.command_empty class="mine-empty">None</Command.command_empty>
          </Command.command>
          """
        end)

      assert html =~ ~s(class="lui-command mine-root")
      assert html =~ ~s(class="lui-command-panel mine-panel")
      assert html =~ ~s(class="lui-command-backdrop mine-backdrop")
      assert html =~ ~s(class="lui-command-group mine-group")
      assert html =~ ~s(class="lui-command-item mine-item")
      assert html =~ ~s(class="lui-command-separator mine-sep")
      assert html =~ ~s(class="lui-command-empty mine-empty")
    end
  end

  describe "registry + hook wiring" do
    test "command is importable through use LanternUI" do
      assert LanternUI.__components__()[:command] == Command
    end

    test "target becomes phx-target, for the hook and for LiveViewTest" do
      html =
        render(fn assigns ->
          ~H"""
          <Command.command id="cmd" target="#my-component">
            <Command.command_empty>none</Command.command_empty>
          </Command.command>
          """
        end)

      assert html =~ ~s(phx-target="#my-component")
    end

    test "every data-part the hook queries exists in the render" do
      js = File.read!("assets/js/lantern_ui_hooks.js")

      hook =
        js
        |> String.split("const LanternCommand = {")
        |> Enum.at(1)
        |> String.split("\n// ── ")
        |> hd()

      queried =
        Regex.scan(~r/data-part="([a-z-]+)"/, hook)
        |> Enum.map(&Enum.at(&1, 1))
        |> Enum.uniq()

      html = palette()

      # The page is there only while the app gives one.
      for part <- queried -- ["page"] do
        assert html =~ ~s(data-part="#{part}"),
               "hook queries [data-part=#{part}] but the component never renders it"
      end
    end
  end

  # Callers pass `label={@x && ...}`, which can be nil. The types do not stop that.
  # For these three nil means none.
  for {name, %{attrs: attrs}} <- Command.__components__(),
      %{required: false, type: type, name: attr} <- attrs,
      type != :global and attr not in [:on_search, :on_select, :hotkey] do
    test "#{name} #{attr}={nil} is the default" do
      slot = [%{__slot__: :inner_block, inner_block: fn _, _ -> "Save" end}]

      render = fn assigns ->
        html = render_component(&(Command.unquote(name) / 1), assigns)
        String.replace(html, ~r/lui-cmd-\w+-\d+/, "generated")
      end

      assigns = %{id: "x", label: "Go", inner_block: slot}
      without = render.(Map.delete(assigns, unquote(attr)))
      assert without =~ "lui-command"
      assert render.(Map.put(assigns, unquote(attr), nil)) == without
    end
  end
end
