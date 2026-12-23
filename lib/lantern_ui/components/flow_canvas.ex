defmodule LanternUI.Components.FlowCanvas do
  @moduledoc """
  `flow_canvas/1` draws boxes and the lines between them, and people join two boxes by
  dragging from one to the other.

  The server owns the boxes, the lines, the selection and what may be joined. The browser owns
  the view, the drag and the line being drawn, so nothing under the pointer waits for the
  server. The page is laid out and readable before the script loads.
  """

  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Components.{Button, Icon}
  alias LanternUI.FlowLayout

  @pad 32

  @doc """
  Boxes on a canvas, with lines between them.

      <.flow_canvas
        id="services"
        label="Services"
        nodes={[
          %{id: "web", label: "web", output: "app"},
          %{id: "main", label: "main", accepts: ["app"]}
        ]}
        edges={[%{source: "web", target: "main", label: "DATABASE_URL"}]}
      />

  A box is a map with an `id` and a `label`. The rest is optional:

    * `output` - what a line from this box carries, such as `"app"`. Gives it an output handle.
    * `accepts` - the outputs this box takes, such as `["app"]`. Gives it an input handle.
    * `x` and `y` - its place. Boxes without one are placed for you, along the lines.
    * `width` and `height` - 200 by 64 unless you say so. A box grows with its text, so give a
      taller one its height and the layout leaves room.

  A line is a map with a `source` and a `target`, and an optional `label` and `line`: `"solid"`,
  `"dashed"` or `"live"`, which moves. Lines to boxes that are not there are left out.

  With `on_connect`, a line can be drawn from an output to every box that accepts it. Nothing is
  added until you add the edge, so you can ask for a name first:

      <.flow_canvas
        id="deps"
        label="Dependencies"
        nodes={@nodes}
        edges={@edges}
        selected={@selected}
        on_select="select"
        on_connect="connect"
        on_connect_empty="new_from"
      >
        <:node :let={node}><.badge>{node.kind}</.badge> {node.label}</:node>
      </.flow_canvas>

  The LiveView, or the component named in `phx-target`, answers:

      def handle_event("connect", %{"source" => source, "target" => target}, socket) do
        {:noreply, update(socket, :edges, &[%{source: source, target: target} | &1])}
      end

  The canvas is 26rem high. Give it another height with `class`.
  """
  attr(:id, :string, required: true, doc: "DOM id.")
  attr(:label, :string, required: true, doc: "What the canvas shows, for screen readers.")
  attr(:nodes, :list, required: true, doc: "The boxes: maps with `id` and `label`, see above.")
  attr(:edges, :list, default: [], doc: "The lines: maps with `source` and `target`, see above.")

  attr(:direction, :string,
    default: "right",
    values: ~w(right down),
    doc: "Where the lines go: from left to right, or from top to bottom."
  )

  attr(:selected, :string,
    default: nil,
    doc: "Id of the selected box. Its lines are highlighted."
  )

  attr(:start_at, :list,
    default: [],
    doc: "Ids of the boxes to show first when the canvas is too small for all of them."
  )

  attr(:on_select, :string,
    default: nil,
    doc: "Event with the `id` of the box that was pressed, or `nil` when nothing is selected."
  )

  attr(:on_connect, :string,
    default: nil,
    doc: "Event with `source` and `target` when two boxes are joined."
  )

  attr(:on_connect_empty, :string,
    default: nil,
    doc: "Event with `source`, `x` and `y` when a line ends on the empty canvas."
  )

  attr(:on_refuse, :string,
    default: nil,
    doc:
      "Event with `source` and `target` when the box does not accept the line. The canvas already says so."
  )

  attr(:on_move, :string,
    default: nil,
    doc:
      "Event with `id`, `x` and `y` after a box moved. Without it the browser remembers the place."
  )

  attr(:on_reset, :string,
    default: nil,
    doc: "Event for Reset layout. With `on_move`, clear the places you kept."
  )

  attr(:storage_key, :string,
    default: nil,
    doc: "Keep moved boxes in this browser, under this name, for the next visit."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")

  attr(:rest, :global, doc: "HTML and `phx-*` attributes. Events go to `phx-target`.")

  slot(:node, doc: "What is in a box: `:let` is the map from `nodes`. Without it, the label.")

  def flow_canvas(assigns) do
    boxes = boxes(assigns.nodes || [])
    by_id = Map.new(boxes, &{&1.id, &1})
    lines = lines(assigns.edges || [], by_id)

    boxes =
      FlowLayout.place(
        boxes,
        lines |> Enum.map(&{&1.source, &1.target}) |> Enum.sort(),
        if(assigns.direction == "down", do: 96, else: column_gap(lines)),
        assigns.direction
      )

    by_id = Map.new(boxes, &{&1.id, &1})
    selected = assigns.selected && to_string(assigns.selected)

    assigns =
      assigns
      |> assign(:boxes, Enum.map(boxes, &Map.put(&1, :selected, &1.id == selected)))
      |> assign(:lines, Enum.map(lines, &trace(&1, by_id, selected, assigns.direction)))
      |> assign(:view, view(boxes, Enum.map(assigns.start_at || [], fn id -> to_string(id) end)))
      |> assign(:joins, !!(assigns.on_connect || assigns.on_connect_empty))

    ~H"""
    <div
      id={@id}
      class={Class.merge(["lui-flow", @class])}
      phx-hook="LanternFlowCanvas"
      data-down={@direction == "down"}
      data-on-select={@on_select}
      data-on-connect={@on_connect}
      data-on-connect-empty={@on_connect_empty}
      data-on-refuse={@on_refuse}
      data-on-move={@on_move}
      data-on-reset={@on_reset}
      data-storage-key={@storage_key}
      {@rest}
    >
      <div
        class="lui-flow-view"
        data-part="view"
        role="group"
        aria-label={@label}
        aria-describedby={"#{@id}-keys"}
        tabindex="0"
        style={@view}
      >
        <div class="lui-flow-world" data-part="world">
          <svg class="lui-flow-lines" marker-end={"url(##{@id}-arrow)"} aria-hidden="true">
            <marker
              id={"#{@id}-arrow"}
              refX="6"
              refY="4"
              markerWidth="8"
              markerHeight="8"
              orient="auto"
            >
              <path d="M1 1 6 4 1 7" />
            </marker>
            <g
              :for={line <- @lines}
              :key={line.key}
              data-source={line.source}
              data-target={line.target}
              data-line={line.line}
              data-lit={line.lit}
            >
              <path d={line.path} />
              <text :if={line.label} x={line.x} y={line.y}>{line.label}</text>
            </g>
          </svg>
          <div
            :for={box <- @boxes}
            :key={box.id}
            id={"#{@id}-#{box.id}"}
            class="lui-flow-node"
            data-node={box.id}
            data-label={box.label}
            data-output={box.output}
            data-accepts={box.accepts}
            data-placed={box.placed}
            data-selected={box.selected}
            style={"--x:#{box.x};--y:#{box.y};--w:#{box.w};--h:#{box.h}"}
          >
            <button
              type="button"
              class="lui-flow-box"
              data-part="box"
              aria-label={box.label}
              aria-pressed={@on_select && to_string(box.selected)}
            />
            <div class="lui-flow-content">
              {if @node == [], do: box.label, else: render_slot(@node, box.node)}
            </div>
            <i :if={@joins && box.accepts} class="lui-flow-in" data-part="input" />
            <button
              :if={@joins && box.output}
              type="button"
              class="lui-flow-out"
              data-part="output"
              aria-label={"Connect #{box.label}"}
            />
          </div>
          <svg id={"#{@id}-draft"} class="lui-flow-lines" phx-update="ignore" aria-hidden="true">
            <path data-part="draft" />
          </svg>
        </div>
      </div>
      <div class="lui-flow-tools">
        <Button.button
          size="sm"
          variant="surface"
          type="button"
          data-part="reset"
          hidden={!(@on_reset && Enum.any?(@boxes, & &1.placed))}
        >
          Reset layout
        </Button.button>
        <Button.button
          :for={{part, label, icon} <- tools()}
          size="icon-sm"
          variant="surface"
          type="button"
          data-part={part}
          aria-label={label}
        >
          <Icon.icon name={icon} />
        </Button.button>
      </div>
      <p
        id={"#{@id}-status"}
        class="lui-flow-status"
        data-part="status"
        role="status"
        phx-update="ignore"
        phx-no-format
      ></p>
      <p id={"#{@id}-keys"} hidden>
        Arrow keys pan, plus and minus zoom, zero fits everything. On a box, arrow keys move it.
      </p>
      <ul :if={@lines != []} class="lui-sr-only" aria-label="Connections">
        <li :for={line <- @lines} :key={line.key}>{line.words}</li>
      </ul>
    </div>
    """
  end

  defp tools,
    do: [
      {"zoom-out", "Zoom out", "minus"},
      {"zoom-in", "Zoom in", "plus"},
      {"fit", "Fit to view", "arrows-pointing-out"}
    ]

  defp boxes(nodes) do
    for node <- Enum.uniq_by(nodes, &to_string(Map.get(&1, :id))) do
      {id, x, y} = {to_string(Map.get(node, :id)), Map.get(node, :x), Map.get(node, :y)}
      placed = is_number(x) and is_number(y)

      %{
        id: id,
        node: node,
        label: to_string(Map.get(node, :label) || id),
        output: (output = Map.get(node, :output)) && to_string(output),
        accepts: accepts(List.wrap(Map.get(node, :accepts))),
        x: if(placed, do: round(x)),
        y: if(placed, do: round(y)),
        w: size(Map.get(node, :width), 200),
        h: size(Map.get(node, :height), 64),
        placed: placed
      }
    end
  end

  defp accepts([]), do: nil
  defp accepts(outputs), do: Enum.map_join(outputs, "\n", &to_string/1)

  defp size(value, _default) when is_number(value) and value > 0, do: round(value)
  defp size(_value, default), do: default

  # One line for each pair of boxes that are there; the labels of a pair share it. In the order of
  # the edges, which is the order a screen reader hears.
  defp lines(edges, by_id) do
    pair = &{to_string(Map.get(&1, :source)), to_string(Map.get(&1, :target))}
    all = Enum.group_by(edges, pair)

    for edge <- Enum.uniq_by(edges, pair),
        {source, target} = pair.(edge),
        by_id[source] && by_id[target] do
      labels = for same <- all[{source, target}], label = Map.get(same, :label), do: label

      %{
        key: "#{source}\n#{target}",
        source: source,
        target: target,
        line: Map.get(edge, :line) || "solid",
        label: if(labels != [], do: Enum.join(labels, ", "))
      }
    end
  end

  defp column_gap(lines) do
    longest = lines |> Enum.map(&String.length(&1.label || "")) |> Enum.max(fn -> 0 end)
    (longest * 7 + 56) |> max(96) |> min(240)
  end

  defp trace(line, by_id, selected, direction) do
    {from, to} = {by_id[line.source], by_id[line.target]}
    {path, x, y} = FlowLayout.curve(from, to, direction)
    words = "#{from.label} connects to #{to.label}#{line.label && ": " <> line.label}"

    Map.merge(line, %{
      path: path,
      x: x,
      y: y,
      words: words,
      lit: selected in [line.source, line.target]
    })
  end

  # What the style sheet needs to show everything, or else the corner with the first boxes:
  # the area of all boxes and the corner to start at.
  defp view([], _start_at), do: "--gx:0;--gy:0;--gw:1;--gh:1;--sx:0;--sy:0"

  defp view(boxes, start_at) do
    {x, y} = corner(boxes)

    {start_x, start_y} =
      case Enum.filter(boxes, &(&1.id in start_at)) do
        [] -> corner([Enum.min_by(boxes, &{&1.x, &1.y})])
        first -> corner(first)
      end

    width = (boxes |> Enum.map(&(&1.x + &1.w)) |> Enum.max()) + @pad - x
    height = (boxes |> Enum.map(&(&1.y + &1.h)) |> Enum.max()) + @pad - y

    "--gx:#{x};--gy:#{y};--gw:#{width};--gh:#{height};--sx:#{start_x};--sy:#{start_y}"
  end

  defp corner(boxes) do
    {(boxes |> Enum.map(& &1.x) |> Enum.min()) - @pad,
     (boxes |> Enum.map(& &1.y) |> Enum.min()) - @pad}
  end
end
