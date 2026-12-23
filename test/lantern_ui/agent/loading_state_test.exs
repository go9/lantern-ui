defmodule LanternUI.Agent.LoadingStateTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  alias LanternUI.Agent.LoadingState

  defp render(fun),
    do: fun.(%{__changed__: nil}) |> rendered_to_string() |> Floki.parse_fragment!()

  test "says what it is doing, once, and for how long" do
    html =
      render(fn assigns ->
        ~H"""
        <LoadingState.loading_state
          id="l"
          label="Reading 12 files"
          started_at={DateTime.add(DateTime.utc_now(), -62)}
          class="mine"
          data-x="1"
        />
        """
      end)

    assert [_] = Floki.find(html, "#l.mine[data-x]")
    assert html |> Floki.find(~s([role="status"])) |> Floki.text() == "Reading 12 files"

    assert html |> Floki.find(~s(.lui-agent-timer[aria-hidden="true"])) |> Floki.text() =~
             ~r/^1m [2-9]\.\ds$/

    assert Floki.find(html, ~s([role="status"] .lui-agent-timer)) == []
    assert Floki.find(html, ".lui-agent-loading-media") == []
  end

  test "every optional attribute accepts nil" do
    html =
      render(fn assigns ->
        ~H"""
        <LoadingState.loading_state id={nil} label={nil} variant={nil} started_at={nil} class={nil} />
        """
      end)

    assert html |> Floki.find(~s([role="status"])) |> Floki.text() == "Working"
    assert [_] = Floki.find(html, ~s(.lui-agent-cells[data-variant="drive"]))
    assert html |> Floki.find(~s(.lui-agent-timer[aria-hidden="true"])) |> Floki.text() == "0.0s"
  end

  test "drive and dots sweep to the right, orbit goes round a dark middle" do
    delays = fn variant ->
      html =
        render(fn assigns ->
          assigns = assign(assigns, :variant, variant)
          ~H|<LoadingState.loading_state id="l" variant={@variant} />|
        end)

      assert [_] = Floki.find(html, ~s([aria-hidden="true"][data-variant="#{variant}"]))

      for cell <- Floki.find(html, ".lui-agent-cells i") do
        case Floki.attribute(cell, "style") do
          [""] -> nil
          ["animation-delay: " <> ms] -> ms |> Integer.parse() |> elem(0)
        end
      end
    end

    assert delays.("drive") == delays.("dots")
    assert Enum.take(delays.("drive"), 3) == [90, 180, 270]
    assert length(delays.("orbit")) == 9
    assert Enum.at(delays.("orbit"), 4) == nil
  end

  test "a picture goes in a card, with the grid behind it" do
    html =
      render(fn assigns ->
        ~H"""
        <LoadingState.loading_state id="l" variant="orbit">
          <img src="/a.png" alt="A cone" />
        </LoadingState.loading_state>
        """
      end)

    assert [_] = Floki.find(html, ~s(.lui-agent-loading-media [data-variant="drive"]))
    assert [_] = Floki.find(html, ~s(.lui-agent-loading-media img[alt="A cone"]))
  end

  test "says what it runs, and stands still when nothing is heard" do
    render = fn state ->
      render(fn assigns ->
        assigns = assign(assigns, :state, state)

        ~H"""
        <LoadingState.loading_state label="Tests" state={@state} code="mix test">
          <:trailing>Heard 12s ago</:trailing>
        </LoadingState.loading_state>
        """
      end)
    end

    working = render.("working")
    assert working |> Floki.find("code") |> Floki.text() == "mix test"
    assert working |> Floki.find(".lui-agent-loading-end") |> Floki.text() == "Heard 12s ago"

    quiet = render.("quiet")
    assert Floki.attribute(quiet, "data-state") == ["quiet"]
    assert quiet |> Floki.find("[role=status]") |> Floki.text() |> String.trim() == "Tests"

    for gone <-
          ~w(code .lui-agent-loading-line>.lui-agent-cells .lui-agent-shimmer .lui-agent-timer),
        do: assert(Floki.find(quiet, gone) == [])
  end
end
