defmodule LanternUI.Agent.TaskPlanTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  alias LanternUI.Agent.TaskPlan

  defp render(fun, assigns \\ %{}) do
    fun.(Map.put(assigns, :__changed__, nil)) |> rendered_to_string() |> Floki.parse_fragment!()
  end

  defp text(html, selector), do: html |> Floki.find(selector) |> Floki.text(sep: " ") |> squish()
  defp squish(text), do: text |> String.split() |> Enum.join(" ")

  @events %{
    on_edit: "edit",
    on_run: "run",
    on_stop: "stop",
    on_restart: "restart",
    on_approve: "approve",
    on_skip: "skip"
  }

  # The states of the four steps, and the state of the plan
  defp plan(state, steps, events \\ @events) do
    render(
      fn assigns ->
        ~H"""
        <TaskPlan.task_plan
          id="p"
          title="Restock"
          state={@state}
          started_at={(@state != "proposed" && ~U[2026-12-01 09:00:00Z]) || nil}
          finished_at={(@state in ~w(done stopped failed) && ~U[2026-12-01 09:01:05Z]) || nil}
          phx-target="#here"
          {@events}
        >
          <:step
            :for={{step, i} <- Enum.with_index(@steps, 1)}
            id={"s#{i}"}
            state={step}
            doing={"Doing #{i}"}
            result={"Result #{i}"}
            ask={(i == 3 && "Send it?") || nil}
          >
            Do {i}
          </:step>
        </TaskPlan.task_plan>
        """
      end,
      %{state: state, steps: steps, events: events}
    )
  end

  # What the person can press for the server: {words, event}
  defp presses(html) do
    for button <- Floki.find(html, "button[phx-click]") do
      assert Floki.attribute(button, "phx-target") == ["#here"]
      {button |> Floki.text(sep: " ") |> squish(), button |> Floki.attribute("phx-click") |> hd()}
    end
  end

  test "each state offers what can be done now" do
    ask = [{"Approve", "approve"}, {"Skip", "skip"}]
    todo = ~w(todo todo todo todo)
    assert presses(plan("proposed", todo)) == ask ++ [{"Run plan ⏎", "run"}]
    assert presses(plan("running", ~w(running todo todo todo))) == ask ++ [{"Stop", "stop"}]
    assert presses(plan("waiting", ~w(done done waiting todo))) == ask ++ [{"Stop", "stop"}]

    assert presses(plan("stopped", ~w(done stopped todo todo))) ==
             ask ++ [{"Start over", "restart"}]

    assert presses(plan("failed", ~w(done failed todo todo))) ==
             ask ++ [{"Start over", "restart"}]

    assert presses(plan("done", ~w(done done done done))) == ask ++ [{"Start over", "restart"}]
    assert plan("running", ~w(running todo todo todo), %{}) |> presses() == []
  end

  test "the question shows only while the step waits, and its events have the step's id" do
    waiting = plan("waiting", ~w(done done waiting todo))
    assert [_] = Floki.find(waiting, ~s(li[data-id="s3"] .lui-agent-plan-fold[data-open]))
    assert Floki.attribute(waiting, "[phx-value-id]", "phx-value-id") == ["s3", "s3"]
    running = plan("running", ~w(done running todo todo))
    assert Floki.find(running, "li .lui-agent-plan-fold[data-open]") == []
  end

  test "screen readers hear each change of the plan once, with the question" do
    heard = fn state, steps -> text(plan(state, steps), ~s{[role="status"]:not([data-part])}) end
    assert heard.("proposed", ~w(todo todo todo todo)) == ""
    assert heard.("running", ~w(done running todo todo)) == "Running"
    assert heard.("waiting", ~w(done done waiting todo)) == "Waiting for you: Send it?"
    assert heard.("stopped", ~w(done stopped todo todo)) == "Stopped"
    assert heard.("failed", ~w(done failed todo todo)) == "Failed"
    assert heard.("done", ~w(done done done done)) == "Plan finished"
  end

  test "the foot says where it is, the line how it went" do
    foot = fn state, steps -> text(plan(state, steps), ".lui-agent-plan-foot > span") end
    assert foot.("running", ~w(done running todo todo)) == "Step 2 of 4"
    assert foot.("waiting", ~w(done done waiting todo)) == "Paused on step 3"
    assert foot.("stopped", ~w(done stopped todo todo)) == "Stopped after 1 of 4"
    assert foot.("failed", ~w(done failed todo todo)) == "Failed after 1 of 4"
    assert foot.("done", ~w(done done skipped done)) == "3 of 4 steps 1:05"

    line = text(plan("done", ~w(done done done done)), ~s(button[data-part="open"]))
    assert line =~ ~r/Plan finished in 1:05 · 4 steps/
  end

  test "a step reads as what it is doing while it runs, and shows its result after" do
    html = plan("running", ~w(done running todo todo))

    read = fn id ->
      text(html, ~s{li[data-id="#{id}"] .lui-agent-plan-text > :not([aria-hidden="true"])})
    end

    assert read.("s1") == "Do 1"
    assert read.("s2") == "Doing 2"
    assert text(html, ~s(li[aria-current="step"] .lui-sr-only)) == "Working"
    assert text(html, ".lui-agent-plan-result") == "Result 1"
  end

  test "a failed step has its mark and its word, and says why" do
    html = plan("failed", ~w(done failed todo todo))
    assert [_] = Floki.find(html, "#p-s2-failed svg")
    assert text(html, "#p-s2-failed") == "Failed"
    assert text(html, ~s(li[data-id="s2"] .lui-agent-plan-result)) == "Result 2"
    assert text(html, ".lui-agent-tag[data-on]") == "Failed"
  end

  test "an unknown state of the plan or a step is neutral" do
    html = plan("error", ~w(done lost todo todo))
    assert text(html, ~s{[role="status"]:not([data-part])}) == ""
    assert text(html, ".lui-agent-plan-foot > span") == ""
    assert Floki.find(html, ".lui-agent-tag[data-on]") == []
    assert Floki.find(html, "#p-s2-lost > *") == []
  end

  test "it can stand in a form: no button submits, and the fields are not of the form" do
    for {state, step} <- [{"proposed", "todo"}, {"waiting", "waiting"}, {"done", "done"}] do
      html = plan(state, List.duplicate(step, 4))
      assert Floki.find(html, ~s{button:not([type="button"])}) == []
      assert Floki.find(html, ~s{input:not([form=""])}) == []
    end
  end

  # See the same test of task_rows.
  test "only the mark is new in another state, not the words beside it" do
    html = plan("running", ~w(running todo todo todo))
    assert [_] = Floki.find(html, "#p-s1-running")
    assert Floki.find(html, ".lui-agent-plan-step > [id]") == []
  end

  test "a new state makes a new mark, so that it lands anew" do
    mark = fn state ->
      plan("running", [state, "todo", "todo", "todo"])
      |> Floki.attribute("li:first-child .lui-agent-plan-mark", "id")
    end

    assert mark.("running") == ["p-s1-running"]
    assert mark.("done") == ["p-s1-done"]
  end

  test "the list to edit belongs to the browser, and is there only with on_edit" do
    html = plan("proposed", ~w(todo todo todo todo))
    assert [_] = Floki.find(html, ~s(#p[data-on-edit="edit"][phx-hook="LanternAgentTaskPlan"]))
    assert [_] = Floki.find(html, ~s(#p-edit[phx-update="ignore"] > li[hidden]))
    without = plan("proposed", ~w(todo todo todo todo), %{on_run: "run"})
    assert Floki.find(without, ~s(#p-edit, [data-part="edit"])) == []
  end

  test "every optional attribute accepts nil" do
    html =
      render(fn assigns ->
        ~H"""
        <TaskPlan.task_plan
          id={nil}
          title="Restock"
          state={nil}
          started_at={nil}
          finished_at={nil}
          on_edit={nil}
          on_run={nil}
          on_stop={nil}
          on_restart={nil}
          on_approve={nil}
          on_skip={nil}
          class={nil}
        >
          <:step id={nil} state={nil} doing={nil} result={nil} ask={nil}>Do it</:step>
        </TaskPlan.task_plan>
        """
      end)

    assert text(html, "li [data-part=title]") == "Do it"
    assert text(html, ".lui-agent-plan-head") =~ "Restock 1 step"

    for state <- ~w(running waiting done stopped failed) do
      html =
        render(
          fn assigns ->
            ~H"""
            <TaskPlan.task_plan title="Restock" state={@state}>
              <:step state={nil}>Do it</:step>
            </TaskPlan.task_plan>
            """
          end,
          %{state: state}
        )

      assert text(html, "[role=status]") != ""
    end
  end
end
