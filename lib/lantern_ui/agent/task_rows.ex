defmodule LanternUI.Agent.TaskRows do
  @moduledoc """
  `task_rows/1` lists what agents are doing. `task_row/1` is one of its rows, and also works
  alone, in a list or a card of your own.
  """
  use Phoenix.Component

  import LanternUI.Components.Icon
  import LanternUI.Components.RelativeTime

  alias LanternUI.Agent.Parts
  alias LanternUI.Class
  alias LanternUI.Components.Badge
  alias LanternUI.Shared

  # What screen readers hear.
  @words %{
    "running" => "Running",
    "retrying" => "Failed, trying again",
    "failed" => "Failed",
    "done" => "Completed"
  }

  @doc ~S"""
  Give it a `task_row/1` for each task.

      <.task_rows>
        <.task_row :for={task <- @tasks} id={"task-#{task.id}"} state={task.state}>
          {task.title}
          <:end>{task.count} files</:end>
        </.task_row>
      </.task_rows>
  """
  attr(:variant, :string,
    default: "capsules",
    values: ~w(capsules list),
    doc: "`capsules` stand apart, `list` puts the rows in one card."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")
  slot(:inner_block, required: true, doc: "The rows.")

  def task_rows(assigns) do
    ~H"""
    <div
      class={Class.merge(["lui-agent-task-rows", @variant == "list" && "lui-agent-card", @class])}
      data-variant={@variant || "capsules"}
      {@rest}
    >
      {render_slot(@inner_block)}
    </div>
    """
  end

  @doc ~S"""
  One task. Its name goes in the block.

  With steps the row is a button that opens them. When the person opens or closes it, it stays
  that way, whatever the server sends. The time counts in the browser from `started_at` and
  stops at `finished_at`:

      <.task_row
        id="draft"
        state={@task.state}
        rank={3}
        started_at={@task.started_at}
        finished_at={@task.finished_at}
      >
        Draft supplier emails
        <:step :for={mail <- @task.mails} detail="draft">{mail.subject}</:step>
      </.task_row>

  Without steps the name may hold a link, and `end` whatever the person can do about it:

      <.task_row id="key" rank={1}>
        <.link navigate={~p"/tickets/1"}>Set the API key</.link>
        <:meta>Waits for the preview</:meta>
        <:end><.button size="sm">Set value</.button></:end>
      </.task_row>
  """
  attr(:id, :string, default: nil, doc: "Element id. One is generated without it.")

  attr(:state, :string,
    default: "todo",
    values: ~w(todo running retrying failed done),
    doc: "`running` turns the ring, the last three have a badge and a pill."
  )

  attr(:rank, :integer, default: nil, doc: "The number in the ring.")

  attr(:started_at, DateTime,
    default: nil,
    doc: "Shows how long it takes since then, such as `1m 5s`. In UTC."
  )

  attr(:finished_at, DateTime, default: nil, doc: "Stops the time.")

  attr(:open, :boolean,
    default: false,
    doc: "Show the steps, until the person opens or closes them."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")
  slot(:inner_block, required: true, doc: "The name of the task.")
  slot(:lead, doc: "An icon or an avatar in place of the ring.")
  slot(:meta, doc: "A second line under the name.")
  slot(:end, doc: "At the right: an amount, a link, a button.")

  slot :step, doc: "One line of what was done, shown when the row is open." do
    attr(:detail, :string, doc: "A count or a result, at the right.")
  end

  def task_row(assigns) do
    # `end` is a word of Elixir, so `@end` does not compile.
    assigns = assigns |> Shared.put_id(assigns.id, "task") |> assign(:right, assigns.end)

    ~H"""
    <div id={@id} class={Class.merge(["lui-agent-task", @class])} {@rest}>
      <div class="lui-agent-task-head">
        <%!-- Always there: what follows a new mark in the same parent is made anew by a patch. --%>
        <span class="lui-agent-task-lead">
          <.mark :if={@lead == []} id={@id} state={@state || "todo"} rank={@rank} />
          {render_slot(@lead)}
        </span>
        <div class="lui-agent-task-text">
          <%!-- Read as a whole when the state changes. --%>
          <div class="lui-agent-task-name" aria-live="polite" aria-atomic="true">
            <button
              :if={@step != []}
              type="button"
              aria-expanded={to_string(@open == true)}
              aria-controls={"#{@id}-steps"}
              phx-click={Parts.toggle("#{@id}-steps")}
            >{render_slot(@inner_block)}</button>
            {if @step == [], do: render_slot(@inner_block)}
            <span :if={word(@state)} class="lui-sr-only">{word(@state)}</span>
          </div>
          <div :if={@meta != []} class="lui-agent-task-meta">{render_slot(@meta)}</div>
        </div>
        <div :if={@right != []} class="lui-agent-task-end">{render_slot(@right)}</div>
        <.relative_time
          :if={@started_at}
          id={"#{@id}-timer"}
          class="lui-agent-timer"
          datetime={@started_at}
          until={@finished_at}
          format="elapsed"
          aria-hidden={!@finished_at && "true"}
        />
        <Badge.badge
          :if={@state in ~w(retrying failed done)}
          color={if @state == "done", do: "success", else: "danger"}
          class="lui-agent-tag"
          aria-hidden="true"
        >
          {Shared.translate(if(@state == "done", do: "Completed", else: "Failed"))}<.icon
            :if={@state == "retrying"}
            name="arrow-path"
          />
        </Badge.badge>
        <.icon :if={@step != []} name="chevron-down" class="lui-agent-task-chevron" />
      </div>
      <Parts.reveal :if={@step != []} id={"#{@id}-steps"} open={@open == true}>
        <ul class="lui-agent-task-steps" role="list">
          <li :for={{step, i} <- Enum.with_index(@step)} style={"--i: #{min(i, 3)}"}>
            <span>{render_slot(step)}</span><span :if={step[:detail]}>{step[:detail]}</span>
          </li>
        </ul>
      </Parts.reveal>
    </div>
    """
  end

  defp word(state), do: @words[state] && Shared.translate(@words[state])

  attr(:id, :string, required: true)
  attr(:state, :string, required: true)
  attr(:rank, :integer, required: true)

  # Another id makes another element, so that the badge pops in.
  defp mark(assigns) do
    ~H"""
    <span
      :if={@state not in ~w(retrying failed done)}
      id={"#{@id}-ring"}
      class="lui-agent-task-ring"
      data-state={@state}
      aria-hidden="true"
    >{@rank}</span>
    <span
      :if={@state in ~w(retrying failed)}
      id={"#{@id}-failed"}
      class="lui-agent-task-mark"
      data-state="failed"
    ><.icon name="x-mark" /></span>
    <span :if={@state == "done"} id={"#{@id}-done"} class="lui-agent-task-mark"><.icon name="check" /></span>
    """
  end
end
