defmodule LanternUI.Agent.RecommendationCard do
  @moduledoc """
  `recommendation_card/1` shows what the agent suggests and how sure it is. The person accepts it
  or picks an alternative.
  """
  use Phoenix.Component

  alias LanternUI.Agent.Parts
  alias LanternUI.Class
  alias LanternUI.Components.Button
  alias LanternUI.Shared
  alias Phoenix.LiveView.JS

  @doc """
  Put the best option first. Its block is the suggestion, and `title` is the short version for the
  list of alternatives.

      <.recommendation_card
        title="Want me to place this restock order?"
        selected={@option}
        accepted={@accepted}
        on_select="choose"
        on_accept="order"
      >
        <:option value="cone-king" title="Reorder from Cone King, 7 days" confidence={3}>
          Reorder waffle cones from <.entity_chip name="Cone King" />
        </:option>
        <:option value="restock" title="Restock everything" action="Restock" confidence={0}>
          Restock everything.
        </:option>
      </.recommendation_card>

  Both events get `%{"option" => value}`. Assign the value to `selected` when the person picks an
  alternative, and set `accepted` when the work is under way. The list of alternatives stays as
  the person left it.
  """
  attr(:id, :string, default: nil, doc: "Element id. One is generated without it.")
  attr(:title, :string, required: true, doc: "The question to the person.")

  attr(:selected, :string,
    default: nil,
    doc: "Value of the option on show. The first without it."
  )

  attr(:accepted, :boolean,
    default: false,
    doc: "The person said yes. The button says so and does nothing more."
  )

  attr(:on_select, :any, default: nil, doc: "Event or `JS` command for a picked alternative.")
  attr(:on_accept, :any, default: nil, doc: "Event or `JS` command for the accepted option.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")

  slot :option, required: true, doc: "One thing the agent could do. The block describes it." do
    attr(:value, :string, required: true, doc: "What your events get.")
    attr(:title, :string, required: true, doc: "One line for the list of alternatives.")

    attr(:confidence, :integer,
      values: [0, 1, 2, 3],
      doc: "How sure the agent is, in bars. 0 without it. With 3 the button is in color."
    )

    attr(:label, :string, doc: "The confidence in words. `High confidence` for 3, and so on.")
    attr(:action, :string, doc: "Text of the button. `Accept` without it.")
  end

  def recommendation_card(assigns) do
    shown =
      Enum.find(assigns.option, hd(assigns.option), &(&1.value == assigns.selected))

    assigns =
      assigns
      |> Shared.put_id(assigns.id, "recommendation")
      |> assign(shown: shown, others: List.delete(assigns.option, shown))

    ~H"""
    <div
      id={@id}
      class={Class.merge(["lui-agent-card lui-agent-recommendation", @class])}
      role="group"
      tabindex="-1"
      aria-labelledby={"#{@id}-title"}
      {@rest}
    >
      <p id={"#{@id}-title"} class="lui-agent-recommendation-title">{@title}</p>
      <%!-- All of them, so that the one that comes into view fades in. --%>
      <div :for={option <- @option} class="lui-agent-recommendation-text" hidden={option != @shown}>
        {render_slot(option)}
      </div>
      <Parts.reveal
        :if={@others != []}
        id={"#{@id}-others"}
        open={false}
        class="lui-agent-recommendation-others"
      >
        <p id={"#{@id}-others-title"}>{Shared.translate("Other options")}</p>
        <ul role="list" aria-labelledby={"#{@id}-others-title"}>
          <li :for={option <- @others}>
            <button type="button" phx-click={pick(@on_select)} phx-value-option={option.value}>
              <.confidence level={option[:confidence]} />
              <span>{option.title}</span> <small>{label(option)}</small>
            </button>
          </li>
        </ul>
      </Parts.reveal>
      <div class="lui-agent-recommendation-foot">
        <span class="lui-agent-recommendation-sure">
          <.confidence level={@shown[:confidence]} />{label(@shown)}
        </span>
        <Button.button
          :if={@others != []}
          type="button"
          size="sm"
          class="lui-agent-btn"
          aria-expanded="false"
          aria-controls={"#{@id}-others"}
          phx-click={Parts.toggle("#{@id}-others")}
        >
          {Shared.translate("Alternatives")}
        </Button.button>
        <span id={"#{@id}-accept"} phx-hook="LanternAgentWidth">
          <Button.button
            type="button"
            size="sm"
            variant="solid"
            color={color(@accepted, @shown[:confidence])}
            class="lui-agent-btn"
            aria-disabled={@accepted && "true"}
            phx-click={!@accepted && @on_accept}
            phx-value-option={@shown.value}
          >
            {if @accepted,
              do: Shared.translate("Accepted"),
              else: @shown[:action] || Shared.translate("Accept")}
          </Button.button>
        </span>
      </div>
      <span class="lui-sr-only" role="status">{if @accepted, do: Shared.translate("Accepted")}</span>
    </div>
    """
  end

  # The rows change places, and a second Enter must not pick the one that came under the focus.
  defp pick(nil), do: nil
  defp pick(event) when is_binary(event), do: pick(JS.push(event))
  defp pick(js), do: JS.focus(js, to: {:closest, ".lui-agent-recommendation"})

  defp color(true, _), do: "success"
  defp color(_, 3), do: "info"
  defp color(_, _), do: "primary"

  defp label(%{label: label}) when is_binary(label), do: label
  defp label(%{confidence: 3}), do: Shared.translate("High confidence")
  defp label(%{confidence: 2}), do: Shared.translate("Needs review")
  defp label(%{confidence: 1}), do: Shared.translate("Low confidence")
  defp label(_), do: Shared.translate("No signal")

  attr(:level, :integer, default: 0)

  defp confidence(assigns) do
    ~H"""
    <span class="lui-agent-confidence" data-level={@level || 0} aria-hidden="true"><i></i><i></i><i></i></span>
    """
  end
end
