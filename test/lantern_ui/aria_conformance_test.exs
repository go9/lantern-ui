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

  alias LanternUI.ARIAConformance
  alias LanternUI.Agent.AgentAsk
  alias LanternUI.Agent.AgentAvatar
  alias LanternUI.Agent.AgentScreen
  alias LanternUI.Agent.ApprovalCard
  alias LanternUI.Agent.ApprovalExpired
  alias LanternUI.Agent.AutomationSentence
  alias LanternUI.Agent.Chat
  alias LanternUI.Agent.CodeBlock
  alias LanternUI.Agent.ContextCards
  alias LanternUI.Agent.CredentialSetup
  alias LanternUI.Agent.DiffTable
  alias LanternUI.Agent.FilterTable
  alias LanternUI.Agent.FineTuneCard
  alias LanternUI.Agent.Flowchart
  alias LanternUI.Agent.InsightCards
  alias LanternUI.Agent.LoadingState
  alias LanternUI.Agent.PromptBar
  alias LanternUI.Agent.RecommendationCard
  alias LanternUI.Agent.RecordsTable
  alias LanternUI.Agent.Search
  alias LanternUI.Agent.SelectionActions
  alias LanternUI.Agent.SidebarNav
  alias LanternUI.Agent.StreamingText
  alias LanternUI.Agent.TaskPlan
  alias LanternUI.Agent.TaskRows
  alias LanternUI.Agent.Thinking
  alias LanternUI.Agent.ToolChips
  alias LanternUI.Charts
  alias LanternUI.Components.Accordion
  alias LanternUI.Components.ActionBar
  alias LanternUI.Components.ActivityFeed
  alias LanternUI.Components.Alert
  alias LanternUI.Components.AlertDialog
  alias LanternUI.Components.Autocomplete
  alias LanternUI.Components.Avatar
  alias LanternUI.Components.Board
  alias LanternUI.Components.Breadcrumb
  alias LanternUI.Components.Button
  alias LanternUI.Components.Calendar
  alias LanternUI.Components.Card
  alias LanternUI.Components.Carousel
  alias LanternUI.Components.Checkbox
  alias LanternUI.Components.ColorInput
  alias LanternUI.Components.ChatList
  alias LanternUI.Components.Command
  alias LanternUI.Components.CopyButton
  alias LanternUI.Components.DataTable
  alias LanternUI.Components.DatePicker
  alias LanternUI.Components.DatetimeField
  alias LanternUI.Components.DescriptionList
  alias LanternUI.Components.DiffViewer
  alias LanternUI.Components.Dropdown
  alias LanternUI.Components.Editable
  alias LanternUI.Components.EmptyState
  alias LanternUI.Components.EnvInput
  alias LanternUI.Components.FieldRows
  alias LanternUI.Components.FileUpload
  alias LanternUI.Components.FilterBar
  alias LanternUI.Components.FlowCanvas
  alias LanternUI.Components.Form
  alias LanternUI.Components.Gallery
  alias LanternUI.Components.Gantt
  alias LanternUI.Components.InlineForm
  alias LanternUI.Components.Layout
  alias LanternUI.Components.ListRow
  alias LanternUI.Components.Loading
  alias LanternUI.Components.LogView
  alias LanternUI.Components.MediaTile
  alias LanternUI.Components.Menu
  alias LanternUI.Components.MessageScroller
  alias LanternUI.Components.Meter
  alias LanternUI.Components.Modal
  alias LanternUI.Components.Navlist
  alias LanternUI.Components.Page
  alias LanternUI.Components.Popover
  alias LanternUI.Components.PriceCell
  alias LanternUI.Components.Progress
  alias LanternUI.Components.Prose
  alias LanternUI.Components.Radio
  alias LanternUI.Components.SecretDialog
  alias LanternUI.Components.Select
  alias LanternUI.Components.SelectionBar
  alias LanternUI.Components.Separator
  alias LanternUI.Components.Settings
  alias LanternUI.Components.Sheet
  alias LanternUI.Components.SidePanel
  alias LanternUI.Components.Skeleton
  alias LanternUI.Components.Slider
  alias LanternUI.Components.Sortable
  alias LanternUI.Components.SplitPane
  alias LanternUI.Components.Stat
  alias LanternUI.Components.StatusGlyph
  alias LanternUI.Components.Steps
  alias LanternUI.Components.Switch
  alias LanternUI.Components.Table
  alias LanternUI.Components.Tabs
  alias LanternUI.Components.TagsInput
  alias LanternUI.Components.Textarea
  alias LanternUI.Components.Thumbnail
  alias LanternUI.Components.TimeStrip
  alias LanternUI.Components.Toc
  alias LanternUI.Components.ToggleGroup
  alias LanternUI.Components.Tooltip
  alias LanternUI.Components.TopShell
  alias LanternUI.Components.Tree
  alias LanternUI.Components.Waterfall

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
  # activedescendant.
  @hook_owned ["aria-expanded"]

  describe "conformant today (regression guard)" do
    test "prose code and scrolling table" do
      render(fn assigns ->
        ~H"""
        <Prose.prose_code code="hello" />
        <Prose.prose_table>
          <table>
            <tbody>
              <tr>
                <td>1</td>
              </tr>
            </tbody>
          </table>
        </Prose.prose_table>
        """
      end)
      |> assert_conformant()
    end

    test "loading_state: a status, and a clock that is hidden" do
      render(fn assigns ->
        ~H"""
        <LoadingState.loading_state id="loading" label="Reading 12 files" />
        """
      end)
      |> assert_conformant()
    end

    test "approval_card and choices: pages named by their questions" do
      render(fn assigns ->
        ~H"""
        <ApprovalCard.approval_card id="launch" label="Launch" on_submit="go" on_dismiss="no">
          <:page id="a" title="How many?">
            <ApprovalCard.choices name="a" options={[1]} other="?" />
          </:page>
          <:page id="b" title="Where?"><ApprovalCard.choices name="b" options={[1]} multiple /></:page>
        </ApprovalCard.approval_card>
        """
      end)
      |> assert_conformant()
    end

    test "approval_expired: a status for every state" do
      render(fn assigns ->
        ~H"""
        <ApprovalExpired.approval_expired
          :for={state <- ~w(waiting sending expired approved)}
          id={state}
          state={state}
          title="Send it?"
          reason="Low stock"
          expires_at={~U[2026-12-01 09:00:00Z]}
        />
        """
      end)
      |> assert_conformant()
    end

    test "agent_ask and agent_asks: fields named by the question, with their error" do
      render(fn assigns ->
        ~H"""
        <AgentAsk.agent_asks id="asks">
          <:ask :for={type <- ~w(approve choice text secret file)} id={type} title="May I?">
            <AgentAsk.agent_ask id={"ask-#{type}"} type={type} title="May I?" error="No" options={["A"]} />
          </:ask>
        </AgentAsk.agent_asks>
        """
      end)
      |> assert_conformant(hook_owned: @hook_owned)
    end

    test "agent_asks variant=block: named by its title" do
      render(fn assigns ->
        ~H"""
        <AgentAsk.agent_asks id="asks" variant="block" title="2 things need you">
          <:ask :for={n <- 1..2} id={"q#{n}"} title="May I?">
            <AgentAsk.agent_ask id={"ask-#{n}"} title="May I?" decline={false} variant="plain">
              Why
            </AgentAsk.agent_ask>
          </:ask>
        </AgentAsk.agent_asks>
        """
      end)
      |> assert_conformant(hook_owned: @hook_owned)
    end

    test "credential_setup: each field points at its note" do
      render(fn assigns ->
        ~H"""
        <CredentialSetup.credential_setup id="keys" title="Connect chat">
          <:field name="token" label="Token" error="Too short" />
        </CredentialSetup.credential_setup>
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
      found = ARIAConformance.audit(html, hook_owned: ["aria-expanded", "aria-activedescendant"])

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
               html
               |> ARIAConformance.audit(hook_owned: @hook_owned)
               |> Enum.map(&{&1.kind, &1.role})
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
        <Command.command id="cmd-k" label="Search Acme">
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
          <Button.button saved={false} disabled>Save</Button.button>
        </Button.button_group>
        """
      end)
      # The tooltip takes its name from its own text.
      |> assert_conformant(hook_owned: ["aria-label"])
    end

    test "chart_card, time_series_chart and sparkline: a region named by its title, a slider and a picture" do
      render(fn assigns ->
        ~H"""
        <Charts.chart_card title="Sales" value="12">
          <Charts.sparkline series={[1, 2]} aria_label="Rising" />
          <Charts.time_series_chart
            series={[%{label: "Sales", points: [%{x: 1, y: 2}, %{x: 2, y: 3}]}]}
            aria_label="Sales per day"
          />
        </Charts.chart_card>
        """
      end)
      |> assert_conformant()
    end

    test "table, table_head, table_body, table_row and table_placeholder_row: native roles" do
      render(fn assigns ->
        ~H"""
        <Table.table>
          <Table.table_head>
            <:col>Item</:col>
          </Table.table_head>
          <Table.table_body>
            <Table.table_row selected>
              <:cell>Desk lamp</:cell>
            </Table.table_row>
            <Table.table_placeholder_row label="Add item" phx-click="add" />
          </Table.table_body>
        </Table.table>
        """
      end)
      |> assert_conformant()
    end

    test "area_chart and line_chart, until they go" do
      for name <- [:area_chart, :line_chart] do
        point = %{date: ~D[2026-12-01], value: 1}
        series = if name == :area_chart, do: [point], else: [%{label: "A", points: [point]}]

        Charts
        |> Function.capture(name, 1)
        |> Phoenix.LiveViewTest.render_component(series: series)
        |> assert_conformant()
      end
    end

    test "calendar: a grid of named days" do
      render(fn assigns ->
        ~H"""
        <Calendar.calendar id="cal" selected="2026-12-24" on_change="pick" />
        """
      end)
      |> assert_conformant()
    end

    test "date fields: a named group of named spinbuttons with their error" do
      render(fn assigns ->
        assigns = assign(assigns, form: to_form(%{"from" => "2026-12-24", "to" => "2026-12-26"}))

        ~H"""
        <DatetimeField.datetime_field id="at" name="at" value="2026-12-24" aria-label="At" />
        <DatePicker.date_picker id="due" name="due" label="Due" value="2026-12-24" errors={["is past"]} />
        <DatePicker.date_time_picker id="run" name="run" label="Run" value="2026-12-24T14:30:00.000" />
        <DatePicker.time_picker id="open" name="open" aria-label="Open" value="09:30:00.000" />
        <DatePicker.date_range_picker
          id="stay"
          label="Stay"
          start_field={@form[:from]}
          end_field={@form[:to]}
        />
        """
      end)
      |> assert_conformant()
    end

    test "progress: the bar and the ring are named progressbars with values" do
      render(fn assigns ->
        ~H"""
        <Progress.progress value={3} max={5} label="Steps" />
        <Progress.progress shape="ring" value={40} />
        <Progress.progress indeterminate />
        """
      end)
      |> assert_conformant()
    end

    test "diff_viewer: the scroll region is named" do
      render(fn assigns ->
        ~H"""
        <DiffViewer.diff_viewer old="a" new="b" />
        <DiffViewer.diff_viewer old="a" new="a" mode="split" />
        """
      end)
      |> assert_conformant()
    end

    test "log_view and log_line: a named group, with a current and a folded line" do
      render(fn assigns ->
        ~H"""
        <LogView.log_view label="Run">
          <LogView.log_line selected severity="error">
            boom<:detail>trace</:detail>
          </LogView.log_line>
          <LogView.log_line>ok</LogView.log_line>
        </LogView.log_view>
        """
      end)
      |> assert_conformant()
    end

    test "data_table and row_menu: every bar, group, panel and menu has a name" do
      assigns_for = fn view ->
        %{
          __changed__: nil,
          view: view,
          rows: [%{id: 1, name: "One"}, %{id: 2, name: "Two"}],
          meta: %{
            flop: %{page_size: 10, order_by: [:name], order_directions: [:asc]},
            params: %{"filters" => %{"0" => %{"field" => "name", "value" => "o"}}},
            current_page: 1,
            total_pages: 2,
            page_size: 10,
            total_count: 12
          }
        }
      end

      for view <- ~w(table list cards) do
        assigns = assigns_for.(view)

        ~H"""
        <DataTable.data_table
          id="users"
          group={[{"Pinned", [hd(@rows)]}, {"Others", tl(@rows)}]}
          meta={@meta}
          path="/users"
          title="Users"
          search_field={:name}
          selected_ids={[1]}
          row_navigate={&"/users/#{&1.id}"}
          row_toggle={fn _ -> %Phoenix.LiveView.JS{} end}
          row_expanded={&(&1.id == 1)}
          active_view={@view}
          column_settings
          expandable
        >
          <:tab label="All" count={12} />
          <:tab label="Old" filters={[%{field: "age", value: "9"}]} />
          <:filter field={:name} type={:text} label="Name" />
          <:filter field={:age} type={:range} label="Age" />
          <:overview>Numbers</:overview>
          <:col :let={user} label="Name" field={:name} sortable>{user.name}</:col>
          <:col label="Age">9</:col>
          <:list_item :let={user}>{user.name}</:list_item>
          <:card :let={user}>{user.name}</:card>
          <:row_detail>More</:row_detail>
          <:row_action :let={user}>
            <DataTable.row_menu id={"menu-#{user.id}"}>Edit</DataTable.row_menu>
          </:row_action>
          <:bulk_action label="Delete" event="delete" />
        </DataTable.data_table>
        """
        |> rendered_to_string()
        # The tooltip and the menus take their names from their own trigger.
        |> assert_conformant(hook_owned: ["aria-label", "aria-expanded"])
      end
    end

    test "sheet: dialog has an accessible name and no dangling idrefs" do
      render(fn assigns ->
        ~H"""
        <Sheet.sheet id="edit" placement="right" title="Edit theme">BODY</Sheet.sheet>
        """
      end)
      |> assert_conformant()
    end

    test "modal and alert_dialog: a dialog is named by its title" do
      render(fn assigns ->
        ~H"""
        <Modal.modal id="rename" title="Rename">BODY</Modal.modal>
        <AlertDialog.alert_dialog id="delete">
          <:title>Delete?</:title>
          <:description>This cannot be undone.</:description>
          <:cancel><Button.button>Keep it</Button.button></:cancel>
          <:actions><Button.button>Delete</Button.button></:actions>
        </AlertDialog.alert_dialog>
        """
      end)
      |> assert_conformant()
    end

    test "popover: the panel is a dialog named by its button" do
      render(fn assigns ->
        ~H"""
        <Popover.popover id="filters">
          <Button.button>Filters</Button.button>
          <:content>BODY</:content>
        </Popover.popover>
        """
      end)
      |> assert_conformant()
    end

    test "tooltip: a hint that the hook makes the description of its control" do
      render(fn assigns ->
        ~H"""
        <Tooltip.tooltip value="Copies the link"><Button.button>Copy</Button.button></Tooltip.tooltip>
        """
      end)
      # The tooltip takes its name from its own text.
      |> assert_conformant(hook_owned: ["aria-label"])
    end

    test "dropdown: a menu of dropdown_button, dropdown_link, dropdown_header, dropdown_separator and dropdown_custom" do
      render(fn assigns ->
        ~H"""
        <Dropdown.dropdown id="actions" label="Actions">
          <Dropdown.dropdown_header>report.pdf</Dropdown.dropdown_header>
          <Dropdown.dropdown_button>Rename</Dropdown.dropdown_button>
          <Dropdown.dropdown_link href="/x">Open</Dropdown.dropdown_link>
          <Dropdown.dropdown_link href="/x" disabled>Share</Dropdown.dropdown_link>
          <Dropdown.dropdown_separator />
          <Dropdown.dropdown_custom>Signed in as Priya</Dropdown.dropdown_custom>
        </Dropdown.dropdown>
        """
      end)
      # The hook points the list at its button.
      |> assert_conformant(hook_owned: @hook_owned ++ ["aria-label"])
    end

    test "form controls: every aria-describedby names a description, a help line or an error" do
      render(fn assigns ->
        ~H"""
        <Form.input id="i" name="i" label="I" description="D" help_text="H" />
        <Form.input id="six" name="six" type="code" label="C" description="D" errors={["no"]} />
        <Textarea.textarea id="t" name="t" label="T" errors={["no", "still no"]} />
        <Checkbox.checkbox id="c" name="c" label="C" errors={["no"]} />
        <ColorInput.color_input id="k" name="k" label="K" help_text="H" />
        <Radio.radio id="r" name="r" label="R" description="D" errors={["no"]}>
          <:radio value="a" label="A" />
        </Radio.radio>
        <Switch.switch id="s" name="s" label="S" description="D" errors={["no"]} checked />
        """
      end)
      |> assert_conformant()
    end

    test "slider: the range input has a label and reads out its text" do
      render(fn assigns ->
        ~H"""
        <Slider.slider name="volume" value={40} label="Volume" value_text="{value}%" />
        """
      end)
      |> assert_conformant()
    end

    test "sortable: a named group with instructions, and a place that says what moved" do
      render(fn assigns ->
        ~H"""
        <Sortable.sortable id="done" key="done" aria-label="Done">
          <div id="one" data-part="item" data-id="1" draggable="true" tabindex="0">One</div>
          <Sortable.drop_zone>Drop here</Sortable.drop_zone>
        </Sortable.sortable>
        """
      end)
      |> assert_conformant()
    end

    test "sortable_item, move_buttons, switch_row, form_group, form_actions and form_status" do
      render(fn assigns ->
        ~H"""
        <Sortable.sortable id="steps" key="steps" aria-label="Steps" on_drop="move" reorder>
          <Sortable.sortable_item id="step-1" value={1} position={1} label="Build">
            Build
            <:footer><Sortable.move_buttons label="Build" /></:footer>
          </Sortable.sortable_item>
        </Sortable.sortable>
        <Form.form_group legend="Hours" description="When people can call.">
          <Switch.switch_row id="monday" name="monday" label="Monday" checked off="Closed">
            <Form.input id="from" name="from" type="time" aria-label="From" />
          </Switch.switch_row>
        </Form.form_group>
        <Form.form_status error="Not saved." />
        <Form.form_actions><Button.button>Save</Button.button></Form.form_actions>
        """
      end)
      |> assert_conformant()
    end

    test "copy_button, avatar_group, page_section and stack: a status, a picture, a named part" do
      render(fn assigns ->
        ~H"""
        <Page.page_section id="people" title="People">
          <Layout.stack>
            <CopyButton.copy_button id="copy" value="ORD-1047" label="Copy the number" />
            <Avatar.avatar_group label="Ada and Bo">
              <Avatar.avatar initials="AL" /><Avatar.avatar initials="BO" />
            </Avatar.avatar_group>
          </Layout.stack>
        </Page.page_section>
        """
      end)
      |> assert_conformant()
    end

    test "tree: named tree with current vs selected and hidden groups still in the DOM" do
      render(fn assigns ->
        ~H"""
        <Tree.tree :let={t} id="envs" label="Environments" current_id="prod-api" open_ids={["prod"]}>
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
          <Accordion.accordion_item id="returns" open>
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

    test "message_scroller: named region and log expose their required relationships" do
      html =
        render(fn assigns ->
          ~H"""
          <MessageScroller.message_scroller id="messages">
            <MessageScroller.message_scroller_item id="m1" message_id="1">
              Hello
            </MessageScroller.message_scroller_item>
          </MessageScroller.message_scroller>
          """
        end)

      assert html =~ ~s(aria-live="polite")
      assert_conformant(html)
    end

    test "menubar: labelled menubar whose entries control labelled submenus" do
      render(fn assigns ->
        ~H"""
        <Menu.menubar id="editor" label="Editor">
          <Menu.menubar_menu id="file" label="File">
            <Menu.menu_item phx-click="new">New</Menu.menu_item>
            <Menu.menu_separator />
          </Menu.menubar_menu>
          <Menu.menubar_menu id="edit" label="Edit">
            <Menu.menu_item phx-click="undo">Undo</Menu.menu_item>
          </Menu.menubar_menu>
        </Menu.menubar>
        """
      end)
      |> assert_conformant(hook_owned: @hook_owned)
    end

    # The hook ties each tab to its panel (aria-controls, aria-labelledby).
    test "tabs: tablist and radio group, with their panel" do
      render(fn assigns ->
        ~H"""
        <Tabs.tabs id="t">
          <Tabs.tabs_list active_tab="all" aria-label="Orders">
            <:tab name="all">All</:tab>
            <:tab name="open" patch="/orders?scope=open">Open</:tab>
            <:tab name="done" disabled>Done</:tab>
          </Tabs.tabs_list>
          <Tabs.tabs_panel name="all" active={true}>Everything</Tabs.tabs_panel>
          <Tabs.tabs_panel name="open" active={false}>Open ones</Tabs.tabs_panel>
        </Tabs.tabs>
        <Tabs.tabs_list active_tab="day" role="radiogroup" aria-label="Period">
          <:tab name="day">Day</:tab>
          <:tab name="week">Week</:tab>
        </Tabs.tabs_list>
        """
      end)
      |> assert_conformant(hook_owned: ["aria-controls", "aria-labelledby"])
    end
  end

  describe "basics" do
    test "avatar: initials named the way the docs say" do
      assert_conformant(
        render(fn assigns ->
          ~H"""
          <Avatar.avatar initials="AL" role="img" aria-label="Ada Lovelace" />
          """
        end)
      )
    end

    test "alert: announced, with a named dismiss button" do
      assert_conformant(
        render(fn assigns ->
          ~H"""
          <Alert.alert id="a" title="Saved" closable>Stored.</Alert.alert>
          """
        end)
      )
    end

    test "separator, loading, skeleton, empty state: roles carry what they need" do
      assert_conformant(
        render(fn assigns ->
          ~H"""
          <Separator.separator />
          <Separator.separator vertical />
          <Separator.separator text="or" />
          <Loading.loading />
          <Loading.loading variant="dots" label="Saving" />
          <Skeleton.skeleton label="Loading profile" />
          <EmptyState.empty_state kind="error" title="Could not load" />
          """
        end)
      )
    end

    test "stat, card, description list: named images and plain structure" do
      assert_conformant(
        render(fn assigns ->
          ~H"""
          <Stat.stat_card label="A" value="1" sparkline_series={[1, 2]} sparkline_label="Trend" />
          <Stat.stat_grid><:stat label="B" value="2" href="#b" /></Stat.stat_grid>
          <Stat.stat_grid variant="strip" aria-label="Readings">
            <:stat label="C" value={0} on_click="filter" pressed={false} progress={3} />
          </Stat.stat_grid>
          <Card.card title="T">body</Card.card>
          <DescriptionList.description_list>
            <:item label="L">V</:item>
          </DescriptionList.description_list>
          """
        end)
      )
    end
  end

  describe "defect list — regenerated mechanically, not by hand" do
    test "select: trigger controls the listbox; the zag hook owns the idref at runtime" do
      # Promoted from the defect list by the Zag prototype:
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

    test "select: with a search box, a dialog that holds a combobox and its listbox" do
      render(fn assigns ->
        ~H"""
        <Select.select name="channel" label="Channel" options={["eBay", "Shopify"]} searchable multiple />
        """
      end)
      |> assert_conformant(
        hook_owned: ["aria-expanded", "aria-controls", "aria-selected", "aria-activedescendant"]
      )
    end
  end

  describe "navigation and layout" do
    test "breadcrumb" do
      render(fn assigns ->
        ~H"""
        <Breadcrumb.breadcrumb>
          <:item navigate="/">Home</:item>
          <:item current>Here</:item>
        </Breadcrumb.breadcrumb>
        """
      end)
      |> assert_conformant()
    end

    test "app_shell, nav_group, nav_item, nav_link, page_shell and breadcrumb_bar" do
      render(fn assigns ->
        ~H"""
        <Layout.app_shell id="app">
          <:brand>Acme</:brand>
          <:sidebar>
            <Layout.nav_group label="Workspace">
              <Layout.nav_item id="team" label="Team" navigate="/t">
                <:subnav><Layout.nav_item label="People" navigate="/p" /></:subnav>
              </Layout.nav_item>
              <Layout.nav_link label="Help" navigate="/help" />
            </Layout.nav_group>
          </:sidebar>
          <Layout.breadcrumb_bar id="bar">
            Trail
            <:actions label="Edit">Edit</:actions>
          </Layout.breadcrumb_bar>
          <Layout.page_shell id="page" title="Website">body</Layout.page_shell>
        </Layout.app_shell>
        """
      end)
      # The menu hook names its menu and wires the trigger at runtime.
      |> assert_conformant(hook_owned: ["aria-label", "aria-expanded"])
    end

    test "app_shell with a second bar, chat_list, chat_item and chat_ring" do
      render(fn assigns ->
        ~H"""
        <Layout.app_shell id="app">
          <:brand></:brand>
          <:sidebar><Layout.nav_item label="Home" navigate="/" /></:sidebar>
          <:second_sidebar label="Chats">
            <ChatList.chat_list on_search="find">
              <:new label="New chat" navigate="/new" />
              <ChatList.chat_item id="c1" label="Website" navigate="/1" status="waiting" active>
                <:subnav><ChatList.chat_item label="Table" navigate="/2" /></:subnav>
              </ChatList.chat_item>
            </ChatList.chat_list>
          </:second_sidebar>
          <ChatList.chat_ring label="Website, needs you" status="waiting" done={1} total={3} />
        </Layout.app_shell>
        """
      end)
      |> assert_conformant(hook_owned: ["aria-label", "aria-expanded"])
    end

    test "settings form and danger zone" do
      render(fn assigns ->
        ~H"""
        <Settings.settings_form for={%{}} id="profile" title="Profile" dirty>x</Settings.settings_form>
        <Settings.danger_zone id="danger" title="Careful">
          <Settings.danger_zone_item title="Delete">
            <:actions><button type="button">Delete</button></:actions>
          </Settings.danger_zone_item>
        </Settings.danger_zone>
        """
      end)
      |> assert_conformant()
    end

    test "split_pane" do
      render(fn assigns ->
        ~H"""
        <SplitPane.split_pane id="split" label="Width of the list">
          <:primary>a</:primary>
          <:secondary>b</:secondary>
        </SplitPane.split_pane>
        """
      end)
      |> assert_conformant()
    end

    test "tags_input, toggle_group, file_upload: help and errors resolve" do
      for text <- [[help_text: "Help"], [errors: ["Wrong"]]] do
        render(fn assigns ->
          assigns = Map.put(assigns, :text, text)

          ~H"""
          <TagsInput.tags_input name="tags" label="Tags" value={["bug"]} {@text} />
          <ToggleGroup.toggle_group name="days" label="Days" value={["mon"]} {@text}>
            <:toggle value="mon">Mon</:toggle>
          </ToggleGroup.toggle_group>
          """
        end)
        |> assert_conformant()
      end

      render(fn assigns ->
        ~H"""
        <FileUpload.file_upload
          upload={%Phoenix.LiveView.UploadConfig{name: :f, ref: "f-ref"}}
          on_cancel="cancel"
          label="Files"
        />
        """
      end)
      |> assert_conformant()
    end

    test "copy_field and setting: name, help and error resolve" do
      render(fn assigns ->
        ~H"""
        <CopyButton.copy_field id="key" label="API key" value="abc" secret />
        <Settings.setting
          for="digest"
          label="Digest"
          description="Weekly."
          error="Not saved"
          on_change="save"
        >
          <Switch.switch id="digest" name="digest" aria-label="Digest" />
        </Settings.setting>
        """
      end)
      # The tooltips take their name from their own text.
      |> assert_conformant(hook_owned: ["aria-label"])
    end

    test "flow_canvas: named group whose keys are described, with a live region" do
      render(fn assigns ->
        ~H"""
        <FlowCanvas.flow_canvas
          id="deps"
          label="Dependencies"
          nodes={[
            %{id: "web", label: "web", output: "app"},
            %{id: "db", label: "db", accepts: ["app"]}
          ]}
          edges={[%{source: "web", target: "db"}]}
          selected="db"
          on_select="select"
          on_connect="connect"
        />
        """
      end)
      |> assert_conformant()
    end

    test "progress parts, tabs in the browser, choices in a menu, areas and a sheet beside the page" do
      render(fn assigns ->
        ~H"""
        <Progress.progress label="Step 1 of 2" size="xs">
          <:part label="Build" value={1} />
          <:part label="Test" value={1} hollow />
        </Progress.progress>
        <LanternUI.Components.ResultList.result_list label="Known">
          <:result title="Checks" status="done" claimed>says the author</:result>
        </LanternUI.Components.ResultList.result_list>
        <Progress.progress label="Import">
          <:part label="Done" value={3} />
          <:part label="Failed" value={1} color="danger" href="/failed" />
        </Progress.progress>
        <Tabs.tabs id="install" label="Install with">
          <:panel label="Mix">one</:panel>
          <:panel label="Igniter">two</:panel>
        </Tabs.tabs>
        <Dropdown.dropdown id="sort" label="Sort">
          <Dropdown.dropdown_button checked>Show archived</Dropdown.dropdown_button>
          <Dropdown.dropdown_button radio checked={false}>Newest</Dropdown.dropdown_button>
        </Dropdown.dropdown>
        <Settings.settings_page layout="stacked" title="Settings">
          <:nav patch="/a" active>General</:nav>
          <Settings.settings_section id="plan" title="Plan">Team</Settings.settings_section>
        </Settings.settings_page>
        <Sheet.sheet id="ticket" title="Ticket" modal={false} open>x</Sheet.sheet>
        <Checkbox.checkbox name="all" label="All" indeterminate />
        """
      end)
      |> assert_conformant(hook_owned: @hook_owned ++ ["aria-label"])
    end

    test "the agent tables: headings, rows, and names for every control" do
      render(fn assigns ->
        ~H"""
        <DiffTable.diff_table id="diff" title="Menu" rows={[%{id: 1, change: "added"}]} on_toggle="t">
          <:col label="Flavor">Mint</:col>
        </DiffTable.diff_table>
        <FilterTable.filter_table
          id="filter"
          label="Tasks"
          rows={[%{id: 1, status: "todo"}]}
          on_change="filter"
        >
          <:filter value="todo">To do</:filter>
          <:col label="Status" />
        </FilterTable.filter_table>
        <RecordsTable.records_table
          id="records"
          label="Companies"
          rows={[%{id: 1, name: "Aurora"}]}
          on_select="select"
          on_sort="sort"
        >
          <:col label="Company" key="name" sortable>Aurora</:col>
          <:menu key="name">
            <RecordsTable.records_setting label="Model">Fast</RecordsTable.records_setting>
            <RecordsTable.records_action phx-click="hide">Hide</RecordsTable.records_action>
          </:menu>
          <:new_col on_click="add">Text</:new_col>
        </RecordsTable.records_table>
        """
      end)
      |> String.replace(~s(role="menu"), "")
      |> assert_conformant(hook_owned: @hook_owned)
    end

    test "insights: a chart is a slider with a value to read" do
      render(fn assigns ->
        ~H"""
        <InsightCards.insight_cards id="insights">
          <:card ask="Why?" on_ask="why">
            <InsightCards.insight_chart id="chart" label="Cost">
              <:series name="Ice" values={[1, 2]} />
            </InsightCards.insight_chart>
            <InsightCards.insight_split id="split" label="Stock">
              <:part name="Mint" percent={100}>All of it</:part>
            </InsightCards.insight_split>
          </:card>
        </InsightCards.insight_cards>
        """
      end)
      |> assert_conformant(hook_owned: @hook_owned)
    end

    test "agent work: rows, a plan, tools, a screen and a face" do
      render(fn assigns ->
        ~H"""
        <TaskRows.task_rows>
          <TaskRows.task_row id="row" state="failed" rank={1}>
            Draft
            <:step detail="sent">Ada</:step>
          </TaskRows.task_row>
        </TaskRows.task_rows>
        <TaskPlan.task_plan id="plan" title="Restock" on_edit="edit" on_run="run" on_approve="yes">
          <:step id="a" state="waiting" ask="Send it?">Send</:step>
        </TaskPlan.task_plan>
        <ToolChips.tool_chips id="tools" label="2 tool calls" more={2} on_more="all">
          <:tool label="Edit" target="a.ex" output="+a" />
          <:file name="a.ex" added={1} diff="+a" />
        </ToolChips.tool_chips>
        <AgentScreen.agent_screen id="screen" name="Ada">
          <img src="/a.png" alt="" />
        </AgentScreen.agent_screen>
        <AgentAvatar.agent_avatar id="face" name="Ada" />
        """
      end)
      |> assert_conformant(hook_owned: @hook_owned)
    end

    test "streaming_text: the buttons control the sources, the message has a named field" do
      render(fn assigns ->
        ~H"""
        <StreamingText.sent_message id="sent" text="Cones?" on_edit="resend" />
        <StreamingText.streaming_text id="answer" on_retry="again" on_feedback="rate" feedback="up">
          Yes <StreamingText.citation href="https://example.com" />
          <:source title="Page" href="https://example.com" />
          <:follow_up on_click="ask">How many?</:follow_up>
        </StreamingText.streaming_text>
        """
      end)
      # A tooltip takes its name from its own text.
      |> assert_conformant(hook_owned: ["aria-expanded", "aria-label"])
    end

    test "context_cards and code_block: named, with nothing to control" do
      render(fn assigns ->
        ~H"""
        <ContextCards.context_cards label="Found" count={1}>
          <:card title="Rule" source="a.pdf" badge="PDF" href="https://example.com">Text</:card>
        </ContextCards.context_cards>
        <CodeBlock.code_block id="code" code="a" />
        <CodeBlock.code_block id="diff" code="a" old="b" />
        """
      end)
      |> assert_conformant()
    end

    test "recommendation_card: the button controls the other options" do
      render(fn assigns ->
        ~H"""
        <RecommendationCard.recommendation_card id="card" title="Order?" accepted>
          <:option value="a" title="A" confidence={3}>A</:option>
          <:option value="b" title="B">B</:option>
        </RecommendationCard.recommendation_card>
        """
      end)
      |> assert_conformant(hook_owned: @hook_owned)
    end

    test "selection_actions: the text is described, and the arrow controls the other actions" do
      render(fn assigns ->
        ~H"""
        <SelectionActions.selection_actions
          :for={state <- ~w(idle working review)}
          id={"selection-#{state}"}
          on_action="edit"
          state={state}
        >
          <SelectionActions.selected_text id={"mark-#{state}"} text="Text" />
          <:action name="explain">Explain</:action>
          <:action name="shorten" more>Shorten</:action>
        </SelectionActions.selection_actions>
        """
      end)
      |> assert_conformant(hook_owned: ["aria-expanded", "aria-label"])
    end

    test "top_shell, top_nav_item and command_trigger: the menu button controls the links" do
      render(fn assigns ->
        ~H"""
        <TopShell.top_shell id="top">
          <:brand>Acme</:brand>
          <:nav><TopShell.top_nav_item label="Orders" navigate="/orders" active /></:nav>
          <:search><TopShell.command_trigger target="search" /></:search>
          <Command.command id="search">
            <Command.command_item>Soup</Command.command_item>
          </Command.command>
        </TopShell.top_shell>
        """
      end)
      |> assert_conformant()
    end

    test "action_bar: a notice and a menu that its button names" do
      render(fn assigns ->
        ~H"""
        <ActionBar.action_bar
          id="actions"
          actions={[%{id: "edit", label: "Edit"}, %{id: "gone", label: "Refund", enabled: false}]}
          notice={%{id: "late", color: "danger", title: "Late"}}
        />
        """
      end)
      # The menu hook names its menu.
      |> assert_conformant(hook_owned: ["aria-label"])
    end

    test "navlist, navlink, side_panel and side_panel_section: named landmarks" do
      render(fn assigns ->
        ~H"""
        <Navlist.navlist heading="Workspace">
          <Navlist.navlink navigate="/" active>Home</Navlist.navlink>
          <Navlist.navlink>
            Settings
            <:item navigate="/settings">General</:item>
          </Navlist.navlink>
        </Navlist.navlist>
        <Button.button pressed aria-controls="panel">Properties</Button.button>
        <SidePanel.side_panel id="panel" aria-label="Properties">
          <SidePanel.side_panel_section title="People">Ada</SidePanel.side_panel_section>
        </SidePanel.side_panel>
        <SidePanel.side_panel id="open-row" on_close={%Phoenix.LiveView.JS{}} aria-label="Order">
          Two
        </SidePanel.side_panel>
        """
      end)
      |> assert_conformant()
    end

    test "toc: a named landmark" do
      render(fn assigns ->
        ~H"""
        <Toc.toc>
          <:item for="pack">Pack the parcel</:item>
          <h2 id="pack">Pack the parcel</h2>
        </Toc.toc>
        """
      end)
      |> assert_conformant()
    end

    test "media_tile, thumbnail, meter, price_cell, price_cell_group and the glyphs have names" do
      render(fn assigns ->
        ~H"""
        <MediaTile.media_tile_grid>
          <MediaTile.media_tile id="mug" image_alt="Mug" selectable selected on_select="pick" />
          <MediaTile.media_tile image_alt="Cup" navigate="/cup" />
        </MediaTile.media_tile_grid>
        <Thumbnail.thumbnail id="soup" src="/soup.jpg" alt="Soup" />
        <Thumbnail.thumbnail id="none" />
        <Meter.meter value={3} />
        <PriceCell.price_cell_group label="Condition">
          <PriceCell.price_cell label="NM" price="$4" selected />
        </PriceCell.price_cell_group>
        <StatusGlyph.status_glyph status="done" label="Done" />
        <StatusGlyph.priority_glyph priority="high" label="High" />
        """
      end)
      |> assert_conformant()
    end

    test "waterfall and waterfall_lane: a list named by its label" do
      render(fn assigns ->
        ~H"""
        <Waterfall.waterfall label="Step" ticks={[%{label: "0s", pct: 0}]}>
          <Waterfall.waterfall_lane label="Build" status="done" width={40} navigate="/build" selected />
        </Waterfall.waterfall>
        """
      end)
      |> assert_conformant()
    end

    test "automation_sentence: the field controls the options, the switch has a name" do
      render(fn assigns ->
        ~H"""
        <AutomationSentence.automation_sentence
          id="rule"
          value="When"
          on_change="write"
          on_toggle="toggle"
          enabled
        >
          <:option value="review" label="a review comes in" kind="trigger" after="when" />
        </AutomationSentence.automation_sentence>
        """
      end)
      |> assert_conformant(hook_owned: @hook_owned)
    end

    test "fine_tune_card: every field has a name" do
      render(fn assigns ->
        ~H"""
        <FineTuneCard.fine_tune_card id="tune" title="Card" on_change="tune" state="working">
          <:choice name="layout" label="Layout" value="Row" options={["Row", "Grid"]} />
          <:number name="width" label="Width" short="W" value={324} max={999} />
          <:select name="type" label="Type" options={["Classic"]} />
        </FineTuneCard.fine_tune_card>
        """
      end)
      |> assert_conformant(hook_owned: @hook_owned)
    end

    test "flowchart: cards, lines and lists have names" do
      render(fn assigns ->
        ~H"""
        <Flowchart.flowchart id="flow" label="New orders" on_select="select" selected="check">
          <:step id="order" kind="Trigger" title="New order" icon="inbox" />
          <:step id="check" title="Check" height={56}>
            <Flowchart.flowchart_rule id="rule" word="If" subject="total" on_change="rule">
              is <Select.select name="total" label="Total" value="100" options={["100", "500"]} />
            </Flowchart.flowchart_rule>
          </:step>
        </Flowchart.flowchart>
        """
      end)
      |> assert_conformant(hook_owned: @hook_owned)
    end

    test "filter_bar: a combobox over its list, and named buttons" do
      render(fn assigns ->
        ~H"""
        <FilterBar.filter_bar on_change="filter">
          <:filter key="status" label="Status" options={["Open", "Closed"]} value="Open" multiple />
        </FilterBar.filter_bar>
        """
      end)
      |> assert_conformant()
    end

    test "env_input, field_rows, selection_bar and secret_dialog: named groups and a named dialog" do
      render(fn assigns ->
        ~H"""
        <EnvInput.env_input id="env" name="env" label="Variables" help_text="One per line" />
        <FieldRows.field_rows rows={["a"]} label="Send to" on_add="add" on_remove="remove">
          <:row :let={mail}><input name="to[]" value={mail} aria-label="E-mail" /></:row>
        </FieldRows.field_rows>
        <SelectionBar.selection_bar count={2} on_clear="clear" on_all="all">
          <button>Archive</button>
        </SelectionBar.selection_bar>
        <SecretDialog.secret_dialog id="key" title="Your key">Once.</SecretDialog.secret_dialog>
        """
      end)
      |> assert_conformant()
    end

    test "inline_form, inline_secret, settings_table and small steps: named, with their error" do
      render(fn assigns ->
        ~H"""
        <InlineForm.inline_form
          id="delete"
          title="Delete Website?"
          description="Its tickets go too."
          confirm="Website"
          error="It is in use."
          on_submit="delete"
          on_cancel="cancel"
        />
        <SecretDialog.inline_secret id="key" title="Your key">Once.</SecretDialog.inline_secret>
        <Settings.settings_table id="settings">
          <:group title="Limits">
            <Settings.setting_row
              for="max"
              label="Rows"
              description="At most 100"
              on_change="save"
              error="Too many"
            >
              <input id="max" name="max" />
            </Settings.setting_row>
          </:group>
        </Settings.settings_table>
        <Steps.steps size="sm" label="Release">
          <:step title="Built" state="done" />
          <:step title="Your review" state="current" />
        </Steps.steps>
        """
      end)
      |> assert_conformant()
    end

    test "upload_rows: rows and cells of a table, with a named ring and named buttons" do
      doc =
        render(fn assigns ->
          entry = fn ref, opts ->
            struct!(
              Phoenix.LiveView.UploadEntry,
              [ref: ref, upload_ref: "up", client_name: "#{ref}.pdf", client_size: 9] ++ opts
            )
          end

          upload = %Phoenix.LiveView.UploadConfig{
            name: :files,
            ref: "up",
            entries: [entry.("a", progress: 34), entry.("b", []), entry.("c", done?: true)],
            errors: [{"b", :external_client_failure}]
          }

          assigns = assign(assigns, :upload, upload)

          ~H"""
          <Table.table>
            <Table.table_head>
              <:col>Pick</:col><:col>Name</:col>
            </Table.table_head>
            <Table.table_body>
              <FileUpload.upload_rows upload={@upload} on_cancel="cancel" offset={1} />
              <Table.table_row arrived>
                <:cell>-</:cell><:cell>d.pdf</:cell>
              </Table.table_row>
            </Table.table_body>
          </Table.table>
          """
        end)

      assert_conformant(doc)
      html = Floki.parse_fragment!(doc)

      assert Floki.attribute(html, "[role=progressbar]", "aria-label") ==
               ["Upload of a.pdf", "Upload of b.pdf"]

      for tr <- Floki.find(html, "tbody[role=rowgroup] > tr"),
          do:
            assert(
              {Floki.attribute(tr, "role"), Floki.find(tr, "td:not([role=cell])")} ==
                {["row"], []}
            )
    end

    test "list_rows, list_row and show_more: a named group" do
      render(fn assigns ->
        ~H"""
        <ListRow.list_rows label="Keys">
          <ListRow.list_row title="A" navigate="/a" selected>
            <:actions><button>Remove</button></:actions>
          </ListRow.list_row>
          <ListRow.list_row title="B" id="b">
            <:content>Why</:content>
          </ListRow.list_row>
          <ListRow.show_more label="1 more"><ListRow.list_row title="C" /></ListRow.show_more>
        </ListRow.list_rows>
        """
      end)
      |> assert_conformant()
    end

    test "activity_feed: a named log, with a list for each section" do
      render(fn assigns ->
        ~H"""
        <ActivityFeed.activity_feed id="activity" label="Activity" follow>
          <ActivityFeed.activity_section label="Pack">
            <ActivityFeed.activity_item color="danger" code="mix test">Failed</ActivityFeed.activity_item>
          </ActivityFeed.activity_section>
        </ActivityFeed.activity_feed>
        """
      end)
      |> assert_conformant()
    end

    test "gallery and carousel: named regions with a list" do
      render(fn assigns ->
        ~H"""
        <Gallery.gallery id="screens" label="Screenshots">
          <:image src="/a.png" alt="The inbox">Inbox</:image>
          <:image src="/b.png" alt="A reply" />
        </Gallery.gallery>
        <Carousel.carousel id="projects" label="Projects">
          <:item><a href="/a">Harbor</a></:item>
          <:item><a href="/b">Tidemark</a></:item>
        </Carousel.carousel>
        """
      end)
      |> assert_conformant()
    end

    test "board: a named region, and columns named by their headings" do
      render(fn assigns ->
        ~H"""
        <Board.board :let={b} id="orders" label="Orders" on_drop="move">
          <Board.board_column
            :for={fold <- [true, false]}
            board={b}
            key={fold}
            title="New"
            open={!fold}
            on_collapse="fold"
          >
            <Board.board_card id="order-1" value={1} on_click="open" busy>Order 1</Board.board_card>
          </Board.board_column>
        </Board.board>
        """
      end)
      |> assert_conformant()
    end

    test "editable: the field points at its error" do
      render(fn assigns ->
        ~H"""
        <Editable.editable id="title" value="Plan" label="Title" on_save="rename" error="Too short" />
        <Editable.editable id="empty" label="Title" on_save="rename" />
        <Editable.editable id="fixed" value="Plan" label="Title" on_save="rename" disabled />
        """
      end)
      |> assert_conformant()
    end

    test "time_strip: a named group, with steps that are pressed and bars that are only a drawing" do
      html =
        render(fn assigns ->
          assigns = assign(assigns, from: ~U[2026-12-01 12:00:00Z], to: ~U[2026-12-01 12:10:00Z])

          ~H"""
          <TimeStrip.time_strip
            id="run"
            label="The run"
            from={@from}
            to={@to}
            steps={[%{label: "Test", from: @from, to: @to, color: "danger", tip: "Test, failed"}]}
            bars={[%{from: @from, to: @to, patch: "/events/1", tip: "mix test"}]}
            range={{@from, @to}}
            on_range="range"
          >
            <:trailing color="warning">Your review</:trailing>
            <:legend color="info">Commands</:legend>
          </TimeStrip.time_strip>
          """
        end)

      assert_conformant(html)
      doc = Floki.parse_fragment!(html)
      assert [_] = Floki.find(doc, "#run[role=group][aria-label='The run']")
      assert [_] = Floki.find(doc, "button[aria-pressed=true]")
      assert [_] = Floki.find(doc, "[aria-hidden=true] > a[tabindex='-1']")
    end

    test "gantt: a named group with a map as a slider, and bars and pins with names" do
      render(fn assigns ->
        assigns =
          Map.merge(assigns, %{now: ~U[2026-12-02 00:00:00Z], from: ~U[2026-12-01 00:00:00Z]})

        ~H"""
        <Gantt.gantt id="jobs" label="Jobs" now={@now} from={@from} marks={[%{at: @from}]}>
          <Gantt.gantt_heading>By hand</Gantt.gantt_heading>
          <Gantt.gantt_heading id="yours" open on_toggle="fold">Needs you</Gantt.gantt_heading>
          <Gantt.gantt_row id="ask" from={@from} title="Prices" on_open="open">
            <:content>May it start?</:content>
            <:actions><button type="button">Start</button></:actions>
          </Gantt.gantt_row>
          <Gantt.gantt_row
            from={@from}
            id="import"
            title="Import"
            open
            on_toggle="toggle"
            bars={[%{from: @from, to: nil, label: "Running", tip: "Since 0:00"}]}
            pins={[%{at: @now, label: "Errors", count: 2, href: "/errors"}]}
          />
        </Gantt.gantt>
        """
      end)
      |> assert_conformant()
    end
  end
end
