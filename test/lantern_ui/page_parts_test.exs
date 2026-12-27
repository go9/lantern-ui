defmodule LanternUI.PagePartsTest do
  # What a page about one thing and a settings page need: small additions to several parts.
  use ExUnit.Case, async: true

  use Phoenix.Component
  use LanternUI
  use LanternUI.Agent
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  alias LanternUI.ARIAConformance

  defp parse(rendered), do: rendered |> rendered_to_string() |> Floki.parse_fragment!()
  defp attribute(doc, selector, name), do: Floki.attribute(doc, selector, name)
  defp count(doc, selector), do: doc |> Floki.find(selector) |> length()

  defp text(doc, selector),
    do: doc |> Floki.find(selector) |> Floki.text() |> String.split() |> Enum.join(" ")

  describe "meter" do
    test "quiet keeps the state, and a target has its place and its words" do
      assigns = %{}

      doc =
        parse(~H"""
        <.meter value={95} high={90} optimum={0} quiet />
        <.meter value={30} max={50} target={40} />
        <.meter value={30} target={40} value_text="Thirty" />
        <.meter value={30} target={40} shape="ring" />
        <.meter value={30} target={nil} />
        """)

      assert attribute(doc, "[data-quiet]", "data-state") == ["suboptimal"]

      assert attribute(doc, ".lui-meter-target", "style") ==
               ["inset-inline-start: 80.0%", "inset-inline-start: 40.0%"]

      assert attribute(doc, "[aria-valuetext]", "aria-valuetext") ==
               ["30, target 40", "Thirty", "30, target 40"]
    end
  end

  describe "status_dot" do
    test "an icon takes the place of the dot, and a line stands under the word" do
      assigns = %{}

      doc =
        parse(~H"""
        <.status_dot icon="user" color="warning" description="with production">Shared</.status_dot>
        <.status_dot>Plain</.status_dot>
        """)

      assert count(doc, "[data-icon] > .lui-icon") == 1
      assert count(doc, "[data-icon] > .lui-status-dot-mark") == 0
      assert text(doc, "[data-icon] small") == "with production"
      assert count(doc, ".lui-status-dot-mark") == 1
      assert text(doc, ".lui-status-dot:not([data-icon])") == "Plain"
    end
  end

  describe "steps" do
    test "small: a bar for each step, and the name of the one where it stands" do
      for {states, shown} <- [
            {["done", "waiting", nil], "B"},
            {["done", "done", nil], "B"},
            {["done", "done", "done"], "C"},
            {[nil, nil, nil], "A"}
          ] do
        assigns = %{steps: Enum.zip(~w(A B C), states)}

        doc =
          parse(~H"""
          <.steps size="sm" label="Domain">
            <:step :for={{title, state} <- @steps} title={title} state={state} />
          </.steps>
          """)

        assert attribute(doc, "ol", "aria-label") == ["Domain"]
        assert count(doc, "li") == 3
        assert text(doc, ".lui-steps-bars > [aria-hidden]") == shown
        assert text(doc, "li .lui-sr-only") =~ "A"
      end
    end

    test "small says the state in words, and no steps are no fault" do
      assigns = %{}

      doc =
        parse(~H"""
        <.steps size="sm" label="Domain"><:step title="Mail" state="waiting" /></.steps>
        """)

      assert text(doc, "[aria-current=step]") == "Mail (waiting)"

      assert parse(~H|<.steps size="sm" label="Domain"><:step :for={_ <- []} /></.steps>|)
             |> count("li") == 0
    end

    test "large: titles beside each other, with a line and a button, without numbers" do
      assigns = %{}

      doc =
        parse(~H"""
        <.steps size="lg" label="Domain">
          <:step title="Yours" description="Since October" state="done" />
          <:step title="Mail"><button>Check</button></:step>
        </.steps>
        """)

      assert attribute(doc, "ol", "data-size") == ["lg"]
      assert text(doc, "li:last-child .lui-steps-mark") == ""
      assert text(doc, "li:first-child p") == "Since October"
      assert count(doc, "li:last-child button") == 1
    end
  end

  describe "table" do
    test "a title above the rows of a kind, and a detail under a row" do
      assigns = %{open: true}

      html = ~H"""
      <.table>
        <.table_head>
          <:col>Name</:col><:col>Number</:col>
        </.table_head>
        <.table_body id="first" title="Delete these first">
          <.table_row>
            <:cell>Apps</:cell>
            <:cell>6</:cell>
            <:detail :if={@open}>Really?</:detail>
          </.table_row>
          <:empty>None</:empty>
        </.table_body>
        <.table_body>
          <.table_row>
            <:cell>B</:cell><:cell>1</:cell>
          </.table_row>
        </.table_body>
      </.table>
      """

      doc = parse(html)
      assert attribute(doc, "tbody", "aria-label") == ["Delete these first"]
      assert text(doc, "#first-title > th[scope=rowgroup]") == "Delete these first"
      assert text(doc, "tr + .lui-tr-detail > td[colspan]") == "Really?"
      assert count(doc, ".lui-tr-detail") == 1
      assert ARIAConformance.audit(rendered_to_string(html), []) == []
    end
  end

  describe "data_table" do
    test "row_indent moves rows in: nothing folds, nothing hides" do
      assigns = %{
        rows: [%{id: 1, d: 0}, %{id: 2, d: 1}, %{id: 3, d: 2}],
        meta: %{
          flop: %{},
          params: %{},
          current_page: 1,
          total_pages: 1,
          page_size: 9,
          total_count: 3
        }
      }

      doc =
        parse(~H"""
        <.data_table id="t" rows={@rows} meta={@meta} path="/" row_indent={& &1.d}>
          <:col :let={row} label="Name">{row.id}</:col>
        </.data_table>
        """)

      assert attribute(doc, ".lui-tree-cell", "style") == for(n <- 0..2, do: "--lui-depth: #{n}")
      assert count(doc, "[data-part=tree-toggle]") == 0
      assert count(doc, "tr[hidden]") == 0
      assert count(doc, "[phx-hook=LanternRowTree]") == 0
    end
  end

  describe "select" do
    test "wide_list" do
      assigns = %{}

      doc =
        parse(
          ~H|<.select name="a" wide_list options={["x"]} /><.select name="b" options={["x"]} />|
        )

      assert count(doc, "[data-wide-list]") == 1
    end
  end

  describe "settings_table" do
    test "names its columns, and each kind of setting" do
      assigns = %{}

      html = ~H"""
      <.settings_table id="plain">
        <.setting_row label="Seats">7</.setting_row>
      </.settings_table>
      <.settings_table id="kinds" columns={["In Acme", "Number"]}>
        <:group title="First">
          <.setting_row label="Apps">6</.setting_row>
        </:group>
        <:group title="With it">
          <.setting_row label="Members">5</.setting_row>
        </:group>
      </.settings_table>
      """

      doc = parse(html)
      assert text(doc, "#plain th") == "Setting Value Actions"
      assert text(doc, "#kinds thead th") == "In Acme Number Actions"
      assert attribute(doc, "#kinds tbody", "aria-label") == ["First", "With it"]
      assert text(doc, "#kinds tbody:last-child td:nth-child(2)") == "5"
      assert ARIAConformance.audit(rendered_to_string(html), []) == []
    end

    test "a row that saves by itself says so in the row" do
      assigns = %{}

      doc =
        parse(~H"""
        <.setting_row
          for="two"
          label="Two steps"
          description="For all"
          on_change="save"
          saved
          phx-target="2"
          id="row"
        >
          <input id="two" name="two" />
        </.setting_row>
        """)

      assert attribute(doc, "form", "phx-change") == ["save"]
      assert attribute(doc, "form", "phx-value-setting") == ["two"]
      assert attribute(doc, "form", "phx-target") == ["2"]
      assert attribute(doc, "tr", "id") == ["row"]
      assert attribute(doc, "label", "for") == ["two"]
      assert attribute(doc, "fieldset", "aria-describedby") == ["two-setting-help"]
      assert text(doc, "#two-setting-help") == "For all"
      assert text(doc, "td:last-child [role=status]") == "Saved"
    end

    test "an error, a reason, a button and a form under the row" do
      assigns = %{}

      doc =
        parse(~H"""
        <.setting_row for="n" label="Name" error="Is taken" disabled disabled_reason="Owners only">
          <input id="n" name="n" />
          <:actions><button>Change</button></:actions>
          <:detail>
            <form id="under"></form>
          </:detail>
        </.setting_row>
        """)

      assert text(doc, "[role=alert]") == "Is taken"
      assert attribute(doc, "fieldset", "disabled") != []
      assert text(doc, "#n-setting-help") == "Owners only"
      assert count(doc, "td form") == 1
      assert count(doc, ".lui-tr-detail #under") == 1
      assert text(doc, "td:last-child button") == "Change"
    end
  end

  describe "agent_asks block" do
    test "the first three beside each other, under a title with its link" do
      assigns = %{ids: [1, 2, 3, 4]}

      html = ~H"""
      <.agent_asks id="asks" variant="block" title="4 things need you">
        <:actions><a href="/all">Show all</a></:actions>
        <:ask :for={id <- @ids} id={id} title={"Q#{id}"}>
          <.agent_ask
            id={"q#{id}"}
            variant="plain"
            title={"Q#{id}"}
            submit_label="Merge"
            decline={false}
          >
            Why
          </.agent_ask>
        </:ask>
      </.agent_asks>
      """

      doc = parse(html)
      assert attribute(doc, "section", "aria-labelledby") == ["asks-title"]
      assert text(doc, "h2") == "4 things need you"
      assert text(doc, ".lui-agent-asks-head a") == "Show all"
      assert attribute(doc, "form", "id") == ~w(q1 q2 q3)
      assert text(doc, "#q1 [type=submit]") == "Merge"
      assert count(doc, "#q1-no") == 0
      assert count(doc, "[phx-hook=LanternAgentAsks]") == 0
      assert ARIAConformance.audit(rendered_to_string(html), []) == []
    end

    test "is not there when nothing is asked, and has to say what it is" do
      assigns = %{}

      assert rendered_to_string(~H"""
             <.agent_asks id="asks" variant="block" title="Nothing">
               <:ask :for={_ <- []} id="" title="" />
             </.agent_asks>
             """) == ""

      assert_raise ArgumentError, ~r/needs a title/, fn ->
        rendered_to_string(
          ~H|<.agent_asks id="asks" variant="block"><:ask id="1" title="Q" /></.agent_asks>|
        )
      end
    end
  end
end
