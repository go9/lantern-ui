defmodule LanternUI.ARIAConformanceTest do
  @moduledoc """
  The ARIA gate, run across the components that declare a `role`.

  Components with no role surface (badge, separator, ...) are out of
  scope by construction — there is no relationship to resolve.

  Each render declares which attributes its JS hook owns at runtime; those are
  exempt from the server-render assertion. The declaration IS the contract.
  """
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  alias LanternUI.Agent.Chat
  alias LanternUI.Agent.LoadingState
  alias LanternUI.Agent.PromptBar
  alias LanternUI.Agent.Search
  alias LanternUI.Agent.SidebarNav
  alias LanternUI.Agent.Thinking
  alias LanternUI.ARIAConformance
  alias LanternUI.Components.Accordion
  alias LanternUI.Components.Autocomplete
  alias LanternUI.Components.Button
  alias LanternUI.Components.Command
  alias LanternUI.Components.Menu
  alias LanternUI.Components.MessageScroller
  alias LanternUI.Components.Modal
  alias LanternUI.Components.ScrollArea
  alias LanternUI.Components.Select
  alias LanternUI.Components.Sheet
  alias LanternUI.Components.Slider
  alias LanternUI.Components.Switch
  alias LanternUI.Components.Tabs
  alias LanternUI.Components.Tooltip
  alias LanternUI.Components.Tree

  defp render(fun), do: fun.(%{__changed__: nil}) |> rendered_to_string()

  defp assert_conformant(html, opts \\ []) do
    case ARIAConformance.audit(html, opts) do
      [] ->
        :ok

      violations ->
        flunk("ARIA conformance violations:\n" <> ARIAConformance.report(violations))
    end
  end

  defp violations(html, opts), do: ARIAConformance.audit(html, opts)

  # `aria-expanded` is server-rendered as a literal and flipped by the hook at
  # runtime (lantern_ui_hooks.js:350,360,855,867,983). `aria-activedescendant`
  # is deliberately absent: this library uses roving DOM focus, a legitimate
  # APG pattern (hooks call opts[...].focus()). Do not "fix" that into
  # activedescendant — see flicker #945.
  @hook_owned ["aria-expanded"]

  describe "conformant today (regression guard)" do
    test "loading_state: a status, and a clock that is hidden" do
      render(fn assigns ->
        ~H"""
        <LoadingState.loading_state id="loading" label="Reading 12 files" />
        """
      end)
      |> assert_conformant()
    end

    test "thinking: the button controls the steps" do
      render(fn assigns ->
        ~H"""
        <Thinking.thinking id="thinking">
          <:step>Reading</:step>
          <:step on_click="show" selected>Writing</:step>
        </Thinking.thinking>
        """
      end)
      |> assert_conformant(hook_owned: @hook_owned)
    end

    test "prompt_bar: named menus and a named model list" do
      # The field points at the menu while one is open, which test/js/agent_prompt_bar_test.mjs checks.
      html =
        render(fn assigns ->
          ~H"""
          <PromptBar.prompt_bar id="prompt" on_send="send" error="Not now">
            <:above><PromptBar.prompt_file name="a.txt" progress={40} on_remove="remove" /></:above>
            <:source name="Mail" />
            <:command name="restock" />
            <:tools>
              <PromptBar.model_picker
                id="models"
                value="a"
                on_change="model"
                search
                levels={["Low", "High"]}
              >
                <:model value="a" group="One">A</:model>
                <:model value="b" group="Two">B</:model>
              </PromptBar.model_picker>
            </:tools>
            <:action value="queue">Later</:action>
          </PromptBar.prompt_bar>
          """
        end)

      # The two roles that lack a name are Lantern's own popover and dropdown panels.
      found = violations(html, hook_owned: ["aria-expanded", "aria-activedescendant"])

      assert Enum.map(found, &{&1.kind, &1.role}) --
               [
                 {:missing_accessible_name, "dialog"},
                 {:missing_accessible_name, "menu"}
               ] == []
    end

    test "chat: a named region with a log" do
      render(fn assigns ->
        ~H"""
        <Chat.chat id="chat">
          <:tab active>Sales</:tab>
          <Chat.chat_message title="Sales">Pulled</Chat.chat_message>
        </Chat.chat>
        """
      end)
      |> assert_conformant()
    end

    test "search: combobox controls a named listbox" do
      render(fn assigns ->
        ~H"""
        <Search.search id="search">
          <:result>One</:result>
          <:result href="/two">Two</:result>
        </Search.search>
        """
      end)
      |> assert_conformant(hook_owned: ["aria-expanded", "aria-activedescendant"])
    end

    test "sidebar_nav: the heading controls the list" do
      html =
        render(fn assigns ->
          ~H"""
          <SidebarNav.sidebar_nav id="sidebar">
            <:workspace name="Ops"><button role="menuitem">Settings</button></:workspace>
            <:item label="Inbox" active>i</:item>
            <:chat label="One" />
          </SidebarNav.sidebar_nav>
          """
        end)

      # Lantern's dropdown panel: the hook names it after its button.
      assert [{:missing_accessible_name, "menu"}] =
               html |> violations(hook_owned: @hook_owned) |> Enum.map(&{&1.kind, &1.role})
    end

    test "autocomplete: combobox controls a named listbox with resolvable option ids" do
      render(fn assigns ->
        ~H"""
        <Autocomplete.autocomplete
          id="assignee"
          name="assignee"
          label="Assignee"
          options={[{"Ada", "1"}, {"Grace", "2"}]}
        />
        """
      end)
      |> assert_conformant(hook_owned: ["aria-expanded", "aria-activedescendant"])
    end

    test "command: named dialog + combobox controlling a named listbox of options" do
      # `aria-activedescendant` is exempt for the opposite reason to menu/select:
      # the command palette keeps DOM focus in the input (it is a combobox, per
      # APG), so the hook publishes the highlight by idref rather than moving
      # focus. `aria-selected` is a server-rendered literal the hook flips with
      # that highlight.
      render(fn assigns ->
        ~H"""
        <Command.command id="cmd-k" label="Search flicker">
          <Command.command_group label="Tickets">
            <Command.command_item value="t-1">Fix the proxy</Command.command_item>
            <Command.command_item value="t-2">Rotate the key</Command.command_item>
          </Command.command_group>
          <Command.command_separator />
          <Command.command_empty>No results</Command.command_empty>
        </Command.command>
        """
      end)
      |> assert_conformant(hook_owned: ["aria-activedescendant", "aria-selected"])
    end

    test "button and button_group: a named group of a button, an icon button and a disabled link" do
      render(fn assigns ->
        ~H"""
        <Button.button_group aria-label="Publish">
          <Button.button>Publish</Button.button>
          <Button.button size="icon" label="Schedule">x</Button.button>
          <Button.button navigate="/log" disabled>Log</Button.button>
        </Button.button_group>
        """
      end)
      # The tooltip takes its name from its own text.
      |> assert_conformant(hook_owned: ["aria-label"])
    end

    test "sheet: dialog has an accessible name and no dangling idrefs" do
      render(fn assigns ->
        ~H"""
        <Sheet.sheet id="edit" placement="right" title="Edit theme">BODY</Sheet.sheet>
        """
      end)
      |> assert_conformant()
    end

    test "slider: role=slider carries valuenow/min/max and a resolvable label" do
      # aria-valuenow/valuetext are server-rendered literals the LanternSlider
      # hook rewrites on drag/keys — nothing is hook-exclusive, so no exemptions.
      render(fn assigns ->
        ~H"""
        <Slider.slider name="volume" value={40} label="Volume" value_text="{value}%" />
        """
      end)
      |> assert_conformant()
    end

    test "tree: named tree with current vs selected and hidden groups still in the DOM" do
      render(fn assigns ->
        ~H"""
        <Tree.tree :let={t} id="envs" label="Environments" current_id="prod-api" expanded_ids={["prod"]}>
          <Tree.tree_item tree={t} id="prod" label="Production">
            <Tree.tree_item tree={t} id="prod-api" label="api" />
            <Tree.tree_item tree={t} id="prod-web" label="web" />
          </Tree.tree_item>
          <Tree.tree_item tree={t} id="staging" label="Staging">
            <Tree.tree_item tree={t} id="staging-api" label="api" />
          </Tree.tree_item>
        </Tree.tree>
        """
      end)
      |> assert_conformant(hook_owned: ["tabindex", "aria-selected"])
    end

    test "accordion: region panels are labelled and every idref resolves" do
      render(fn assigns ->
        ~H"""
        <Accordion.accordion id="faq">
          <Accordion.accordion_item id="shipping">
            <:header>Shipping</:header>
            <:panel>We ship worldwide.</:panel>
          </Accordion.accordion_item>
          <Accordion.accordion_item id="returns" expanded>
            <:header>Returns</:header>
            <:panel>Thirty days.</:panel>
          </Accordion.accordion_item>
          <Accordion.accordion_item id="warranty">
            <:header>Warranty</:header>
            <:panel>Soon.</:panel>
          </Accordion.accordion_item>
        </Accordion.accordion>
        """
      end)
      |> assert_conformant(hook_owned: @hook_owned)
    end

    test "scroll_area: labeled region carries its accessible name, no hook-owned attrs" do
      render(fn assigns ->
        ~H"""
        <ScrollArea.scroll_area label="Recent activity">Feed</ScrollArea.scroll_area>
        """
      end)
      |> assert_conformant()
    end

    test "message_scroller: named region and log expose their required relationships" do
      html =
        render(fn assigns ->
          ~H"""
          <MessageScroller.message_scroller id="messages">
            Transcript
          </MessageScroller.message_scroller>
          """
        end)

      assert html =~ ~s(aria-live="polite")
      assert_conformant(html)
    end

    test "menu: trigger controls a trigger-labelled role=menu with resolvable idrefs" do
      render(fn assigns ->
        ~H"""
        <Menu.menu id="actions" label="Actions">
          <Menu.menu_item phx-click="edit">Edit</Menu.menu_item>
          <Menu.menu_separator />
          <Menu.menu_item phx-click="delete" data-danger>Delete</Menu.menu_item>
        </Menu.menu>
        """
      end)
      |> assert_conformant(hook_owned: @hook_owned)
    end

    test "menubar: labelled menubar whose entries control labelled submenus" do
      render(fn assigns ->
        ~H"""
        <Menu.menubar id="editor" label="Editor">
          <Menu.menubar_menu id="file" label="File">
            <Menu.menu_item phx-click="new">New</Menu.menu_item>
          </Menu.menubar_menu>
          <Menu.menubar_menu id="edit" label="Edit">
            <Menu.menu_item phx-click="undo">Undo</Menu.menu_item>
          </Menu.menubar_menu>
        </Menu.menubar>
        """
      end)
      |> assert_conformant(hook_owned: @hook_owned)
    end
  end

  describe "defect list (#945) — regenerated mechanically, not by hand" do
    # Found by the gate, missed by a hand survey: `sheet` names its dialog with
    # `aria-label={@title}` (sheet.ex:81) but `modal` — which shares the dialog
    # runtime — declares no :title attr at all and leaves role="dialog"
    # unnamed (modal.ex:71). The only aria-label in modal.ex is on the close
    # button (:79). Two siblings, one contract, disagreeing.
    test "modal: role=dialog has no accessible name" do
      html =
        render(fn assigns ->
          ~H"""
          <Modal.modal id="m">BODY</Modal.modal>
          """
        end)

      found = violations(html, hook_owned: @hook_owned)

      assert Enum.any?(found, &(&1.kind == :missing_accessible_name and &1.role == "dialog")),
             "modal now names its dialog — promote it into the conformant block"
    end

    test "switch: no role=switch, so no aria-checked state is exposed" do
      html =
        render(fn assigns ->
          ~H"""
          <Switch.switch name="dark" checked={true} label="Dark mode" />
          """
        end)

      refute html =~ ~s(role="switch"),
             "switch now declares role=switch — promote it into the conformant block"
    end

    test "select: trigger controls the listbox; the zag hook owns the idref at runtime" do
      # Promoted from the defect list by the Zag prototype (flicker #3416):
      # `getTriggerProps` wires `aria-controls` to the content id on mount
      # and owns `aria-selected` on the options after that, so both are
      # declared hook-owned. The server still renders the initial selected
      # state as literals for the no-JS / pre-hydration paint.
      render(fn assigns ->
        ~H"""
        <Select.select name="channel" value="ebay" options={["eBay", "Shopify"]} />
        """
      end)
      |> assert_conformant(hook_owned: ["aria-expanded", "aria-controls", "aria-selected"])
    end

    test "tooltip: role=tooltip panel has no id, so nothing can describe-by it" do
      html =
        render(fn assigns ->
          ~H"""
          <Tooltip.tooltip value="Hint">Trigger</Tooltip.tooltip>
          """
        end)

      assert html =~ ~s(role="tooltip")

      refute html =~ ~s(aria-describedby),
             "tooltip now wires aria-describedby — promote it into the conformant block"
    end

    test "tabs: tab role is missing its APG companions" do
      html =
        render(fn assigns ->
          ~H"""
          <Tabs.tabs id="t">
            <Tabs.tabs_list active_tab="all">
              <:tab name="all">All</:tab>
              <:tab name="pending">Pending</:tab>
            </Tabs.tabs_list>
            <Tabs.tabs_panel name="all" active={true}>A</Tabs.tabs_panel>
            <Tabs.tabs_panel name="pending" active={false}>P</Tabs.tabs_panel>
          </Tabs.tabs>
          """
        end)

      found = violations(html, hook_owned: @hook_owned)

      # This is the live defect list for tabs. It shrinks to [] as #945 lands.
      assert found != [], "tabs is now conformant — promote it into the conformant block"

      IO.puts(
        "\n  tabs violations (authoritative, from the gate):\n" <> ARIAConformance.report(found)
      )
    end
  end
end
