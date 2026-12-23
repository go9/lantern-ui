defmodule LanternUI.QA.ChartsLive do
  @moduledoc false
  use Phoenix.LiveView
  use LanternUI

  @series [
    %{id: :collection, label: "Collection", ys: [-18, 26, 41, 22, 56]},
    %{id: :inventory, label: "Inventory", ys: [32, -12, 19, 33, -9]}
  ]
  @before %{id: :collection, label: "Previous period", ys: [-12, 18, 28, 14, 39]}
  @months ~w(Apr May Jun Jul Aug)

  def mount(params, _session, socket) do
    {:ok,
     assign(socket,
       type: params["type"] || "line",
       orientation: params["orientation"] || "vertical",
       theme: if(params["theme"] == "dark", do: "dark", else: "light"),
       series: Enum.map(@series, &points/1),
       comparison: [points(@before)],
       selected: nil,
       page_title: "Charts QA"
     ), layout: false}
  end

  defp points(series),
    do: Map.put(series, :points, Enum.zip_with(@months, series.ys, &%{x: &1, y: &2}))

  def handle_event("select", payload, socket), do: {:noreply, assign(socket, selected: payload)}

  def render(assigns) do
    ~H"""
    <main
      class={@theme}
      style="min-height: 100vh; padding: 1rem; background: var(--lantern-surface-sunken)"
    >
      <.chart_card title="Portfolio value" value="$8,420">
        <:actions><.button size="sm">6 months</.button></:actions>
        <.time_series_chart
          id="qa-time-series"
          aria_label="Portfolio value per month"
          series={@series}
          type={@type}
          orientation={@orientation}
          curve="monotone"
          comparison={@comparison}
          annotations={[%{x: "Jun", label: "Mid period"}]}
          on_select="select"
        />
      </.chart_card>
      <p :if={@selected} id="qa-selected">{Jason.encode!(@selected)}</p>
    </main>
    """
  end
end
