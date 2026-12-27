defmodule LanternUI.Components.Steps do
  @moduledoc """
  `steps/1` is a line of named steps that says how far something is, or a numbered list of what
  to do, with content under each title. It also has a small size for a table and a large one for
  the page about one thing.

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

  In a cell of a table, `size="sm"` is one bar for each step, with the name of the step where it
  stands. The same steps with `size="lg"` go on the page of that one thing, beside each other: the
  title, one line, and in the slot a button if there is something to do:

      <.steps size="sm" label="Domain">
        <:step state="done">Yours</:step>
        <:step state="waiting">Mail</:step>
      </.steps>

      <.steps size="lg" label="How the domain is used">
        <:step title="Yours" description="Since October" state="done" />
        <:step title="Mail" description="2 records are missing" state="waiting">
          <.button size="sm" phx-click="check">Check now</.button>
        </:step>
      </.steps>
  """
  attr(:label, :string, required: true, doc: "What moves on, for screen readers.")

  attr(:size, :string,
    default: "md",
    values: ~w(sm md lg),
    doc: "`sm` is bars and one word, `lg` puts steps with a `title` beside each other."
  )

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
    size = assigns.size || "md"

    assigns =
      assign(assigns,
        size: size,
        at: at(assigns.step),
        list?: size != "sm" and Enum.any?(assigns.step, & &1[:title])
      )

    if size == "sm", do: bars(assigns), else: line(assigns)
  end

  defp line(assigns) do
    ~H"""
    <ol
      class={Class.merge(["lui-steps", @class])}
      data-list={@list?}
      data-size={@size == "lg" && @size}
      aria-label={@label}
      {@rest}
    >
      <li
        :for={{step, i} <- Enum.with_index(@step, 1)}
        data-state={step[:state] || "todo"}
        aria-current={i == @at && "step"}
      >
        <span class="lui-steps-mark" data-pulse={step[:pulse]} aria-hidden="true">
          <.icon :if={step[:state] == "done"} name="check" />{mark(
            step[:state],
            @list? && @size != "lg" && i
          )}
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

  # The words are in the list for screen readers. The one that shows is a copy.
  defp bars(assigns) do
    assigns = assign(assigns, :now, now(assigns))

    ~H"""
    <div class={Class.merge(["lui-steps-bars", @class])} {@rest}>
      <ol aria-label={@label}>
        <li
          :for={{step, i} <- Enum.with_index(@step, 1)}
          data-state={step[:state] || "todo"}
          data-pulse={step[:pulse]}
          aria-current={i == @at && "step"}
        >
          <span class="lui-sr-only"><.name step={step} /> {word(step[:state]) &&
            "(#{word(step[:state])})"}</span>
        </li>
      </ol>
      <span :if={@now} aria-hidden="true"><.name step={@now} /></span>
    </div>
    """
  end

  defp name(assigns) do
    ~H"{@step[:title] || render_slot(@step)}"
  end

  # The number of the step where it stands. That is one step, also when others wait or failed.
  defp at(steps) do
    at =
      Enum.find_index(steps, &(&1[:state] == "current")) ||
        Enum.find_index(steps, &(&1[:state] in @here))

    at && at + 1
  end

  # Without one: the last step that is done, or the first.
  defp now(%{at: at, step: steps}) do
    (at && Enum.at(steps, at - 1)) ||
      steps |> Enum.filter(&(&1[:state] == "done")) |> List.last() || List.first(steps)
  end

  defp mark("failed", _), do: "!"
  defp mark("done", _), do: nil
  defp mark(_, number), do: number || nil

  defp word("done"), do: Shared.translate("done")
  defp word("waiting"), do: Shared.translate("waiting")
  defp word("failed"), do: Shared.translate("failed")
  defp word("stopped"), do: Shared.translate("stopped")
  defp word(_), do: nil
end
