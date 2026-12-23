defmodule LanternUI.Agent.Flowchart do
  @moduledoc """
  `flowchart/1` draws a workflow from top to bottom. `flowchart_rule/1` is one line of a
  condition in it.

  It is a `flow_canvas/1` with cards: they can be moved, and the lines follow.
  """
  use Phoenix.Component

  import LanternUI.Components.FlowCanvas
  import LanternUI.Components.Icon

  alias LanternUI.Class

  @doc """
  Every step comes after the one before it. `from` names other steps, and a block takes the place
  of the icon and the texts:

      <.flowchart id="orders" label="New orders">
        <:step id="order" kind="Trigger" title="New order" caption="From any channel" icon="inbox" />
        <:step id="size" kind="If / Else" title="Size of the order" color="#f09a2f" height={56}>
          <.flowchart_rule id="total" word="If" subject="total" on_change="rule">
            is over
            <.select id="total-value" name="total" label="Total" value="100" options={["100", "500"]} />
          </.flowchart_rule>
        </:step>
        <:step id="review" title="Ask for a review" from="size" from_label="Yes" />
        <:step id="ship" title="Ship it" from="size" from_label="No" />
      </.flowchart>

  The server owns the steps and the selection. With `on_select`, a press on a card sends its `id`,
  and `nil` when the selection is gone. A moved card stays where it is until the page is left.
  To keep the place, save what `on_move` sends and give it back as `x` and `y`.

  The canvas is as high as its steps. A phone shows all of them, smaller when they do not fit, and
  people zoom in with two fingers. The Tab key goes through them in the order you give.
  """
  attr(:id, :string, required: true, doc: "Element id.")
  attr(:label, :string, required: true, doc: "What the workflow does, for screen readers.")
  attr(:selected, :string, default: nil, doc: "Id of the selected step. Its lines light up.")

  attr(:on_select, :string,
    default: nil,
    doc: "Event with the `id` of the pressed step, or `nil`."
  )

  attr(:on_move, :string, default: nil, doc: "Event with `id`, `x` and `y` after a card moved.")

  attr(:on_reset, :string,
    default: nil,
    doc: "Event for Reset layout. With `on_move`, clear the places you kept."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes. Events go to `phx-target`.")

  slot :step, required: true, doc: "A card. A block replaces the icon and the texts." do
    attr(:id, :string, required: true, doc: "Its id in the events.")
    attr(:title, :string, required: true, doc: "What it does. Screen readers hear it.")
    attr(:kind, :string, doc: "What kind of step it is, in a label above the card.")
    attr(:caption, :string, doc: "Text under the title.")
    attr(:icon, :string, doc: "Name of an icon.")
    attr(:color, :string, doc: "CSS color of the kind and the icon. The accent without it.")

    attr(:from, :any,
      doc: "Id or ids of the steps before it, `[]` for none. Without it, the last."
    )

    attr(:from_label, :string,
      doc: "Words on the line to it, such as `Yes`. Cut after 27 letters."
    )

    attr(:x, :any, doc: "Its place, from `on_move`. Goes with `y`.")
    attr(:y, :any, doc: "Its place, from `on_move`. Goes with `x`.")
    attr(:width, :integer, doc: "Width in pixels, 300 without it.")
    attr(:height, :integer, doc: "Height of a card with a block. The next step comes after it.")
  end

  def flowchart(assigns) do
    steps = for step <- assigns.step, do: Map.reject(step, fn {_, value} -> is_nil(value) end)

    assigns =
      assigns
      |> assign(:nodes, Enum.map(steps, &box/1))
      |> assign(:edges, edges(steps))

    ~H"""
    <%!-- The canvas would send every card again for each change with all of `rest` on it. --%>
    <div class={Class.merge(["lui-agent-flow", @class])} {@rest}>
      <.flow_canvas
        id={@id}
        label={@label}
        direction="down"
        nodes={@nodes}
        edges={@edges}
        start_at={@nodes |> Enum.take(1) |> Enum.map(& &1.id)}
        selected={@selected}
        on_select={@on_select}
        on_move={@on_move}
        on_reset={@on_reset}
        phx-target={@rest[:"phx-target"]}
        data-follow
      >
        <:node :let={%{step: step}}>
          <div class="lui-agent-flow-card" style={step[:color] && "--lui-agent-hue: #{step.color}"}>
            <span :if={step[:kind]} class="lui-agent-flow-kind">{step.kind}</span>
            {if step[:inner_block], do: render_slot(step)}
            <div :if={!step[:inner_block]} class="lui-agent-flow-step">
              <span :if={step[:icon]} class="lui-agent-flow-icon"><.icon name={step.icon} /></span>
              <div>
                <p>{step[:title]}</p>
                <p :if={step[:caption]}>{step.caption}</p>
              </div>
            </div>
          </div>
        </:node>
      </.flow_canvas>
    </div>
    """
  end

  @doc """
  One line of a condition: a word, what it is about, and the lists to choose from. Put texts
  between the lists. The last list holds the value and has a dot in the color of the step.

      <.flowchart_rule id="flavor" word="If" subject="order" icon="inbox" on_change="rule">
        <.select id="property" name="property" label="Property" value={@property} options={["flavor", "size"]} />
        is
        <.select id="value" name="value" label="Value" value={@value} options={["Mint", "Pistachio"]} />
      </.flowchart_rule>

  It is a form of its own, so the flowchart cannot be inside another form. `on_change` gets the
  values by name. The `label` of a list is only heard here.
  """
  attr(:id, :string, required: true, doc: "Element id.")
  attr(:word, :string, required: true, doc: "How the line starts, such as `If` or `and`.")
  attr(:subject, :string, default: nil, doc: "What the condition looks at.")
  attr(:icon, :string, default: nil, doc: "Name of an icon before the subject.")
  attr(:on_change, :string, required: true, doc: "Event with the values of the line.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes, `phx-target` for instance.")
  slot(:inner_block, required: true, doc: "`select/1` components and texts.")

  def flowchart_rule(assigns) do
    ~H"""
    <form
      id={@id}
      class={Class.merge(["lui-agent-flow-rule lui-agent-menu", @class])}
      phx-change={@on_change}
      phx-submit={@on_change}
      aria-label={if @subject, do: "#{@word} #{@subject}", else: @word}
      {@rest}
    >
      <span>{@word}</span>
      <div>
        <span :if={@subject} class="lui-agent-flow-subject">
          <.icon :if={@icon} name={@icon} />{@subject}
        </span>
        {render_slot(@inner_block)}
      </div>
    </form>
    """
  end

  defp box(step) do
    %{
      id: step.id,
      label:
        if(step[:title],
          do: Enum.join(List.wrap(step[:kind]) ++ [step.title], ": "),
          else: step[:kind] || step.id
        ),
      step: step,
      x: step[:x],
      y: step[:y],
      width: step[:width] || 300,
      height: step[:height] || 56
    }
  end

  defp edges(steps) do
    for {step, last} <- Enum.zip(steps, [nil | steps]),
        source <- List.wrap(step[:from] || last[:id]) do
      %{source: source, target: step.id, label: short(step[:from_label])}
    end
  end

  # A line has no room for more, and a text on it does not wrap.
  defp short(label),
    do: if(String.length(label || "") > 27, do: String.slice(label, 0, 27) <> "…", else: label)
end
