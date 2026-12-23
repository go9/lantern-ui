defmodule LanternUI.Agent.Text do
  @moduledoc """
  Small pieces for running text: a label that shimmers while work goes on, the name of a
  person or record, and a value that stands out.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Components.Badge

  @colors ~w(neutral accent success warning danger)

  @doc """
  Text that shimmers while work goes on.

      <.shimmer>Checking the address…</.shimmer>
  """
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")
  slot(:inner_block, required: true, doc: "The text, without other elements.")

  def shimmer(assigns) do
    ~H"""
    <span class={Class.merge(["lui-agent-shimmer", @class])} {@rest}>{render_slot(@inner_block)}</span>
    """
  end

  @doc """
  Names a person, company or record in a sentence.

      <p>Order from <.entity_chip name="Ada Lovelace" color="success" /> today.</p>
  """
  attr(:name, :string, required: true, doc: "The name. Its first letter is the mark.")

  attr(:color, :string,
    default: "neutral",
    values: @colors,
    doc: "Color of the mark. It tells names apart and means nothing else."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")

  def entity_chip(assigns) do
    ~H"""
    <span class={Class.merge(["lui-agent-entity", @class])} data-color={@color} {@rest}><span
      class="lui-agent-entity-mark"
      aria-hidden="true"
    >{String.first(@name)}</span>{@name}</span>
    """
  end

  @doc """
  Sets off a value in a sentence. With a `dot` it is a status that stands on its own.

      <p>Lead time is <.pill color="success">7 days</.pill>.</p>
      <.pill color="warning" dot>Needs review</.pill>
  """
  attr(:color, :string,
    default: "neutral",
    values: @colors,
    doc: "How good or bad it is. The text has to say it too."
  )

  attr(:dot, :boolean, default: false, doc: "Show it as a status: larger, with a dot.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")
  slot(:inner_block, required: true, doc: "The value.")

  def pill(assigns) do
    ~H"""
    <Badge.badge
      color={@color || "neutral"}
      class={["lui-agent-pill", @dot && "lui-agent-pill-dot", @class]}
      {@rest}
    >
      {render_slot(@inner_block)}
    </Badge.badge>
    """
  end
end
