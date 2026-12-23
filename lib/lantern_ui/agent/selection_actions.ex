defmodule LanternUI.Agent.SelectionActions do
  @moduledoc """
  `selection_actions/1` lets people select a passage and hand it to the agent.
  `selected_text/1` marks the passage while the agent works on it.
  """
  use Phoenix.Component

  import LanternUI.Agent.Text, only: [shimmer: 1]
  import LanternUI.Components.Icon

  alias LanternUI.Agent.Parts
  alias LanternUI.Class
  alias LanternUI.Components.Button
  alias LanternUI.Shared
  alias Phoenix.LiveView.JS

  @doc """
  Put it around the text. When a person selects something in there, by mouse, touch or keyboard,
  a bar with your actions appears below.

      <.selection_actions id="editor" on_action="edit" state={@state} label={@label}>
        <p :for={p <- @paragraphs} id={p.id} phx-no-format>{p.text}</p>
        <:action name="explain"><.icon name="question-mark-circle" /> Explain</:action>
        <:action name="improve"><.icon name="sparkles" /> Improve</:action>
        <:action name="shorten" more><.icon name="scissors" /> Shorten</:action>
      </.selection_actions>

  Your event gets a map with

    * `"action"`: the `name` of the action, or `"prompt"` when the person typed what to do
    * `"text"`: the selected text
    * `"in"`: the `id` of the closest element around it, so give your paragraphs one
    * `"before"`: the text in there before the selection. It tells two equal passages apart.
    * `"prompt"`: what the person typed, only for `"prompt"`

  An action that does not change the text, such as an explanation, needs nothing more: the bar
  closes when your event is handled.

  For a change, set `state` to `working`, and the bar says so. Put `selected_text/1` in place of
  the passage and stream the new text into it. Then set `state` to `review`: the person keeps it,
  discards it or asks again, which are the actions `"keep"`, `"discard"` and `"retry"`. Set the
  state back to `idle` after the first two.

  It has a form, so do not put it inside another one.
  """
  attr(:id, :string, default: nil, doc: "Element id. One is generated without it.")
  attr(:on_action, :string, required: true, doc: "Event for every action.")
  attr(:target, :any, default: nil, doc: "`@myself` when a LiveComponent handles the event.")

  attr(:state, :string,
    default: "idle",
    values: ~w(idle working review),
    doc: "`working` shows the label. `review` asks to keep or discard the change."
  )

  attr(:label, :string, default: nil, doc: "What the agent is doing. `Editing…` without it.")

  attr(:prompt, :boolean, default: true, doc: "Show a field for a request in words.")

  attr(:placeholder, :string,
    default: nil,
    doc: "Hint in that field. `Describe edits` without it."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")
  slot(:inner_block, required: true, doc: "The text people can select in.")

  slot :action, doc: "Something the agent can do with a passage: an icon and a word." do
    attr(:name, :string, required: true, doc: "What your event gets.")
    attr(:more, :boolean, doc: "Show it only after a click on the arrow.")
  end

  def selection_actions(assigns) do
    assigns =
      assigns
      |> Shared.put_id(assigns.id, "selection")
      |> assign(
        state: assigns.state || "idle",
        label: assigns.label || Shared.translate("Editing…")
      )
      |> assign(placeholder: assigns.placeholder || Shared.translate("Describe edits"))
      |> assign(first: Enum.reject(assigns.action, & &1[:more]))
      |> assign(more: Enum.filter(assigns.action, & &1[:more]))

    ~H"""
    <div
      id={@id}
      class={Class.merge(["lui-agent-selection", @class])}
      phx-hook="LanternAgentSelection"
      data-event={@on_action}
      data-target={@target}
      data-state={@state}
      {@rest}
    >
      <div
        class="lui-agent-selection-text"
        tabindex="0"
        role="group"
        aria-label={Shared.translate("Text with actions")}
        aria-describedby={"#{@id}-hint"}
      >
        {render_slot(@inner_block)}
      </div>
      <p id={"#{@id}-hint"} hidden>
        {Shared.translate(
          "Left and right arrow select a word. With Shift they select more. Tab goes to the actions."
        )}
      </p>
      <div
        class="lui-agent-selection-bar"
        role="group"
        aria-label={Shared.translate("Actions for the selected text")}
        tabindex="-1"
        phx-mounted={JS.ignore_attributes(~w(data-open data-more data-typing style))}
      >
        <form
          :if={@state == "idle" && @prompt}
          id={"#{@id}-prompt"}
          phx-update="ignore"
        >
          <input
            name="prompt"
            placeholder={@placeholder}
            aria-label={@placeholder}
            autocomplete="off"
          />
          <button type="submit" aria-label={Shared.translate("Send")}><.icon name="arrow-up" /></button>
        </form>
        <div :if={@state == "idle" && @action != []} class="lui-agent-selection-actions">
          <.act :for={action <- @first} name={action.name}>{render_slot(action)}</.act>
          <div :if={@more != []} id={"#{@id}-more"} class="lui-agent-selection-more">
            <.act :for={action <- @more} name={action.name}>{render_slot(action)}</.act>
          </div>
          <button
            :if={@more != []}
            type="button"
            class="lui-agent-selection-arrow"
            aria-label={Shared.translate("More actions")}
            aria-expanded="false"
            aria-controls={"#{@id}-more"}
            phx-mounted={JS.ignore_attributes("aria-expanded")}
          >
            <.icon name="chevron-right" />
          </button>
        </div>
        <span :if={@state == "working"} class="lui-agent-selection-busy">
          <.shimmer>{@label}</.shimmer>
        </span>
        <div :if={@state == "review"} class="lui-agent-selection-review">
          <.act name="keep" variant="solid"><.icon name="check" /> {Shared.translate("Keep")}</.act>
          <.act name="discard"><.icon name="x-mark" /> {Shared.translate("Discard")}</.act>
          <.act name="retry" label={Shared.translate("Try again")}><.icon name="arrow-path" /></.act>
        </div>
      </div>
      <span class="lui-sr-only" role="status">{status(@state, @label)}</span>
    </div>
    """
  end

  defp status("working", label), do: label
  defp status("review", _), do: Shared.translate("The new text is ready. Keep it or discard it.")
  defp status(_, _), do: nil

  attr(:name, :string, required: true)
  attr(:variant, :string, default: "ghost")
  attr(:label, :string, default: nil)
  slot(:inner_block, required: true)

  defp act(assigns) do
    ~H"""
    <Button.button
      type="button"
      size={if @label, do: "icon-xs", else: "xs"}
      variant={@variant}
      label={@label}
      data-action={@name}
    >
      {render_slot(@inner_block)}
    </Button.button>
    """
  end

  @doc """
  The passage the agent works on, marked in the text. The bar of the `selection_actions/1` around
  it sits below. With `streaming` a new text types itself out.

      <p id="p1" phx-no-format>{@before}<.selected_text id="edit" text={@new} streaming />{@rest}</p>

  You can also render it before anybody has selected something, to suggest a passage.
  """
  attr(:id, :string, required: true, doc: "Element id. Keep it when the text changes.")
  attr(:text, :string, required: true, doc: "The passage, or as much of the new one as there is.")
  attr(:streaming, :boolean, default: false, doc: "More of the new text may come.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")

  def selected_text(assigns) do
    ~H"""
    <Parts.stream_text
      id={@id}
      class={["lui-agent-selected", @class]}
      text={@text}
      streaming={@streaming}
      {@rest}
    />
    """
  end
end
