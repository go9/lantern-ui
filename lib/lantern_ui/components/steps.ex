defmodule LanternUI.Components.Steps do
  @moduledoc """
  `steps/1` is a line of named steps that says how far something is, or a numbered list of what
  to do, with content under each title.

  For events with times use `timeline/1`, and for an amount `progress/1`.
  """
  use Phoenix.Component

  import LanternUI.Components.Icon

  alias LanternUI.Class
  alias LanternUI.Shared

  @here ~w(current waiting failed stopped)

  @doc """
  The steps in their order, each with its state.

      <.steps label="Progress of the order">
        <:step state="done">Paid</:step>
        <:step state="current" pulse={@packing?}>Packed</:step>
        <:step>Sent</:step>
      </.steps>

  The step where it stands is `current`, `waiting` for a person, `failed` or `stopped`. Screen
  readers hear which one that is, and its state. The line wraps when there is no room.

  Steps with a `title` stand below each other with their numbers. What is in the slot goes under
  the title, such as a field or a button. A check mark takes the place of the number when it is
  `done`:

      <.steps label="Connect the repository">
        <:step title="Create a token" description="It only has to read." state="done">
          <.button size="sm" href={@token_url}>Open the settings</.button>
        </:step>
        <:step title="Paste it here" state="current">
          <.input name="token" value="" aria-label="Token" />
        </:step>
      </.steps>
  """
  attr(:label, :string, required: true, doc: "What moves on, for screen readers.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")

  slot :step, required: true, doc: "The name of a step. With a `title`, its content." do
    attr(:title, :string, doc: "Name of the step. Numbers the steps, below each other.")
    attr(:description, :string, doc: "One line under the `title`.")

    attr(:state, :string,
      values: ~w(todo done current waiting failed stopped),
      doc: "`todo` without it."
    )

    attr(:pulse, :boolean, doc: "Work goes on right now.")
  end

  def steps(assigns) do
    assigns = assign(assigns, here: @here, list?: Enum.any?(assigns.step, & &1[:title]))

    ~H"""
    <ol class={Class.merge(["lui-steps", @class])} data-list={@list?} aria-label={@label} {@rest}>
      <li
        :for={{step, i} <- Enum.with_index(@step, 1)}
        data-state={step[:state] || "todo"}
        aria-current={step[:state] in @here && "step"}
      >
        <span class="lui-steps-mark" data-pulse={step[:pulse]} aria-hidden="true">
          <.icon :if={step[:state] == "done"} name="check" />{mark(step[:state], @list? && i)}
        </span>
        <%= if !@list? do %>
          {render_slot(step)}
          <span :if={word(step[:state])} class="lui-sr-only">({word(step[:state])})</span>
        <% end %>
        <div :if={@list?} class="lui-steps-body">
          <div class="lui-steps-title">
            {step[:title]}
            <span :if={word(step[:state])} class="lui-sr-only">({word(step[:state])})</span>
          </div>
          <p :if={step[:description]} class="lui-steps-desc">{step[:description]}</p>
          {step.inner_block && render_slot(step)}
        </div>
      </li>
    </ol>
    """
  end

  defp mark("failed", _), do: "!"
  defp mark(state, number) when state in [nil, "todo", "current"], do: number || nil
  defp mark(_, _), do: nil

  defp word("done"), do: Shared.translate("done")
  defp word("waiting"), do: Shared.translate("waiting")
  defp word("failed"), do: Shared.translate("failed")
  defp word("stopped"), do: Shared.translate("stopped")
  defp word(_), do: nil
end
