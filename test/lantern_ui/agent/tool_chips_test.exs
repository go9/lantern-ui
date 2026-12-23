defmodule LanternUI.Agent.ToolChipsTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  alias LanternUI.Agent.ToolChips

  defp render(fun, assigns \\ %{}) do
    fun.(Map.put(assigns, :__changed__, nil)) |> rendered_to_string() |> Floki.parse_fragment!()
  end

  defp text(html, selector), do: html |> Floki.find(selector) |> Floki.text(sep: " ") |> squish()
  defp squish(text), do: text |> String.split() |> Enum.join(" ")

  @from ~U[2026-12-01 09:00:00Z]
  @to ~U[2026-12-01 09:00:12Z]

  defp run(assigns) do
    render(
      fn assigns ->
        ~H"""
        <ToolChips.tool_chips
          id="t"
          label="4 tool calls"
          started_at={@from}
          finished_at={@to}
          open={@open}
          class="mine"
          data-x="1"
        >
          <:tool label="Think" icon="sparkles" note="Planning">It goes first.</:tool>
          <:tool id="b" label="Edit" target="a.ex" output={@output} />
          <:tool label="Read" target="b.ex" />
        </ToolChips.tool_chips>
        """
      end,
      Enum.into(assigns, %{from: @from, to: nil, open: nil, output: "+ new\r\n- old\n  same"})
    )
  end

  defp open?(html) do
    [expanded] =
      html |> Floki.find(~s([aria-controls="t-list"])) |> Floki.attribute("aria-expanded")

    assert [^expanded] = html |> Floki.find("#t-list") |> Floki.attribute("data-open")
    expanded == "true"
  end

  test "open while it runs, one line when it is finished, or as open says" do
    assert open?(run([]))
    refute open?(run(to: @to))
    assert open?(run(to: @to, open: true))
    refute open?(run(open: false))
    assert text(run(to: @to), "button.lui-agent-tools-toggle time") == "12s"
    assert [_] = Floki.find(run([]), "#t.mine[data-x]")
  end

  test "screen readers hear the label, from outside the button" do
    assert text(run([]), ~s([role="status"])) == "4 tool calls"
    assert Floki.find(run([]), ~s(button [role="status"])) == []
  end

  test "a tool is a button only when there is something to open" do
    assert [think, edit] = Floki.find(run([]), "button.lui-agent-tool-line")
    assert text(think, "span") == "Think Planning"
    assert text(edit, "code") == "a.ex"
    assert Floki.attribute(edit, "aria-controls") == ["t-b-output"]
    assert text(run([]), "#t-0-output") == "It goes first."
    assert text(run([]), "div.lui-agent-tool-line") == "Read b.ex"
  end

  test "added and removed lines are marked, also with Windows line ends" do
    lines = Floki.find(run([]), "#t-b-output code > span")
    assert Enum.map(lines, &Floki.text/1) == ["+ new", "- old", "  same"]
    assert Enum.map(lines, &Floki.attribute(&1, "data-kind")) == [["added"], ["removed"], []]
  end

  test "in a diff the sign has a column of its own, so that the code lines up" do
    html = files(more: nil, on_more: nil)
    lines = Floki.find(html, "#t-file-0-diff code > span")
    assert Enum.map(lines, &Floki.text/1) == ["a", "b", "  c", ""]
    assert Enum.map(lines, &Floki.attribute(&1, "data-kind")) == [["added"], ["removed"], [], []]
  end

  defp files(assigns) do
    render(
      fn assigns ->
        ~H"""
        <ToolChips.tool_chips id="t" label="Edits" more={@more} on_more={@on_more}>
          <:file name="a.ex" added={74} removed={41} diff={@diff} />
          <:file name="b.css" added={13} removed={0} />
        </ToolChips.tool_chips>
        """
      end,
      Enum.into(assigns, %{diff: "+a\n-b\n   c\n"})
    )
  end

  test "a file with a diff is a button that controls it, others are only text" do
    html = files(more: nil, on_more: nil)

    assert [button] =
             Floki.find(html, ~s(button[aria-controls="t-file-0-diff"][aria-expanded="false"]))

    assert Floki.text(button) =~ "+74"
    assert Floki.text(button) =~ "−41"

    assert [_] =
             Floki.find(
               html,
               ~s(#t-file-0[phx-hook="LanternAgentToolFile"] > #t-file-0-diff[popover])
             )

    assert text(html, "span.lui-agent-tools-file") == "b.css +13"
    assert Floki.find(html, "#t-file-1[phx-hook]") == []
    assert Floki.find(html, ".lui-agent-tools-more") == []
  end

  test "more is a button when there is an event" do
    assert text(files(more: 2, on_more: nil), "span.lui-agent-tools-more") == "+2 more"
    assert text(files(more: 2, on_more: "all"), ~s(button[phx-click="all"])) == "+2 more"
  end

  test "every optional attribute accepts nil" do
    html =
      render(fn assigns ->
        ~H"""
        <ToolChips.tool_chips
          id={nil}
          label="Run"
          started_at={nil}
          finished_at={nil}
          open={nil}
          more={nil}
          on_more={nil}
          class={nil}
        >
          <:tool id={nil} label="Read" icon={nil} target={nil} note={nil} output={nil} />
          <:file name="a.ex" added={nil} removed={nil} diff={nil} />
        </ToolChips.tool_chips>
        """
      end)

    assert [_] = Floki.find(html, "div.lui-agent-tool-line svg")
    assert Floki.find(html, "ins, del, code") == []
    assert length(Floki.find(html, "button")) == 1
  end
end
