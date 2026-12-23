defmodule LanternUI.TranslateTest do
  # Not async: the config is global.
  use ExUnit.Case

  use LanternUI
  use LanternUI.Agent
  import Phoenix.Component
  import Phoenix.LiveViewTest

  test "an app translates the texts of the popups in one place" do
    LanternUI.TestGettext.use("de")
    assigns = %{}

    html =
      rendered_to_string(~H"""
      <.modal id="m">x</.modal>
      <.sheet id="s">x</.sheet>
      <.dropdown id="d">x</.dropdown>
      """)

    assert html |> Floki.parse_fragment!() |> Floki.attribute("button", "aria-label") ==
             ~w(Schließen Schließen Aktionen)
  end

  test "every text of the agent components is translated" do
    LanternUI.TestGettext.use()
    soon = DateTime.add(DateTime.utc_now(), 60)

    changes =
      for {change, id} <- Enum.with_index(~w(added removed added)), do: %{id: id, change: change}

    entries =
      for {ref, done?} <- [{"0", false}, {"1", true}, {"2", true}, {"3", true}, {"4", true}],
          do: %Phoenix.LiveView.UploadEntry{
            ref: ref,
            client_name: "7",
            done?: done?,
            valid?: true
          }

    upload = %Phoenix.LiveView.UploadConfig{
      ref: "u",
      name: :files,
      entries: entries,
      errors: [{"u", :too_many_files}, {"1", :too_large}, {"2", :not_accepted}, {"3", :external}]
    }

    assigns = %{changes: changes, soon: soon, later: DateTime.add(soon, 600), upload: upload}

    html =
      rendered_to_string(~H"""
      <.loading_state />
      <.thinking>
        <:step state="failed">7</:step>
      </.thinking>
      <.thinking state="done" more={7}>
        <:step>7</:step>
      </.thinking>
      <.agent_ask :for={type <- ~w(approve yes_no text)} id={type} type={type} title="7" />
      <.agent_ask :for={state <- ~w(working done)} id={state} state={state} title="7" />
      <.agent_asks id="asks">
        <:ask :for={n <- 1..2} id={n} title="7">7</:ask>
      </.agent_asks>
      <.approval_card id="card" label="7" on_submit="s" on_dismiss="d">
        <:page id="1"><.choices name="7" options={["7"]} recommended="7" /></:page>
        <:page id="2">7</:page>
      </.approval_card>
      <.approval_expired
        :for={state <- ~w(waiting sending expired timed_out failed approved declined)}
        id={state}
        state={state}
        title="7"
        reason="7"
        expires_at={@soon}
      />
      <.approval_expired id="later" title="7" expires_at={@later} />
      <.approval_expired id="open" title="7" />
      <.diff_table title="7" rows={@changes} on_toggle="t">
        <:col :let={r} label="7">{r.id}</:col>
      </.diff_table>
      <.diff_table title="7" rows={@changes} applied>
        <:col :let={r} label="7">{r.id}</:col>
      </.diff_table>
      <.filter_table label="7" rows={[]} on_change="f">
        <:col label="7" /><:filter value="7">7</:filter>
      </.filter_table>
      <.records_table
        :for={rows <- [[], [%{id: 7, name: "7"}]]}
        id={"r#{length(rows)}"}
        label="7"
        rows={rows}
        on_select="s"
        on_sort="s"
      >
        <:col label="7" sortable>7</:col>
        <:col label="8" pending={fn _ -> true end}>7</:col>
        <:new_col on_click="n">7</:new_col>
      </.records_table>
      <.insight_cards>
        <:card :for={_ <- 1..2}>
          <.insight_chart label="7">
            <:series :for={n <- ["7", "8"]} name={n} values={[7, 8]} />
          </.insight_chart>
        </:card>
      </.insight_cards>
      <.credential_setup
        :for={state <- ~w(editing checking connected)}
        id={state}
        state={state}
        title="7"
      >
        <:field name="k" label="7" ending="7" />
      </.credential_setup>
      <.task_plan
        :for={state <- ~w(proposed running waiting done stopped failed)}
        title="7"
        state={state}
        started_at={@soon}
        finished_at={@later}
        on_edit="e"
        on_run="r"
        on_stop="s"
        on_restart="r"
        on_approve="a"
        on_skip="s"
      >
        <:step :for={state <- ["skipped", "failed", state]} state={state} ask="7">7</:step>
      </.task_plan>
      <.task_row :for={state <- ~w(running retrying failed done)} state={state}>7</.task_row>
      <.tool_chips :for={on_more <- [nil, "m"]} label="7" more={7} on_more={on_more}>
        <:file name="7" />
      </.tool_chips>
      <.agent_screen name="7" recording_since={@soon} />
      <.agent_screen name="7" connecting />
      <.agent_avatar :for={state <- ~w(working waiting)} name="7" state={state} />
      <.streaming_text streaming on_retry="r" on_feedback="f">
        7 <:source title="7" />
        <:follow_up>7</:follow_up>
      </.streaming_text>
      <.streaming_text>
        7 <:source :for={_ <- 1..2} title="7" />
      </.streaming_text>
      <.sent_message text="7" on_edit="e" />
      <.code_block code="7" />
      <.code_block code="7" old="8" />
      <.context_cards />
      <.recommendation_card :for={accepted <- [true, false]} title="7" accepted={accepted}>
        <:option :for={n <- 0..3} value={"#{n}"} title="7" confidence={n}>7</:option>
      </.recommendation_card>
      <.automation_sentence
        :for={enabled <- [nil, true, false]}
        on_change="w"
        on_toggle="t"
        enabled={enabled}
      />
      <.automation_sentence title="7" value="{7}" on_change="w">
        <:option
          :for={kind <- ~w(trigger filter action channel schedule)}
          value="7"
          label="7"
          kind={kind}
        />
      </.automation_sentence>
      <.fine_tune_card :for={state <- [nil, "working", "edited"]} title="7" state={state} on_change="t">
        <:select name="7" label="7" options={["7"]} />
      </.fine_tune_card>
      <.flowchart id="flow" label="7" on_reset="r">
        <:step id="7" title="7" /><:step id="8" title="7">7</:step>
      </.flowchart>
      <.selection_actions :for={state <- ~w(idle working review)} state={state} on_action="a">
        7
        <:action name="7" more>7</:action>
      </.selection_actions>
      <.prompt_bar
        id="prompt"
        on_send="s"
        on_change="c"
        on_remove="r"
        upload={@upload}
        max_length={7}
        paste_as_file={7}
        dictation
      >
        <:source :for={connected <- [true, false]} name="7" connected={connected} />
        <:command name="7" />
        <:tools>
          <.model_picker on_change="m" search levels={["7"]}>
            <:model :for={group <- ["7", "8"]} value={group} group={group}>7</:model>
          </.model_picker>
        </:tools>
        <:action value="7">7</:action>
      </.prompt_bar>
      <.prompt_bar id="stop" on_send="s" on_change="c" upload={@upload} streaming on_stop="s" />
      <.chat>
        <.chat_message from="user" time="7">7</.chat_message>
      </.chat>
      <.search />
      <.sidebar_nav list_label="7"><:chat label="7" /></.sidebar_nav>
      <.sidebar_nav><:chat label="7" /></.sidebar_nav>
      """)

    assert untranslated(html) == []
  end

  test "every text inside a component is translated" do
    LanternUI.TestGettext.use()

    meta = %{
      flop: %{page_size: 10},
      params: %{},
      current_page: 1,
      total_pages: 2,
      total_count: 12,
      page_size: 10
    }

    assigns = %{meta: meta, rows: [%{id: 1, name: "7"}]}

    html =
      rendered_to_string(~H"""
      <.data_table
        id="t"
        rows={@rows}
        meta={@meta}
        path="/"
        views={["table", "cards"]}
        column_settings
        expandable
        search_field={:name}
        selected_ids={[1]}
        page_size_options={[10, 20]}
      >
        <:col :let={row} label="7" field={:name} sortable>{row.name}</:col>
        <:col :let={row} label="7" field={:id}>{row.id}</:col>
        <:filter field={:name} label="7" type={:text} />
        <:filter field={:id} label="7" type={:date_range} />
        <:filter field={:kind} label="7" options={[{"7", 7}]} />
        <:bulk_action>7</:bulk_action>
        <:row_action>7</:row_action>
      </.data_table>
      <.select name="s" options={[{"7", 7}]} value={7} clearable searchable />
      <.select name="s" options={[]} />
      <.autocomplete name="a" options={[]} />
      <.command id="c">7</.command>
      <.time_series_chart id="ts" series={[]} />
      <.row_menu id="rm">7</.row_menu>
      <.alert closable>7</.alert>
      <.meter value={7} />
      <.media_tile />
      <.host_badge host="7" coming_soon />
      <.price_cell label="7" count={2} />
      <.top_shell id="top">
        <:brand>7</:brand>
        <:nav>7</:nav>
        <:search><.command_trigger target="c" /></:search>
        7
      </.top_shell>
      <.waterfall>
        <.waterfall_lane
          :for={status <- ~w(done active pending danger warning)}
          label="7"
          status={status}
        />
      </.waterfall>
      <.page_shell id="p" title="7" home="/" actions={[%{label: "7"}]} notice={%{title: "7"}}>
        7
      </.page_shell>
      <.log_view copy><.log_line severity="error" text="7" /></.log_view>
      <.diff_viewer old="7" new="8" />
      <.loading />
      <.breadcrumb
        id="b"
        home="/"
        items={for n <- 1..6, do: %{label: "#{n}", path: "/"}}
      />
      <.settings_page title="7"><:nav patch="/">7</:nav>7</.settings_page>
      <.settings_form id="f" title="7" dirty for={to_form(%{})}>
        7
      </.settings_form>
      <.danger_zone>7</.danger_zone>
      <.app_shell id="shell">
        <:brand>7</:brand>
        <:sidebar><.nav_item label="7" navigate="/" /></:sidebar>
        7
      </.app_shell>
      """)

    assert untranslated(html) == []
  end

  test "a language has its own form for each number, and errors come from the errors of the app" do
    LanternUI.TestGettext.use("pl")

    for {count, bar} <- [{1, "1 element"}, {2, "2 elementy"}, {5, "5 elementów"}] do
      assigns = %{count: count}

      assert rendered_to_string(~H|<.selection_bar count={@count}>x</.selection_bar>|) =~
               "Zaznaczono #{bar}"
    end

    error = {"should be at least %{count} character(s)", count: 3, kind: :min, fields: [:name]}
    form = to_form(%{"name" => "x"}, as: :user, errors: [name: error], action: :validate)
    assigns = %{form: form}
    assert rendered_to_string(~H|<.input field={@form[:name]} />|) =~ "co najmniej 3 znaki"
  end

  test "English has a form for one" do
    assert LanternUI.Shared.translate({"1 file", "%{count} files"}, count: 1) == "1 file"
    assert LanternUI.Shared.translate({"1 file", "%{count} files"}, count: 0) == "0 files"
  end

  test "the file with all words is up to date" do
    assert File.read!(LanternUI.Words.path()) == LanternUI.Words.pot(),
           ~s|run MIX_ENV=test mix run -e "LanternUI.Words.write()"|
  end

  # Also what a hook writes.
  @words ~w(aria-label title placeholder data-text data-placeholder data-listening
    data-no-microphone data-paste-name data-too-long)

  defp untranslated(html) do
    doc = Floki.parse_fragment!(html)

    texts =
      Floki.text(doc, sep: "\n") <>
        "\n" <>
        Enum.map_join(@words, "\n", fn name ->
          doc |> Floki.attribute("[#{name}]", name) |> Enum.join("\n")
        end)

    left =
      for line <- String.split(texts, "\n"),
          line =~ ~r/[a-z]{2}/i,
          # `esc` is the name of a key.
          not String.contains?(line, "[") and String.trim(line) != "esc",
          do: String.trim(line)

    Enum.uniq(left)
  end

  test "no attribute has English text as its default" do
    modules =
      Map.values(LanternUI.__components__()) ++ Map.values(LanternUI.Agent.__components__())

    english =
      for module <- modules,
          {component, %{kind: :def, attrs: attrs}} <- module.__components__(),
          %{name: name, opts: opts} <- attrs,
          text = opts[:default],
          is_binary(text) and text =~ ~r/^[A-Z%]| /,
          do: "#{component} #{name}=#{inspect(text)}"

    assert english == []
  end
end
