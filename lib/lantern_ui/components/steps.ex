defmodule LanternUI.Components.Steps do
  @moduledoc """
  `steps/1` is a line of named steps that says how far something is.

  For steps with times or details use `timeline/1`, and for an amount `progress/1`.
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
  """
  attr(:label, :string, required: true, doc: "What moves on, for screen readers.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")

  slot :step, required: true, doc: "The name of a step." do
    attr(:state, :string,
      values: ~w(todo done current waiting failed stopped),
      doc: "`todo` without it."
    )

    attr(:pulse, :boolean, doc: "Work goes on right now.")
  end

  def steps(assigns) do
    assigns = assign(assigns, :here, @here)

    ~H"""
    <ol class={Class.merge(["lui-steps", @class])} aria-label={@label} {@rest}>
      <li
        :for={step <- @step}
        data-state={step[:state] || "todo"}
        aria-current={step[:state] in @here && "step"}
      >
        <span class="lui-steps-mark" data-pulse={step[:pulse]} aria-hidden="true">
          <.icon :if={step[:state] == "done"} name="check" />{if step[:state] == "failed", do: "!"}
        </span>
        {render_slot(step)}
        <span :if={word(step[:state])} class="lui-sr-only">({word(step[:state])})</span>
      </li>
    </ol>
    """
  end

  defp word("done"), do: Shared.translate("done")
  defp word("waiting"), do: Shared.translate("waiting")
  defp word("failed"), do: Shared.translate("failed")
  defp word("stopped"), do: Shared.translate("stopped")
  defp word(_), do: nil
end
