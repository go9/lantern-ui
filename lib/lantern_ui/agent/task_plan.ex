defmodule LanternUI.Agent.TaskPlan do
  @moduledoc """
  `task_plan/1` shows what an agent wants to do. The person can change it and starts it, and
  the same card shows how it goes.
  """
  use Phoenix.Component

  import LanternUI.Agent.Text, only: [shimmer: 1]
  import LanternUI.Components.Icon

  alias LanternUI.Agent.Parts
  alias LanternUI.Class
  alias LanternUI.Components.Badge
  alias LanternUI.Components.Button
  alias LanternUI.Shared
  alias Phoenix.LiveView.JS

  @words %{
    "todo" => "To do",
    "running" => "Working",
    "waiting" => "Waiting for you",
    "done" => "Done",
    "skipped" => "Skipped",
    "stopped" => "Stopped",
    "failed" => "Failed"
  }

  @doc ~S"""
  Your LiveView moves the steps on. Each event has its button, and without the event there is
  no button.

      <.task_plan
        id="restock"
        title="Restock for the weekend"
        state={@plan.state}
        started_at={@plan.started_at}
        finished_at={@plan.finished_at}
        on_edit="edit"
        on_run="run"
        on_stop="stop"
        on_restart="restart"
        on_approve="approve"
        on_skip="skip"
      >
        <:step
          :for={step <- @plan.steps}
          id={step.id}
          state={step.state}
          doing={step.doing}
          result={step.result}
          ask={step.ask}
        >
          {step.title}
        </:step>
      </.task_plan>

  A step with the state `waiting` shows its `ask` and the buttons to approve or skip it. The
  events get its id as `%{"id" => id}`.

  With `on_edit` the person can rename, add, remove and move the steps. All of that stays in
  the browser, and no patch disturbs it, until they finish or run the plan. Then your LiveView
  gets the whole list, and a new step has no id:

      def handle_event("edit", %{"steps" => steps}, socket) do
        # [%{"id" => "sales", "title" => "Pull the sales"}, %{"id" => nil, "title" => "Call them"}]
      end

  When it is done the card folds to one line that opens to show the steps.
  """
  attr(:id, :string, default: nil, doc: "Element id. One is generated without it.")
  attr(:title, :string, required: true, doc: "What the plan is for.")

  attr(:state, :string,
    default: "proposed",
    values: ~w(proposed running waiting done stopped failed),
    doc: "`waiting` means for the person."
  )

  attr(:started_at, DateTime, default: nil, doc: "Shows a clock that runs from here, in UTC.")
  attr(:finished_at, DateTime, default: nil, doc: "When it was done, stopped or failed.")
  attr(:on_edit, :string, default: nil, doc: "Event that gets the steps after they were edited.")
  attr(:on_run, :any, default: nil, doc: "Event or `JS` command of `Run plan`.")
  attr(:on_stop, :any, default: nil, doc: "Event or `JS` command of `Stop`.")
  attr(:on_restart, :any, default: nil, doc: "Event or `JS` command of `Start over`.")
  attr(:on_approve, :any, default: nil, doc: "Event or `JS` command of `Approve`.")
  attr(:on_skip, :any, default: nil, doc: "Event or `JS` command of `Skip`.")
  attr(:class, :any, default: nil, doc: "Extra classes.")

  attr(:rest, :global,
    include: ~w(phx-target),
    doc: "HTML and `phx-*` attributes. `phx-target` is where all events go."
  )

  slot :step, required: true, doc: "One step. Its text is what there is to do." do
    attr(:id, :string, doc: "Comes back with the events.")
    attr(:state, :string, values: ~w(todo running waiting done skipped stopped failed))
    attr(:doing, :string, doc: "The same in other words while it runs: `Pulling the sales`.")
    attr(:result, :string, doc: "What came of it, at the right once it is done or has failed.")
    attr(:ask, :string, doc: "What the person has to decide while it is `waiting`.")
  end

  def task_plan(assigns) do
    state = assigns.state || "proposed"
    states = Enum.map(assigns.step, &(&1[:state] || "todo"))
    at = Enum.find_index(states, &(&1 in ~w(running waiting)))
    done = Enum.count(states, &(&1 == "done"))

    assigns =
      assigns
      |> Shared.put_id(assigns.id, "task-plan")
      |> assign(
        state: state,
        live?: state in ~w(running waiting),
        target: assigns.rest[:"phx-target"]
      )
      |> assign(at: at && at + 1, done: done, total: length(states))
      |> assign(:took, took(assigns))

    ~H"""
    <section
      id={@id}
      class={Class.merge(["lui-agent-plan lui-agent-card", @class])}
      aria-labelledby={"#{@id}-title"}
      data-state={@state}
      data-on-edit={@on_edit}
      tabindex="-1"
      phx-hook="LanternAgentTaskPlan"
      phx-mounted={JS.ignore_attributes(["data-editing", "data-open"])}
      {@rest}
    >
      <span class="lui-sr-only" role="status">{status(@state, @at && Enum.at(@step, @at - 1))}</span>
      <span
        class="lui-sr-only"
        role="status"
        id={"#{@id}-moved"}
        phx-update="ignore"
        data-part="moved"
      ></span>
      <div class="lui-agent-plan-fold" data-face="line">
        <button type="button" class="lui-agent-plan-line" aria-expanded="false" data-part="open">
          <.mark state="done" />
          <span>{finished(@took)} · {summary(@done, @total)}</span>
          <.icon name="chevron-down" />
        </button>
      </div>
      <div class="lui-agent-plan-fold" data-face="card">
        <div>
          <div class="lui-agent-plan-head">
            <strong id={"#{@id}-title"}>{@title}</strong>
            <span :if={@state == "proposed"}>{count(@total)}</span>
            <Parts.elapsed
              :if={@state not in ~w(proposed done)}
              id={"#{@id}-timer"}
              started_at={@started_at}
              finished_at={@finished_at}
            />
            <span :if={@state != "done"} class="lui-agent-plan-tags" aria-hidden="true">
              <Badge.badge color="success" class="lui-agent-tag" data-on={@state == "running"}>
                {Shared.translate("Running")}
              </Badge.badge>
              <Badge.badge color="warning" class="lui-agent-tag" data-on={@state == "waiting"}>
                {Shared.translate("Waiting for you")}
              </Badge.badge>
              <Badge.badge color="neutral" class="lui-agent-tag" data-on={@state == "stopped"}>
                {Shared.translate("Stopped")}
              </Badge.badge>
              <Badge.badge color="danger" class="lui-agent-tag" data-on={@state == "failed"}>
                {Shared.translate("Failed")}
              </Badge.badge>
            </span>
            <Button.button
              :if={@state == "done"}
              type="button"
              size="icon-sm"
              variant="ghost"
              aria-label={Shared.translate("Fold the plan")}
              aria-expanded="true"
              data-part="fold"
            >
              <.icon name="chevron-up" />
            </Button.button>
          </div>
          <ol class="lui-agent-plan-steps">
            <.step
              :for={{step, i} <- Enum.with_index(@step)}
              id={"#{@id}-#{step[:id] || i}"}
              step={step}
              on_approve={@on_approve}
              on_skip={@on_skip}
              target={@target}
            />
          </ol>
          <.editor :if={@on_edit} id={@id} />
          <div class="lui-agent-plan-foot">
            <span>{foot(@state, @at, @done, @total)}<time :if={@state == "done" && @took}>{@took}</time></span>
            <Button.button
              :if={@state == "proposed" && @on_edit}
              type="button"
              variant="ghost"
              size="sm"
              class="lui-agent-btn"
              data-part="edit"
            >
              <span>{Shared.translate("Edit")}</span><span>{Shared.translate("Finish editing")}</span>
            </Button.button>
            <Button.button
              :if={@state == "proposed" && @on_run}
              type="button"
              variant="solid"
              size="sm"
              class="lui-agent-btn"
              phx-click={@on_run}
              phx-target={@target}
              data-part="run"
            >
              {Shared.translate("Run plan")}<span class="lui-agent-plan-key" aria-hidden="true">⏎</span>
            </Button.button>
            <Button.button
              :if={@live? && @on_stop}
              type="button"
              variant="ghost"
              size="sm"
              class="lui-agent-btn lui-agent-plan-stop"
              phx-click={@on_stop}
              phx-target={@target}
            >
              {Shared.translate("Stop")}
            </Button.button>
            <Button.button
              :if={@state in ~w(done stopped failed) && @on_restart}
              type="button"
              variant="ghost"
              size="sm"
              class="lui-agent-btn"
              phx-click={@on_restart}
              phx-target={@target}
            >
              {Shared.translate("Start over")}
            </Button.button>
          </div>
        </div>
      </div>
    </section>
    """
  end

  attr(:id, :string, required: true)
  attr(:step, :map, required: true)
  attr(:on_approve, :any, required: true)
  attr(:on_skip, :any, required: true)
  attr(:target, :any, required: true)

  defp step(assigns) do
    ~H"""
    <li
      data-id={@step[:id]}
      data-state={@step[:state] || "todo"}
      aria-current={@step[:state] in ~w(running waiting) && "step"}
    >
      <div class="lui-agent-plan-step">
        <%!-- Alone in here: what follows a new mark in the same parent is made anew by a patch. --%>
        <span><.mark id={@id} state={@step[:state] || "todo"} /></span>
        <span class="lui-agent-plan-text">
          <span data-part="title" aria-hidden={@step[:state] == "running" && "true"}>{render_slot(
            @step
          )}</span>
          <span aria-hidden={@step[:state] != "running" && "true"}><.shimmer>
            {@step[:doing] || render_slot(@step)}
          </.shimmer></span>
        </span>
        <span :if={@step[:state] in ~w(done failed) && @step[:result]} class="lui-agent-plan-result">{@step[
          :result
        ]}</span>
        <span :if={@step[:state] == "skipped"} class="lui-agent-plan-result" aria-hidden="true">{Shared.translate(
          "Skipped"
        )}</span>
      </div>
      <div :if={@step[:ask]} class="lui-agent-plan-fold" data-open={@step[:state] == "waiting"}>
        <div>
          <div class="lui-agent-plan-ask">
            <p>{@step[:ask]}</p>
            <Button.button
              :if={@on_approve}
              type="button"
              variant="solid"
              size="sm"
              class="lui-agent-btn"
              phx-click={@on_approve}
              phx-value-id={@step[:id]}
              phx-target={@target}
            >
              {Shared.translate("Approve")}
            </Button.button>
            <Button.button
              :if={@on_skip}
              type="button"
              variant="ghost"
              size="sm"
              class="lui-agent-btn"
              phx-click={@on_skip}
              phx-value-id={@step[:id]}
              phx-target={@target}
            >
              {Shared.translate("Skip")}
            </Button.button>
          </div>
        </div>
      </div>
    </li>
    """
  end

  attr(:id, :string, default: nil)
  attr(:state, :string, required: true)

  # Another id makes another element, so that the mark lands anew.
  defp mark(assigns) do
    assigns = assign(assigns, :word, @words[assigns.state])

    ~H"""
    <span id={@id && "#{@id}-#{@state}"} class="lui-agent-plan-mark" data-state={@state}>
      <.icon :if={@state == "done"} name="check" />
      <.icon :if={@state == "failed"} name="x-mark" />
      <svg
        :if={@state == "waiting"}
        class="lui-icon"
        viewBox="0 0 24 24"
        fill="none"
        stroke="currentColor"
        stroke-linecap="round"
        stroke-linejoin="round"
      >
        <path d="M12 5v7.5l4.5 2.5" />
      </svg>
      <span :if={@id && @word} class="lui-sr-only">{Shared.translate(@word)}</span>
    </span>
    """
  end

  attr(:id, :string, required: true)

  # The browser fills it when the person starts to edit. The first row is what it copies.
  defp editor(assigns) do
    ~H"""
    <div class="lui-agent-plan-edit">
      <ol id={"#{@id}-edit"} phx-update="ignore" data-part="list">
        <li hidden>
          <button type="button" data-part="grip" aria-label={Shared.translate("Move step")}>
            <svg viewBox="0 0 24 24" fill="currentColor" aria-hidden="true">
              <path d="M9 4.3a1.7 1.7 0 1 0 .01 0zm6 0a1.7 1.7 0 1 0 .01 0zm-6 6a1.7 1.7 0 1 0 .01 0zm6 0a1.7 1.7 0 1 0 .01 0zm-6 6a1.7 1.7 0 1 0 .01 0zm6 0a1.7 1.7 0 1 0 .01 0z" />
            </svg>
          </button>
          <%!-- form="": it does not belong to a form around the plan. --%>
          <input
            type="text"
            form=""
            autocomplete="off"
            placeholder={Shared.translate("Describe the step")}
            aria-label={Shared.translate("Step")}
          />
          <button type="button" data-part="remove" aria-label={Shared.translate("Remove step")}><.icon name="x-mark" /></button>
        </li>
      </ol>
      <button type="button" data-part="add"><.icon name="plus" />{Shared.translate("Add step")}</button>
    </div>
    """
  end

  defp took(%{started_at: from, finished_at: to}) when not is_nil(from) and not is_nil(to),
    do: Parts.took(from, to)

  defp took(_assigns), do: nil

  defp finished(nil), do: Shared.translate("Plan finished")
  defp finished(took), do: Shared.translate("Plan finished in %{time}", time: took)

  defp status("done", _step), do: finished(nil)

  defp status("waiting", %{ask: ask}) when is_binary(ask),
    do: Shared.translate("Waiting for you: %{question}", question: ask)

  defp status("waiting", _step), do: Shared.translate("Waiting for you")
  defp status("stopped", _step), do: Shared.translate("Stopped")
  defp status("failed", _step), do: Shared.translate("Failed")
  defp status("running", _step), do: Shared.translate("Running")
  defp status(_state, _step), do: nil

  defp foot("waiting", at, _done, _total),
    do: at && Shared.translate("Paused on step %{step}", step: at)

  defp foot("running", at, _done, total),
    do: at && Shared.translate("Step %{step} of %{total}", step: at, total: total)

  defp foot("stopped", _at, done, total),
    do: Shared.translate("Stopped after %{done} of %{total}", done: done, total: total)

  defp foot("failed", _at, done, total),
    do: Shared.translate("Failed after %{done} of %{total}", done: done, total: total)

  defp foot("done", _at, done, total), do: summary(done, total) <> " "
  defp foot(_state, _at, _done, _total), do: nil

  defp summary(total, total), do: count(total)

  defp summary(done, total),
    do: Shared.translate("%{done} of %{total} steps", done: done, total: total)

  defp count(1), do: Shared.translate("1 step")
  defp count(n), do: Shared.translate("%{count} steps", count: n)
end
