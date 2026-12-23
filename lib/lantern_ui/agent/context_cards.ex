defmodule LanternUI.Agent.ContextCards do
  @moduledoc """
  `context_cards/1` shows the passages an answer is based on, each with the file or page it
  comes from.
  """
  use Phoenix.Component

  import LanternUI.Components.Icon

  alias LanternUI.Agent.Parts
  alias LanternUI.Class

  @doc """
  Render one card for each passage. The first ones come in one after the other.

      <.context_cards label="All chunks" count={@total}>
        <:card
          :for={chunk <- @chunks}
          title={chunk.title}
          detail={"\#{chunk.size} characters"}
          source={chunk.file}
          badge="PDF"
          color="danger"
          navigate={"/files/\#{chunk.file_id}"}
        >
          {chunk.text}
        </:card>
      </.context_cards>

  With `navigate`, `patch` or `href` the source is a link. A `href` opens in a new tab.
  """
  attr(:label, :string, default: nil, doc: "Heading above the cards. `Context` without it.")

  attr(:count, :any,
    default: nil,
    doc: "How many passages were found, next to the heading. The cards can be fewer."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")

  slot :card, doc: "One passage. The block is its text." do
    attr(:title, :string, required: true, doc: "What the passage is about.")
    attr(:detail, :string, doc: "Its size, page or score, in grey at the end of the line.")
    attr(:source, :string, doc: "Name of the file or page it comes from.")
    attr(:badge, :string, doc: "Kind of source in three or four letters, such as `PDF`.")

    attr(:color, :string,
      values: ~w(neutral accent success warning danger),
      doc: "Color of the badge. It tells kinds apart and means nothing else."
    )

    attr(:navigate, :string, doc: "Go to the source in another LiveView.")
    attr(:patch, :string, doc: "Show the source in this LiveView.")
    attr(:href, :string, doc: "Address of the source.")
  end

  def context_cards(assigns) do
    ~H"""
    <div
      class={Class.merge(["lui-agent-context", @class])}
      role="group"
      aria-label={@label || "Context"}
      {@rest}
    >
      <p class="lui-agent-context-head">
        {@label || "Context"} <span :if={@count}>{@count}</span>
      </p>
      <ul role="list">
        <li
          :for={{card, i} <- Enum.with_index(@card)}
          class="lui-agent-card"
          style={"--i: #{min(i, 3)}"}
        >
          <p class="lui-agent-context-title">
            <span>{card.title}</span>
            <small :if={card[:detail]}>{card[:detail]}</small>
          </p>
          <div class="lui-agent-context-text">{render_slot(card)}</div>
          <.source :if={card[:source]} card={card} link={Parts.link_to(card)} />
        </li>
      </ul>
    </div>
    """
  end

  attr(:card, :map, required: true)
  attr(:link, :list, required: true)

  defp source(assigns) do
    ~H"""
    <.link :if={@link != []} class="lui-agent-context-source" {@link}>
      <.badge card={@card} /><span>{@card.source}</span><.icon name="arrow-up-right" />
    </.link>
    <span :if={@link == []} class="lui-agent-context-source"><.badge card={@card} /><span>{@card.source}</span></span>
    """
  end

  attr(:card, :map, required: true)

  defp badge(assigns) do
    ~H"""
    <b :if={@card[:badge]} data-color={@card[:color]} aria-hidden="true">{@card[:badge]}</b>
    """
  end
end
