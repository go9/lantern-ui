defmodule LanternUI.Agent.TaskRowsTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  alias LanternUI.Agent.TaskRows

  defp render(fun, assigns \\ %{}) do
    fun.(Map.put(assigns, :__changed__, nil)) |> rendered_to_string() |> Floki.parse_fragment!()
  end

  defp text(html, selector), do: html |> Floki.find(selector) |> Floki.text(sep: " ") |> squish()
  defp squish(text), do: text |> String.split() |> Enum.join(" ")

  defp row(assigns) do
    render(
      fn assigns ->
        ~H"""
        <TaskRows.task_row id="r" state={@state} rank={@rank} open={@open}>
          Draft emails
          <:step :for={{name, detail} <- @steps} detail={detail}>{name}</:step>
        </TaskRows.task_row>
        """
      end,
      Enum.into(assigns, %{state: "todo", rank: 3, open: false, steps: []})
    )
  end

  test "each state has its sign, its pill and its word" do
    for {state, sign, pill, name} <- [
          {"todo", "backlog", "", "Draft emails"},
          {"running", "working", "", "Draft emails Running"},
          {"retrying", "failed", "Failed", "Draft emails Failed, trying again"},
          {"failed", "failed", "Failed", "Draft emails Failed"},
          {"done", "done", "Completed", "Draft emails Completed"}
        ] do
      html = row(state: state, rank: nil)
      assert Floki.attribute(html, ".lui-status-glyph", "data-value") == [sign]
      assert Floki.find(html, ".lui-agent-task-ring") == []
      assert text(html, ".lui-agent-tag") == pill
      # The pill is for the eye: the word next to the name is what is read, once.
      assert text(html, ~s([aria-live="polite"][aria-atomic="true"])) == name
      assert Floki.find(html, ".lui-agent-tag:not([aria-hidden])") == []
      spins = html |> Floki.find(".lui-agent-tag svg") |> length()
      assert spins == if(state == "retrying", do: 1, else: 0)
    end
  end

  test "a rank takes the place of the sign until the task is over" do
    for state <- ~w(todo running) do
      html = row(state: state)
      assert text(html, ".lui-agent-task-ring") == "3"
      assert Floki.find(html, ".lui-status-glyph") == []
    end

    for state <- ~w(retrying failed done) do
      html = row(state: state)
      assert Floki.find(html, ".lui-agent-task-ring") == []
      assert [_] = Floki.find(html, ".lui-status-glyph")
    end
  end

  test "with steps the name is a button that opens them" do
    html = row(steps: [{"Ada", "sent"}, {"Grace", nil}], open: true)
    assert text(html, ~s(button[aria-expanded="true"][aria-controls="r-steps"])) == "Draft emails"
    assert [_] = Floki.find(html, ~s(#r-steps[data-open="true"]))

    assert html |> Floki.find("#r-steps li") |> Enum.map(&squish(Floki.text(&1, sep: " "))) == [
             "Ada sent",
             "Grace"
           ]

    assert [_] = row(steps: [{"Ada", nil}]) |> Floki.find(~s(#r-steps[data-open="false"]))
    assert Floki.find(row([]), "button, .lui-agent-task-chevron") == []
  end

  # A patch takes away what follows an element whose id is new, and with it what the browser
  # keeps there: whether the row is open, and the focus.
  test "only the mark is new in another state" do
    beside = fn state ->
      row(state: state, steps: [{"Ada", nil}])
      |> Floki.find(".lui-agent-task-head > *")
      |> Enum.map(&{elem(&1, 0), Floki.attribute(&1, "id")})
      |> Enum.reject(&match?({"span", []}, &1))
    end

    assert Enum.uniq(for state <- ~w(todo running retrying failed done), do: beside.(state)) ==
             [[{"div", []}, {"svg", []}]]
  end

  test "an unknown state is a plain ring without a word" do
    html = row(state: "paused")
    assert text(html, ".lui-agent-task-ring") == "3"
    assert text(html, ".lui-agent-task-name") == "Draft emails"
    assert Floki.find(html, ".lui-agent-tag") == []
  end

  test "lead takes the place of the ring; meta and end have their own places" do
    html =
      render(fn assigns ->
        ~H"""
        <TaskRows.task_row id="r" class="mine" data-x="1">
          <a href="/t">Set the key</a>
          <:lead><i>*</i></:lead>
          <:meta>Waits for the preview</:meta>
          <:end><button>Set value</button></:end>
        </TaskRows.task_row>
        """
      end)

    assert [_] = Floki.find(html, "#r.mine[data-x]")
    assert text(html, ".lui-agent-task-lead i") == "*"
    assert Floki.find(html, "#r-ring") == []
    assert text(html, ".lui-agent-task-name a") == "Set the key"
    assert text(html, ".lui-agent-task-meta") == "Waits for the preview"
    assert text(html, ".lui-agent-task-end button") == "Set value"
  end

  test "the clock runs from the start and stops at the end" do
    clock = fn to ->
      render(
        fn assigns ->
          ~H"""
          <TaskRows.task_row id="r" started_at={@from} finished_at={@to}>A</TaskRows.task_row>
          """
        end,
        %{from: ~U[2026-12-01 09:00:00Z], to: to}
      )
    end

    assert [_] = Floki.find(clock.(nil), ~s([phx-hook="LanternAgentTimer"]))
    assert text(clock.(~U[2026-12-01 09:01:05Z]), "#r") =~ "1:05"
    assert Floki.find(clock.(~U[2026-12-01 09:01:05Z]), "[phx-hook]") == []
  end

  test "rows stand apart, or share one card" do
    rows = fn variant ->
      render(
        fn assigns ->
          ~H|<TaskRows.task_rows variant={@v} class="mine">A</TaskRows.task_rows>|
        end,
        %{v: variant}
      )
    end

    assert [_] = Floki.find(rows.("list"), ~s(.mine.lui-agent-card[data-variant="list"]))
    assert Floki.find(rows.("capsules"), ".lui-agent-card") == []
    assert [_] = Floki.find(rows.(nil), ~s([data-variant="capsules"]))
  end

  test "every optional attribute accepts nil" do
    html =
      render(fn assigns ->
        ~H"""
        <TaskRows.task_row
          id={nil}
          state={nil}
          rank={nil}
          started_at={nil}
          finished_at={nil}
          open={nil}
          class={nil}
        >
          A
          <:step detail={nil}>B</:step>
        </TaskRows.task_row>
        """
      end)

    assert [_] = Floki.find(html, ~s(.lui-status-glyph[data-value="backlog"]))
    assert [_] = Floki.find(html, ~s(button[aria-expanded="false"]))
  end
end
