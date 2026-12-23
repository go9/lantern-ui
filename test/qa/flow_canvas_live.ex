defmodule LanternUI.QA.FlowCanvasLive do
  @moduledoc "One canvas that answers every event, a second one, and one in a modal."
  use Phoenix.LiveView
  use LanternUI

  @nodes [
    %{id: "repo", label: "repo", output: "repository"},
    %{id: "web", label: "web", output: "app", accepts: ["repository"]},
    %{id: "worker", label: "worker", output: "app", accepts: ["repository"]},
    %{id: "main", label: "main", accepts: ["app"]},
    %{id: "logs", label: "logs", accepts: ["app"]}
  ]
  @edges [
    %{source: "repo", target: "web"},
    %{source: "web", target: "main", label: "DATABASE_URL"}
  ]

  def mount(params, _session, socket) do
    many = for i <- 1..60, do: %{id: "n#{i}", label: "Box #{i}", output: "x", accepts: ["x"]}
    chain = for i <- 2..60, do: %{source: "n#{div(i, 3) + 1}", target: "n#{i}"}

    {:ok,
     assign(socket,
       nodes: if(params["many"], do: many, else: @nodes),
       edges: if(params["many"], do: chain, else: @edges),
       many: params["many"],
       ask: params["ask"],
       keep: params["keep"],
       selected: nil,
       log: [],
       ticks: 0,
       dir: params["dir"] || "ltr"
     )}
  end

  def render(assigns) do
    ~H"""
    <main dir={@dir} style="padding: 16px">
      <.flow_canvas
        id="flow"
        label="Services"
        nodes={@nodes}
        edges={@edges}
        selected={@selected}
        on_select="select"
        on_connect="connect"
        on_connect_empty="empty"
        on_refuse="refuse"
        on_move={@keep && "move"}
        on_reset={@keep && "reset"}
      >
        <:node :let={node}>
          <b>{node.label}</b>
          <button :if={node.id == "logs"} type="button" id="own" phx-click="own">Open</button>
        </:node>
      </.flow_canvas>
      <p>
        <button
          :for={what <- ~w(tick add remove-web remove-main relabel resize connect-worker)}
          id={what}
          phx-click={what}
        >{what} {what == "tick" && @ticks}</button>
      </p>
      <pre id="log">{Enum.join(@log, "\n")}</pre>
      <div :if={!@many}>
        <.flow_canvas
          id="second"
          label="Second"
          nodes={@nodes}
          edges={@edges}
          storage_key="qa-second"
          on_connect="connect"
        />
        <.modal id="modal">
          <.flow_canvas
            id="inner"
            label="In a dialog"
            nodes={@nodes}
            edges={@edges}
            on_connect="connect"
            selected="web"
            on_select="inner-select"
          />
        </.modal>
      </div>
      <div style="height: 1200px">below</div>
    </main>
    """
  end

  def handle_event("select", %{"id" => id}, socket),
    do: {:noreply, socket |> assign(selected: id) |> log("select #{inspect(id)}")}

  def handle_event("connect", %{"source" => source, "target" => target}, socket) do
    socket = log(socket, "connect #{source} #{target}")

    if socket.assigns.ask,
      do: {:noreply, socket},
      else: {:noreply, update(socket, :edges, &(&1 ++ [%{source: source, target: target}]))}
  end

  def handle_event("move", %{"id" => id, "x" => x, "y" => y}, socket),
    do: {:noreply, socket |> put(id, %{x: x, y: y}) |> log("move #{id} #{x} #{y}")}

  def handle_event("reset", _params, socket) do
    nodes = Enum.map(socket.assigns.nodes, &Map.drop(&1, [:x, :y]))
    {:noreply, socket |> assign(nodes: nodes) |> log("reset")}
  end

  def handle_event("tick", _params, socket), do: {:noreply, update(socket, :ticks, &(&1 + 1))}

  def handle_event("add", _params, socket) do
    node = %{id: "new", label: "new", accepts: ["app"]}
    {:noreply, update(socket, :nodes, &[node | &1])}
  end

  def handle_event("remove-" <> id, _params, socket),
    do: {:noreply, update(socket, :nodes, fn nodes -> Enum.reject(nodes, &(&1.id == id)) end)}

  def handle_event("relabel", _params, socket),
    do: {:noreply, put(socket, "web", %{label: "website"})}

  def handle_event("resize", _params, socket), do: {:noreply, put(socket, "web", %{height: 120})}

  def handle_event("connect-worker", _params, socket),
    do: {:noreply, update(socket, :edges, &(&1 ++ [%{source: "worker", target: "logs"}]))}

  def handle_event(event, params, socket),
    do:
      {:noreply,
       log(socket, "#{event} #{Enum.map_join(params, " ", fn {k, v} -> "#{k}=#{v}" end)}")}

  defp put(socket, id, changes) do
    update(socket, :nodes, fn nodes ->
      Enum.map(nodes, &if(&1.id == id, do: Map.merge(&1, changes), else: &1))
    end)
  end

  defp log(socket, line), do: update(socket, :log, &(&1 ++ [line]))
end
