defmodule <%= @module %> do
  use <%= @web %>, :live_view
<%= @imports %>
  @periods %{"7" => 7, "30" => 30, "90" => 90}

  @impl true
  def mount(_params, _session, socket), do: {:ok, assign(socket, page_title: "<%= @title %>")}

  # The period is in the address: `<%= @path %>?days=7`.
  @impl true
  def handle_params(params, _uri, socket) do
    {:noreply, socket |> assign(days: Map.get(@periods, params["days"], 30)) |> load()}
  end

  @impl true
  def handle_event("retry", _params, socket), do: {:noreply, load(socket)}

  defp load(%{assigns: %{days: days}} = socket) do
    assign_async(socket, :report, fn -> {:ok, %{report: get_report(days)}} end)
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash}<%= @current %>>
      <.page_shell id="<%= @id %>-page" title="<%= @title %>" layout="strip">
        <.stack gap="lg">
          <.index_toolbar>
            <:views>
              <.tabs_list
                id="period"
                variant="segmented"
                role="radiogroup"
                active_tab={to_string(@days)}
                aria-label="Period"
              >
                <:tab :for={days <- ~w(7 30 90)} name={days} patch={~p"<%= @path %>?days=#{days}"}>
                  {days} days
                </:tab>
              </.tabs_list>
            </:views>
          </.index_toolbar>

          <.skeleton :if={!@report.ok? and !@report.failed} label="Loading" style="height: 20rem" />

          <.empty_state :if={@report.failed} kind="error" title="The numbers did not load">
            <:action><.button phx-click="retry">Try again</.button></:action>
          </.empty_state>

          <.empty_state
            :if={@report.ok? and !@report.failed and @report.result.orders == 0}
            kind="first_use"
            title="No orders in this period"
          />

          <.stack :if={@report.ok? and !@report.failed and @report.result.orders > 0} gap="lg">
            <.stat_grid>
              <:stat label="Orders" value={@report.result.orders} />
              <:stat label="Per day" value={@report.result.per_day} />
              <:stat label="Best day" value={@report.result.best} />
            </.stat_grid>

            <.chart_card title="Orders per day">
              <.time_series_chart
                id="orders-per-day"
                type="bar"
                series={[%{label: "Orders", points: @report.result.points}]}
                aria_label="Orders per day"
              />
            </.chart_card>
          </.stack>
        </.stack>
      </.page_shell>
    </Layouts.app>
    """
  end

  # Sample data, to replace with your context.
  defp get_report(days) do
    points = for i <- 1..days, do: %{x: Date.add(~D[2026-01-20], i - days), y: 8 + rem(i * 7, 11)}
    orders = points |> Enum.map(& &1.y) |> Enum.sum()

    %{
      points: points,
      orders: orders,
      per_day: Float.round(orders / days, 1),
      best: points |> Enum.map(& &1.y) |> Enum.max()
    }
  end
end
