defmodule LanternUI.TranslateTest do
  # Not async: the config is global.
  use ExUnit.Case

  use LanternUI
  import Phoenix.Component
  import Phoenix.LiveViewTest

  def translate("Close"), do: "Schließen"
  def translate("Actions"), do: "Aktionen"

  def mark(text), do: "[" <> text <> "]"

  defp use_translator(function) do
    Application.put_env(:lantern_ui, :translate, {__MODULE__, function})
    on_exit(fn -> Application.delete_env(:lantern_ui, :translate) end)
  end

  test "an app translates the texts of the popups in one place" do
    use_translator(:translate)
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

  test "every text inside a component is translated" do
    use_translator(:mark)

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

    doc = Floki.parse_fragment!(html)

    texts =
      Floki.text(doc, sep: "\n") <>
        "\n" <>
        Enum.map_join(~w(aria-label title placeholder), "\n", fn name ->
          doc |> Floki.attribute("[#{name}]", name) |> Enum.join("\n")
        end)

    left =
      for line <- String.split(texts, "\n"),
          line =~ ~r/[a-z]{2}/i,
          # `esc` is the name of a key.
          not String.contains?(line, "[") and String.trim(line) != "esc",
          do: String.trim(line)

    assert Enum.uniq(left) == []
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
