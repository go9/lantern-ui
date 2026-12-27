defmodule LanternUI.QA.TablePartsLive do
  @moduledoc false
  use Phoenix.LiveView
  use LanternUI

  @long "A title that is much too long for the width that a column of a table has on any screen"
  @rows for id <- 1..4, do: %{id: id, depth: rem(id + 1, 2), title: "#{id} #{@long}"}

  def mount(_params, _session, socket), do: {:ok, assign(socket, rows: @rows)}

  def handle_params(params, _uri, socket) do
    {:noreply,
     assign(socket,
       meta: %{params: Map.take(params, ["filters"]), flop: %{}, page_size: 10, total_count: 4},
       view: params["view"]
     )}
  end

  def handle_event(_event, _params, socket), do: {:noreply, socket}

  def render(assigns) do
    ~H"""
    <div style="padding: 1rem">
      <.data_table
        id="parts"
        rows={@rows}
        meta={@meta}
        path="/table_parts"
        active_view={@view}
        search_field={:title}
        filter_picker
        column_settings
        row_depth={& &1.depth}
        row_open={fn _ -> true end}
        row_selectable={&(&1.id != 1)}
        simple_phone
        flush
      >
        <:filter field={:state} label="State" options={~w(open done)} />
        <:filter_footer><button id="foot" type="button">Foot</button></:filter_footer>
        <:col :let={row} label="Title" truncate>{row.title}</:col>
        <:col :let={row} label="Note" truncate hide_below="sm">{row.title}</:col>
        <:col label="State" hide_below="sm">Open</:col>
        <:stacked>Open</:stacked>
        <:row_action :let={row}>
          <.row_menu :if={row.id > 1} id={"menu-#{row.id}"}>
            <.dropdown_button>Copy</.dropdown_button>
          </.row_menu>
        </:row_action>
        <:bulk_action label="Finish" event="finish" />
        <:board>
          <.board :let={b} id="parts-board" label="Board" on_drop="move" flush>
            <.board_column board={b} key="open" title="Open">
              <.board_card id="card" value={1}>Card</.board_card>
            </.board_column>
          </.board>
        </:board>
      </.data_table>
      <.data_table id="loading" rows={[]} meta={@meta} path="/table_parts" loading={2}>
        <:col label="Name">Ada</:col>
        <:col label="Role">Owner</:col>
        <:col label="Seats" numeric>3</:col>
      </.data_table>
      <.data_table
        :for={{id, scroll?} <- [{"log", true}, {"log-wraps", false}]}
        id={id}
        rows={@rows}
        meta={@meta}
        path="/table_parts"
        search_field={:title}
        quick_filters_scroll={scroll?}
        align="top"
        row_toggle={&if(&1.id != 1, do: "open")}
        row_expanded={&(&1.id == 2)}
      >
        <:tab :for={n <- 1..9} label={"Changed by #{n}"} count={n} />
        <:col :let={row} label="Title">Row {row.id}</:col>
        <:col label="State">
          <.badge>Open</.badge>
        </:col>
        <:col label="Check">
          <.status_dot icon="check">Passed</.status_dot>
        </:col>
        <:col label="Small">
          <.button size="xs">Go</.button><.avatar initials="A" size="xs" /><.kbd>K</.kbd>
        </:col>
        <:second_line>A second line</:second_line>
        <:row_detail>Details</:row_detail>
        <:row_action :let={row}>
          <.row_menu id={"#{id}-menu-#{row.id}"}>
            <.dropdown_button>Copy</.dropdown_button>
          </.row_menu>
        </:row_action>
      </.data_table>
      <.data_table id="sizes" rows={@rows} meta={@meta} path="/table_parts">
        <:col :let={row} label="Name">Row {row.id}</:col>
        <:col :let={row} label="Files" numeric>{row.id}</:col>
        <:col label="Size" numeric></:col>
        <:col :let={row} label="A name for a number that is itself long" numeric>{row.title}</:col>
      </.data_table>
      <.alert id="quiet" variant="quiet" color="info">Quiet</.alert>
      <.alert id="soft" color="info">Soft</.alert>
      <.status_glyph id="grey" status="done" muted />
      <.status_glyph id="green" status="done" />
    </div>
    """
  end
end
