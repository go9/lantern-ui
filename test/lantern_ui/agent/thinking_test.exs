defmodule LanternUI.Agent.ThinkingTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  alias LanternUI.Agent.Thinking

  defp render(fun, assigns \\ %{}) do
    fun.(Map.put(assigns, :__changed__, nil)) |> rendered_to_string() |> Floki.parse_fragment!()
  end

  defp steps(assigns) do
    ~H"""
    <Thinking.thinking id="t" state={@state} open={@open} label={@label}>
      <:step>Reading briefs</:step>
      <:step detail="6 flavors">Comparing notes</:step>
    </Thinking.thinking>
    """
  end

  defp steps_html(assigns) do
    render(&steps/1, Enum.into(assigns, %{state: "working", open: nil, label: nil}))
  end

  defp open?(html) do
    [expanded] = html |> Floki.find("button") |> Floki.attribute("aria-expanded")
    [controls] = html |> Floki.find("button") |> Floki.attribute("aria-controls")
    [open] = html |> Floki.find("##{controls}") |> Floki.attribute("data-open")
    assert open == expanded
    expanded == "true"
  end

  defp spinning(html),
    do: html |> Floki.find(~s([aria-current="step"])) |> Floki.text() |> String.trim()

  test "open while it works, with the last step spinning; folded when it is done" do
    working = steps_html([])
    assert open?(working)
    assert spinning(working) =~ "Comparing notes"
    assert working |> Floki.find("button .lui-agent-shimmer") |> Floki.text() == "Thinking"

    done = steps_html(state: "done")
    refute open?(done)
    assert spinning(done) == ""
    assert Floki.find(done, ".lui-agent-shimmer") == []
    assert done |> Floki.find("button .lui-agent-thinking-label") |> Floki.text() == "Thought"
  end

  defp ended(assigns) do
    ~H"""
    <Thinking.thinking id="t" state={@state} label="Ran the tests">
      <:step :for={state <- @steps} state={state}>Step</:step>
    </Thinking.thinking>
    """
  end

  test "a run that failed has no check" do
    for {state, steps, sign} <- [
          {"done", ~w(done failed), "failed"},
          {"failed", ~w(done done), "failed"},
          {"failed", [], "failed"},
          # It went wrong on the way and right in the end.
          {"done", ~w(failed done), "done"},
          {"working", ~w(done failed), "working"}
        ] do
      html = render(&ended/1, %{state: state, steps: steps})
      assert Floki.attribute(html, "button .lui-status-glyph", "data-value") == [sign]
      heard = html |> Floki.find("[role=status]") |> Floki.text()
      assert heard == if(sign == "failed", do: "Ran the tests Failed", else: "Ran the tests")
    end
  end

  test "a step without a state is where the run stopped when it is the last" do
    for {state, sign} <- [{"working", "working"}, {"failed", "failed"}, {"done", "done"}] do
      html = steps_html(state: state)
      assert Floki.attribute(html, "li", "data-state") == ["done", sign]
    end
  end

  test "open overrules the state" do
    refute open?(steps_html(open: false))
    assert open?(steps_html(state: "done", open: true))
  end

  defp line(assigns) do
    ~H"""
    <Thinking.thinking
      id="t"
      open={false}
      state={@state}
      label={@label}
      started_at={~U[2026-12-23 12:00:00Z]}
      finished_at={@finished_at}
    />
    """
  end

  defp line_html(assigns),
    do: render(&line/1, Enum.into(assigns, %{state: "working", label: "Reads", finished_at: nil}))

  test "it counts while it works, and says how long it took" do
    assert [_] = Floki.find(line_html([]), "button time")
    # Not at every second.
    assert line_html([]) |> Floki.find("[role=status]") |> Floki.text() == "Reads"

    done = line_html(state: "done", label: "Worked for", finished_at: ~N[2026-12-23 12:01:05])
    assert done |> Floki.find("button time") |> Floki.text() == "1m 5s"
    assert done |> Floki.find("[role=status]") |> Floki.text() == "Worked for 1m 5s"

    # A clock that goes on after the end would lie.
    assert Floki.find(line_html(state: "done"), "time") == []
    assert Floki.find(steps_html([]), "time") == []
  end

  test "screen readers hear the label, from outside the button" do
    html = steps_html(label: "Thought for 4 seconds")
    assert html |> Floki.find(~s([role="status"])) |> Floki.text() == "Thought for 4 seconds"
    assert Floki.find(html, ~s(button [role="status"])) == []
  end

  test "every optional attribute accepts nil" do
    html =
      render(fn assigns ->
        ~H"""
        <Thinking.thinking
          id={nil}
          variant={nil}
          state={nil}
          label={nil}
          query={nil}
          more={nil}
          open={nil}
          class={nil}
        >
          <:step
            state={nil}
            detail={nil}
            href={nil}
            image={nil}
            added={nil}
            removed={nil}
            on_click={nil}
            selected={nil}
          >
            A
          </:step>
        </Thinking.thinking>
        """
      end)

    assert [_] = Floki.find(html, ~s([data-variant="steps"][data-state="working"]))
    assert [_] = Floki.find(html, "li div.lui-agent-step")
    assert Floki.find(html, "p") == []
  end

  test "an address that is not the web, a mail or a path stays text, as in a citation" do
    html =
      render(fn assigns ->
        ~H"""
        <Thinking.thinking id="t" variant="search">
          <:step href="example.com:8080/a">Cones</:step>
        </Thinking.thinking>
        """
      end)

    assert Floki.find(html, "li a") == []
    assert html |> Floki.find("li div.lui-agent-step") |> Floki.text() =~ "Cones"
  end

  test "search shows the query, links to the pages and says how many are left out" do
    html =
      render(fn assigns ->
        ~H"""
        <Thinking.thinking id="t" variant="search" query="waffle cones" more={7}>
          <:step href="https://example.com/a" detail="example.com" image="/a.png">Cones</:step>
          <:step href="https://example.com/b">More cones</:step>
        </Thinking.thinking>
        """
      end)

    assert html |> Floki.find(".lui-agent-thinking-query") |> Floki.text() =~ "waffle cones"

    assert html |> Floki.find(".lui-agent-thinking-more") |> Floki.text() |> String.trim() ==
             "+7 more"

    assert [first, second] = Floki.find(html, ~s(li a[target="_blank"][rel="noreferrer"]))
    assert [_] = Floki.find(first, ~s(img[src="/a.png"][alt=""]))
    assert Floki.find(second, "img") == []
  end

  test "a step has its own state when it says so" do
    html =
      render(fn assigns ->
        ~H"""
        <Thinking.thinking id="t">
          <:step state="working">Reading</:step>
          <:step state="failed">Asking the supplier</:step>
          <:step state="done">Writing</:step>
        </Thinking.thinking>
        """
      end)

    assert ["working", "failed", "done"] =
             html |> Floki.find("li") |> Floki.attribute("data-state")

    assert ["working", "working", "failed", "done"] =
             html |> Floki.find(".lui-status-glyph") |> Floki.attribute("data-value")

    assert spinning(html) == "Reading"
    failed = Floki.find(html, ~s(li[data-state="failed"]))
    assert failed |> Floki.find(".lui-sr-only") |> Floki.text() == "Failed"
    assert length(Floki.find(html, ".lui-sr-only")) == 2
  end

  test "coding shows changed lines, and a step with on_click is a button" do
    html =
      render(fn assigns ->
        ~H"""
        <Thinking.thinking id="t" variant="coding" class="mine" data-x="1">
          <:icon><i>*</i></:icon>
          <:step detail="a.ex" added={74} removed={41} on_click="show" selected>Edit</:step>
          <:step detail="b.ex" added={2} on_click="show">Edit</:step>
        </Thinking.thinking>
        """
      end)

    assert [_] = Floki.find(html, "#t.mine[data-x]")
    assert html |> Floki.find(".lui-agent-thinking-icon") |> Floki.text() |> String.trim() == "*"
    assert ["true", "false"] = html |> Floki.find("li button") |> Floki.attribute("aria-pressed")
    assert ["+74", "+2"] = html |> Floki.find("ins") |> Enum.map(&Floki.text/1)
    assert ["−41", "−0"] = html |> Floki.find("del") |> Enum.map(&Floki.text/1)
  end

  test "steps start one after the other, never more than three behind" do
    html =
      render(fn assigns ->
        ~H"""
        <Thinking.thinking id="t">
          <:step :for={i <- 1..5}>{i}</:step>
        </Thinking.thinking>
        """
      end)

    assert ["--i: 0", "--i: 1", "--i: 2", "--i: 3", "--i: 3"] =
             html |> Floki.find("li") |> Floki.attribute("style")
  end
end
