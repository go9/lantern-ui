defmodule <%= @module %> do
  use <%= @web %>, :live_view
<%= @imports %>
  @impl true
  def mount(_params, _session, socket), do: {:ok, assign(socket, page_title: "<%= @title %>")}

  # Search, filter, sort and page are in the address, so reload, Back and a shared link work.
  @impl true
  def handle_params(params, _uri, socket), do: {:noreply, load(socket, params)}

  @impl true
  def handle_event("retry", _params, socket), do: {:noreply, load(socket, socket.assigns.params)}

  defp load(socket, params) do
    socket
    |> assign(params: params)
    |> assign_async(:page, fn -> {:ok, %{page: list_<%= @page %>(params)}} end)
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash}<%= @current %>>
      <.page_shell id="<%= @id %>-page" title="<%= @title %>" layout="strip">
        <.skeleton :if={!@page.ok? and !@page.failed} label="Loading" style="height: 20rem" />

        <.empty_state :if={@page.failed} kind="error" title="This list did not load">
          <:action><.button phx-click="retry">Try again</.button></:action>
        </.empty_state>

        <.data_table
          :if={@page.ok? and !@page.failed}
          id="<%= @id %>"
          rows={@page.result.rows}
          meta={@page.result.meta}
          path={~p"<%= @path %>"}
          row_navigate={&~p"<%= @path %>/#{&1.id}"}
          search_field={:name}
        >
          <:tab label="All" />
          <:tab
            :for={{status, count} <- @page.result.counts}
            label={status}
            count={count}
            filters={[%{field: "status", value: status}]}
          />
          <:col :let={row} label="Name" field={:name} sortable>{row.name}</:col>
          <:col :let={row} label="Status">
            <.badge color={status_color(row.status)}>{row.status}</.badge>
          </:col>
          <:col :let={row} label="Owner" hide_below="sm">{row.owner}</:col>
          <:col :let={row} label="Updated" field={:updated_on} sortable numeric hide_below="sm">
            {Calendar.strftime(row.updated_on, "%-d %b %Y")}
          </:col>
          <:empty>
            <.empty_state :if={@params["filters"]} kind="no_match" title="Nothing matches">
              <:action><.button patch={~p"<%= @path %>"}>Clear filters</.button></:action>
            </.empty_state>
            <.empty_state :if={!@params["filters"]} kind="first_use" title="Nothing here yet" />
          </:empty>
        </.data_table>
      </.page_shell>
    </Layouts.app>
    """
  end

  defp status_color("Active"), do: "success"
  defp status_color("Paused"), do: "warning"
  defp status_color(_), do: "neutral"

  # Sample data, to replace with your context. With Flop, `Flop.validate_and_run/3` returns
  # the rows and the meta for the same params.
  @per_page 10
  @names ~w(Aspen Birch Cedar Dogwood Elm Fir Ginkgo Hazel Ivy Juniper Larch Maple Oak Pine)

  defp list_<%= @page %>(params) do
    all =
      for {name, i} <- Enum.with_index(@names, 1) do
        %{
          id: i,
          name: name,
          status: Enum.at(["Active", "Paused", "Closed"], rem(i, 3)),
          owner: Enum.at(["Ada Lovelace", "Grace Hopper"], rem(i, 2)),
          updated_on: Date.add(~D[2026-01-20], -i)
        }
      end

    found = Enum.filter(all, &matches?(&1, params["filters"] || %{}))
    page = String.to_integer(params["page"] || "1")
    {field, direction} = sort(params)

    %{
      rows:
        found
        |> Enum.sort_by(&Map.fetch!(&1, field), direction)
        |> Enum.slice((page - 1) * @per_page, @per_page),
      counts: Enum.frequencies_by(all, & &1.status),
      meta: %{
        params: params,
        current_page: page,
        page_size: @per_page,
        total_count: length(found),
        total_pages: ceil(length(found) / @per_page)
      }
    }
  end

  defp matches?(row, filters) do
    Enum.all?(filters, fn
      {_, %{"field" => "status", "value" => status}} -> row.status == status
      {_, %{"field" => "name", "value" => text}} -> row.name =~ ~r/#{Regex.escape(text)}/i
    end)
  end

  defp sort(%{"order_by" => ["name" | _], "order_directions" => ["desc" | _]}), do: {:name, :desc}
  defp sort(%{"order_by" => ["name" | _]}), do: {:name, :asc}
  defp sort(%{"order_directions" => ["asc" | _]}), do: {:updated_on, {:asc, Date}}
  defp sort(_params), do: {:updated_on, {:desc, Date}}
end
