defmodule LanternUI.AgentTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  alias LanternUI.Agent.Parts
  alias LanternUI.Agent.Text

  defp render(fun), do: fun.(%{__changed__: nil}) |> rendered_to_string()

  test "use LanternUI.Agent goes together with use LanternUI" do
    names = fn registry ->
      for {_, module} <- registry, {name, %{kind: :def}} <- module.__components__(), do: name
    end

    agent = names.(LanternUI.Agent.__components__())
    assert agent -- Enum.uniq(agent) == []
    assert agent -- names.(LanternUI.__components__()) == agent

    assert map_size(LanternUI.__all__()) ==
             map_size(LanternUI.__components__()) + map_size(LanternUI.Agent.__components__())
  end

  test "only: and except: work as in use LanternUI" do
    [{module, _}] =
      Code.compile_string("""
      defmodule LanternUI.AgentTest.Only do
        use Phoenix.Component
        use LanternUI.Agent, only: [:text]
        def loading_state(_), do: :mine
        def label(assigns), do: ~H"<.shimmer>Reading</.shimmer>"
      end
      """)

    assert module.loading_state(nil) == :mine
    assert rendered_to_string(module.label(%{})) =~ "lui-agent-shimmer"

    [{module, _}] =
      Code.compile_string("""
      defmodule LanternUI.AgentTest.Except do
        use Phoenix.Component
        use LanternUI.Agent, except: [sidebar_nav: 1]
        def sidebar_nav(assigns), do: ~H"<.search />"
      end
      """)

    assert rendered_to_string(module.sidebar_nav(%{})) =~ "lui-agent-search"
  end

  test "shimmer, entity_chip and pill show their text" do
    html =
      render(fn assigns ->
        ~H"""
        <Text.shimmer class="mine" data-x="1">Reading</Text.shimmer>
        <Text.entity_chip name="Ada Lovelace" color="success" class={nil} />
        <Text.pill color="warning" dot>Late</Text.pill>
        <Text.pill color={nil} class={nil}>7 days</Text.pill>
        """
      end)
      |> Floki.parse_fragment!()

    assert html |> Floki.find("span.lui-agent-shimmer.mine[data-x]") |> Floki.text() == "Reading"
    chip = Floki.find(html, ~s(.lui-agent-entity[data-color="success"]))
    assert Floki.text(chip) == "AAda Lovelace"
    assert chip |> Floki.find("[aria-hidden]") |> Floki.text() == "A"

    assert html |> Floki.find(~s(.lui-agent-pill-dot[data-color="warning"])) |> Floki.text() =~
             "Late"

    assert html
           |> Floki.find(~s{.lui-agent-pill[data-color="neutral"]:not(.lui-agent-pill-dot)})
           |> Floki.text() =~ "7 days"
  end

  test "clock writes tenths of a second and minutes" do
    assert Parts.clock(0, "tenths") == "0.0s"
    assert Parts.clock(3_449, "tenths") == "3.4s"
    assert Parts.clock(62_300, "tenths") == "1m 2.3s"
    assert Parts.clock(65_000, "clock") == "1:05"
    assert Parts.clock(65_000, "recording") == "01:05"
  end

  # The same table as in test/js/agent_hooks_test.mjs.
  test "clock goes on to hours at 60 minutes and to days at 24 hours" do
    for {ms, tenths, clock} <- [
          {59_900, "59.9s", "0:59"},
          {60_000, "1m 0.0s", "1:00"},
          {3_599_900, "59m 59.9s", "59:59"},
          {3_600_000, "1h 0m", "1:00:00"},
          {57_600_000, "16h 0m", "16:00:00"},
          {86_399_900, "23h 59m", "23:59:59"},
          {86_400_000, "1d 0h", "1d 0h"},
          {183_600_000, "2d 3h", "2d 3h"}
        ] do
      assert {Parts.clock(ms, "tenths"), Parts.clock(ms, "clock")} == {tenths, clock}
    end

    assert Parts.clock(3_600_000, "recording") == "1:00:00"
  end

  @css Path.expand("../../../assets/agent", __DIR__)
  test "a text column is as wide as the app makes it, a card with buttons has a limit" do
    rule = fn file, class ->
      Regex.run(~r/^\.#{class} \{([^}]*)\}/m, File.read!("#{@css}/#{file}.css")) |> List.last()
    end

    for {file, class} <- [
          {"streaming_text", "lui-agent-answer"},
          {"thinking", "lui-agent-thinking"},
          {"context_cards", "lui-agent-context"}
        ] do
      refute rule.(file, class) =~ "max-width"
      # Else a line of code or a cut label makes a phone's page wider than the phone.
      assert rule.(file, class) =~ "minmax(0, 1fr)"
    end

    refute rule.("chat", "lui-agent-chat") =~ "max-width"

    for {file, class} <- [
          {"approval_expired", "lui-agent-expired"},
          {"credential_setup", "lui-agent-credential"},
          {"recommendation_card", "lui-agent-recommendation"}
        ],
        do: assert(rule.(file, class) =~ "max-width")
  end

  test "since counts from a time, never below zero" do
    assert Parts.since(nil) == 0
    assert Parts.since(DateTime.add(DateTime.utc_now(), 60)) == 0
    assert Parts.since(DateTime.add(DateTime.utc_now(), -60)) in 60_000..61_000
  end

  test "elapsed runs until it knows the end, and is not there without a start" do
    html = fn from, to ->
      render(fn assigns ->
        assigns = assign(assigns, from: from, to: to)
        ~H|<Parts.elapsed id="e" started_at={@from} finished_at={@to} />|
      end)
      |> Floki.parse_fragment!()
    end

    now = DateTime.utc_now()
    from = DateTime.add(now, -65)
    assert [_] = Floki.find(html.(from, nil), ~s(#e[phx-hook="LanternAgentTimer"]))
    # A busy computer may be some seconds late.
    assert Floki.text(html.(from, nil)) =~ ~r"1:0[5-9]"
    assert Floki.find(html.(from, now), "[phx-hook]") == []
    assert Floki.text(html.(from, now)) =~ "1:05"
    assert Parts.took(now, from) == "0:00"
    assert Floki.find(html.(nil, nil), "span") == []
  end

  test "the parts with a hook tell it what it needs" do
    html =
      render(fn assigns ->
        ~H"""
        <Parts.timer id="t" ms={65_000} format="clock" down />
        <Parts.stream_text id="s" text="Two <b>" streaming />
        <Parts.reveal id="r" open={false}>More</Parts.reveal>
        <Parts.glide id="g" role="list"><i data-glide-row>One</i></Parts.glide>
        """
      end)
      |> Floki.parse_fragment!()

    assert [_] =
             Floki.find(
               html,
               ~s(#t[aria-hidden="true"][data-down][data-ms="65000"][phx-hook="LanternAgentTimer"])
             )

    assert html |> Floki.find("#t") |> Floki.text() == "1:05"

    assert [_] =
             Floki.find(html, ~s(#s[data-text="Two <b>"][data-streaming][phx-update="ignore"]))

    assert html |> Floki.find("#s") |> Floki.text() == "Two <b>"
    assert [_] = Floki.find(html, ~s(#r[data-open="false"][phx-hook="LanternAgentHeight"]))
    assert [_] = Floki.find(html, ~s(#g[role="list"][phx-hook="LanternAgentGlide"]))
  end

  test "segments are radio buttons with the chosen one checked" do
    html =
      render(fn assigns ->
        ~H"""
        <Parts.segments
          id="view"
          label="View"
          options={[{"Code", "code"}, {"Preview", "preview"}]}
          value="preview"
          on_change="view"
        />
        """
      end)
      |> Floki.parse_fragment!()

    assert [_] = Floki.find(html, ~s([role="radiogroup"][aria-label="View"]))

    assert html |> Floki.find(~s([role="radio"][aria-checked="true"])) |> Floki.text() =~
             "Preview"

    assert html |> Floki.find("#view") |> Floki.attribute("style") |> hd() =~ "--i: 1"
  end
end
