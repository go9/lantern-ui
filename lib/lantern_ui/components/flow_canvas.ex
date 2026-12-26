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
  alias LanternUI.{FlowLayout, Shared}
  alias Phoenix.LiveView.JS

  @pad 32
  # The name above a column, which fits in the space around the boxes.
  @name_height 28

  # What the hook says while a line is drawn. It fills in the names.
  @words %{
    none: "Nothing here can take %{from}.",
    keys:
      "Connect %{from}: Tab goes through the boxes that can take it, Enter connects, Escape stops.",
    new: "Enter now makes a new one.",
    to: "Connect %{from} to…",
    target: "%{to}, %{at} of %{count}. Enter connects.",
    no: "%{from} cannot connect to %{to}.",
    joined: "%{from} is already connected to %{to}.",
    offline: "Not connected. Try again in a moment."
  }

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
    * `width` and `height` - 200 by 64 unless you say so, and higher for a long label. A box
      grows with what you put in it, so give a taller one its height and the layout leaves room.
    * `column` - the name above its column, such as `"Apps"`. Give one to every box: the columns are
      then in the order the names first come, and no longer follow the lines. With
      `direction="down"` they are rows.
    * `muted` - `true` for something that is not there yet, or not here: a dashed, quiet box.

  A line is a map with a `source` and a `target`, and an optional `label` and `line`: `"solid"`,
  `"dashed"` or `"live"`, which moves. Lines to boxes that are not there are left out. Keys may
  be atoms or strings.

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
        <:title :let={node}>{node.label}</:title>
        <:node :let={node}><.badge>{node.kind}</.badge></:node>
      </.flow_canvas>

  The LiveView, or the component named in `phx-target`, answers:

      def handle_event("connect", %{"source" => source, "target" => target}, socket) do
        {:noreply, update(socket, :edges, &[%{source: source, target: target} | &1])}
      end

  To say no with a reason, answer `{:reply, %{error: "main is read-only."}, socket}`. The canvas
  shows it, for any of its events.

  Boxes that people have seen stay where they are when others come, until they reload the page
  or press Reset layout. People can move them too. With `on_move` the server has the last word:
  put the new `x` and `y` in `nodes`, or the box goes back. `readonly` leaves only the view and
  the selection.

  The canvas is as high as its boxes need, between 18rem and 35rem. Give it a height of its own
  with `class`.

  A phone shows all boxes at first, however small, and people zoom in. With `direction="down"` a
  long chain stays readable there.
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
    doc:
      "Ids of the boxes to show first when the canvas is too small for all of them. " <>
        "A phone shows them all."
  )

  attr(:on_select, :string,
    default: nil,
    doc: "Event with the `id` of the box that was pressed, or `nil` when nothing is selected."
  )

  attr(:on_connect, :string,
    default: nil,
    doc: "Event with `source` and `target` when two boxes are joined. Without it no handles."
  )

  attr(:on_disconnect, :string,
    default: nil,
    doc:
      "Event with `source` and `target` when a line is removed. Without it lines cannot be selected."
  )

  attr(:on_connect_empty, :string,
    default: nil,
    doc:
      "With `on_connect`: event with `source`, `x` and `y` when a line ends on the empty canvas."
  )

  attr(:on_refuse, :string,
    default: nil,
    doc:
      "Event with `source` and `target` when the box does not accept the line. The canvas already says so."
  )

  attr(:on_move, :string,
    default: nil,
    doc:
      "Event with `id`, `x` and `y` after a box moved. Without it the place lasts for this visit."
  )

  attr(:on_reset, :string,
    default: nil,
    doc: "Event for Reset layout. With `on_move`, clear the places you kept."
  )

  attr(:storage_key, :string,
    default: nil,
    doc:
      "Without `on_move`: keep moved boxes in this browser, under this name, for the next visit."
  )

  attr(:readonly, :boolean,
    default: false,
    doc: "No moving, joining or removing. Selecting, panning and zooming still work."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")

  attr(:rest, :global, doc: "HTML and `phx-*` attributes. Events go to `phx-target`.")

  slot(:title,
    doc: "Head of a box, with a line under it. `:let` as in `:node`, which is then the rest."
  )

  slot(:node, doc: "What is in a box: `:let` is the map from `nodes`. Without it, the label.")

  def flow_canvas(assigns) do
    for name <- [:on_connect_empty, :on_refuse],
        assigns[name] && !assigns.on_connect,
        do: raise(ArgumentError, "flow_canvas: `#{name}` needs `on_connect`")

    if assigns.storage_key && assigns.on_move,
      do: raise(ArgumentError, "flow_canvas: `storage_key` keeps nothing with `on_move`")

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
    cuts = !!(assigns.on_disconnect && !assigns.readonly)
    {view, height} = view(boxes, Enum.map(assigns.start_at || [], fn id -> to_string(id) end))
    {style, rest} = Map.pop(assigns.rest, :style)

    assigns =
      assigns
      |> assign(:boxes, Enum.map(boxes, &Map.put(&1, :selected, &1.id == selected)))
      |> assign(
        :lines,
        Enum.map(lines, &Map.put(trace(&1, by_id, selected, assigns.direction), :cut, cuts))
      )
      |> assign(view: view, style: "--lui-flow-h:#{height}px;#{style}", rest: rest)
      |> assign(:columns, column_names(boxes, assigns.direction))
      |> assign(joins: !!(assigns.on_connect && !assigns.readonly), cuts: cuts)

    ~H"""
    <div
      id={@id}
      class={Class.merge(["lui-flow", @class])}
      style={@style}
      phx-hook="LanternFlowCanvas"
      data-down={@direction == "down"}
      data-on-select={@on_select}
      data-on-connect={unless_readonly(@on_connect, @readonly)}
      data-on-connect-empty={@on_connect_empty}
      data-on-disconnect={unless_readonly(@on_disconnect, @readonly)}
      data-on-refuse={@on_refuse}
      data-on-move={@on_move}
      data-on-reset={@on_reset}
      data-storage-key={@storage_key}
      data-readonly={@readonly}
      data-words={words(@on_connect, @readonly)}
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
        <div
          class="lui-flow-world"
          data-part="world"
          phx-mounted={JS.ignore_attributes("data-ready")}
        >
          <.edges id={@id} lines={@lines} />
          <p
            :for={column <- @columns}
            :key={column.name}
            class="lui-flow-column"
            style={"--x:#{column.x};--y:#{column.y};--w:#{column.w}"}
          >
            {column.name}
          </p>
          <.box
            :for={box <- @boxes}
            :key={box.id}
            id={@id}
            box={box}
            title={@title}
            node={@node}
            selectable={!!@on_select}
            joins={@joins}
          />
          <svg id={"#{@id}-draft"} class="lui-flow-lines" phx-update="ignore" aria-hidden="true">
            <path data-part="draft" />
          </svg>
          <Button.button
            :if={@cuts}
            size="icon-xs"
            variant="surface"
            type="button"
            class="lui-flow-cut"
            data-part="cut"
            tabindex="-1"
            aria-label={Shared.translate("Remove connection")}
            hidden
          >
            <Icon.icon name="x-mark" />
          </Button.button>
        </div>
      </div>
      <.tools reset={@on_reset && !@readonly && Enum.any?(@boxes, & &1.placed)} />
      <.spoken
        id={@id}
        lines={@lines}
        moves={!@readonly}
        cuts={@cuts}
      />
    </div>
    """
  end

  # The lines between the boxes, each with its label.
  defp edges(assigns) do
    ~H"""
    <svg class="lui-flow-lines" marker-end={"url(##{@id}-arrow)"} aria-hidden="true">
      <marker id={"#{@id}-arrow"} refX="6" refY="4" markerWidth="8" markerHeight="8" orient="auto">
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
        <path :if={line.cut} class="lui-flow-hit" d={line.path} />
        <text :if={line.label} x={line.x} y={line.y}>{line.label}</text>
      </g>
    </svg>
    """
  end

  # A box: the button that is as large as it, what the caller puts in it, and its two handles.
  defp box(assigns) do
    ~H"""
    <div
      id={"#{@id}-node-#{@box.id}"}
      class="lui-flow-node"
      data-node={@box.id}
      data-label={@box.label}
      data-output={@box.output}
      data-accepts={@box.accepts}
      data-placed={@box.placed}
      data-selected={@box.selected}
      data-muted={@box.muted}
      style={"--x:#{@box.x};--y:#{@box.y};--w:#{@box.w};--h:#{@box.h}"}
    >
      <button
        type="button"
        class="lui-flow-box"
        data-part="box"
        aria-label={@box.label}
        aria-pressed={@selectable && to_string(@box.selected)}
      />
      <div :if={@title != []} class="lui-flow-content lui-flow-title">
        {render_slot(@title, @box.node)}
      </div>
      <div class="lui-flow-content">
        {if @node == [], do: if(@title == [], do: @box.label), else: render_slot(@node, @box.node)}
      </div>
      <i :if={@joins && @box.accepts} class="lui-flow-in" data-part="input" />
      <button
        :if={@joins && @box.output}
        type="button"
        class="lui-flow-out"
        data-part="output"
        aria-label={Shared.translate("Connect %{from}", from: @box.label)}
      />
    </div>
    """
  end

  defp tools(assigns) do
    assigns =
      assign(assigns, :views, [
        {"zoom-out", "Zoom out", "minus"},
        {"zoom-in", "Zoom in", "plus"},
        {"fit", "Fit to view", "arrows-pointing-out"}
      ])

    ~H"""
    <div class="lui-flow-tools">
      <Button.button
        size="sm"
        variant="surface"
        type="button"
        data-part="reset"
        hidden={!@reset}
      >
        {Shared.translate("Reset layout")}
      </Button.button>
      <Button.button
        :for={{part, label, icon} <- @views}
        size="icon-sm"
        variant="surface"
        type="button"
        data-part={part}
        aria-label={Shared.translate(label)}
      >
        <Icon.icon name={icon} />
      </Button.button>
    </div>
    """
  end

  # The live region, which is also the note at the top, and what only a screen reader gets.
  defp spoken(assigns) do
    ~H"""
    <p
      id={"#{@id}-status"}
      class="lui-flow-status"
      data-part="status"
      role="status"
      phx-update="ignore"
      phx-no-format
    ></p>
    <p id={"#{@id}-keys"} hidden>
      {Shared.translate("Arrow keys pan, plus and minus zoom, zero fits everything.")}
      {if @moves, do: Shared.translate("On a box, arrow keys move it.")}
      {if @cuts, do: Shared.translate("On a connection, Delete removes it.")}
    </p>
    <ul :if={@lines != []} class="lui-sr-only" aria-label={Shared.translate("Connections")}>
      <li :for={line <- @lines} :key={line.key}>
        <button :if={line.cut} type="button" data-part="line" value={line.key}>{line.words}</button>
        {if !line.cut, do: line.words}
      </li>
    </ul>
    """
  end

  defp unless_readonly(event, readonly), do: if(!readonly, do: event)

  defp words(on_connect, readonly) do
    if on_connect && !readonly,
      do: Jason.encode!(Map.new(@words, fn {name, text} -> {name, Shared.translate(text)} end))
  end

  defp get(map, key), do: Map.get(map, key) || Map.get(map, to_string(key))

  defp boxes(nodes) do
    for node <- Enum.uniq_by(nodes, &to_string(get(&1, :id))) do
      {id, x, y} = {to_string(get(node, :id)), get(node, :x), get(node, :y)}
      placed = is_number(x) and is_number(y)
      label = to_string(get(node, :label) || id)
      width = size(get(node, :width), 200)

      %{
        id: id,
        node: node,
        label: label,
        output: (output = get(node, :output)) && to_string(output),
        accepts: accepts(List.wrap(get(node, :accepts))),
        x: if(placed, do: round(x)),
        y: if(placed, do: round(y)),
        w: width,
        h: size(get(node, :height), max(64, text_height(label, width))),
        placed: placed,
        muted: get(node, :muted) == true,
        column: (column = get(node, :column)) && to_string(column)
      }
    end
  end

  # Above the first box of all, or of its row. Most boxes of a column share an `x`; people may have
  # moved the others.
  defp column_names(boxes, direction) do
    top = boxes |> Enum.map(& &1.y) |> Enum.min(fn -> 0 end)

    for name <- names(boxes), column = Enum.filter(boxes, &(&1.column == name)) do
      x = column |> Enum.frequencies_by(& &1.x) |> Enum.max_by(&elem(&1, 1)) |> elem(0)
      down? = direction == "down"

      %{
        name: name,
        x: if(down?, do: column |> Enum.map(& &1.x) |> Enum.min(), else: x),
        y: if(down?, do: column |> Enum.map(& &1.y) |> Enum.min(), else: top) - @name_height,
        w: column |> Enum.map(& &1.w) |> Enum.max()
      }
    end
  end

  defp names(boxes), do: boxes |> Enum.map(& &1.column) |> Enum.uniq() |> Enum.reject(&is_nil/1)

  defp accepts([]), do: nil
  defp accepts(outputs), do: Enum.map_join(outputs, "\n", &to_string/1)

  defp size(value, _default) when is_number(value) and value > 0, do: round(value)
  defp size(_value, default), do: default

  # About what a label takes with the padding of a box: wide letters, 21px a line.
  defp text_height(label, width),
    do: 18 + 21 * ceil(String.length(label) * 8 / max(width - 30, 8))

  # One line for each pair of boxes that are there; the labels of a pair share it. In the order of
  # the edges, which is the order a screen reader hears.
  defp lines(edges, by_id) do
    pair = &{to_string(get(&1, :source)), to_string(get(&1, :target))}
    all = Enum.group_by(edges, pair)

    for edge <- Enum.uniq_by(edges, pair),
        {source, target} = pair.(edge),
        by_id[source] && by_id[target] do
      labels = for same <- all[{source, target}], label = get(same, :label), do: to_string(label)

      %{
        key: "#{source}\n#{target}",
        source: source,
        target: target,
        line: get(edge, :line) || "solid",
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
    {path, x, y} = FlowLayout.curve(from, to, String.length(line.label || ""), direction)
    words = Shared.translate("%{from} connects to %{to}", from: from.label, to: to.label)
    words = if line.label, do: "#{words}: #{line.label}", else: words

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
  # And the height of it all.
  defp view([], _start_at), do: {"--gx:0;--gy:0;--gw:1;--gh:1;--sx:0;--sy:0", 1}

  defp view(boxes, start_at) do
    {x, y} = corner(boxes)

    {start_x, start_y} =
      case Enum.filter(boxes, &(&1.id in start_at)) do
        [] -> corner([Enum.min_by(boxes, &{&1.x, &1.y})])
        first -> corner(first)
      end

    width = (boxes |> Enum.map(&(&1.x + &1.w)) |> Enum.max()) + @pad - x
    height = (boxes |> Enum.map(&(&1.y + &1.h)) |> Enum.max()) + @pad - y

    {"--gx:#{x};--gy:#{y};--gw:#{width};--gh:#{height};--sx:#{start_x};--sy:#{start_y}", height}
  end

  defp corner(boxes) do
    {(boxes |> Enum.map(& &1.x) |> Enum.min()) - @pad,
     (boxes |> Enum.map(& &1.y) |> Enum.min()) - @pad}
  end
end
