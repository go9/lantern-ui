defmodule LanternUI.Charts.GeometryTest do
  use ExUnit.Case, async: true

  alias LanternUI.Charts.{Format, Geometry}

  test "scale maps a value to 0 to 10000, and to the middle of a flat range" do
    assert Geometry.scale(5, 0, 20) == 2500
    assert Geometry.scale(7, 7, 7) == 5000
  end

  test "nice_ticks are round, cover the range and stay whole for whole values" do
    assert Geometry.nice_ticks(2, 38, 5) == [0, 10, 20, 30, 40]
    assert Geometry.nice_ticks(-0.31, 0.3, 5) == [-0.4, -0.2, 0, 0.2, 0.4]
    assert Geometry.nice_ticks(0, 2, 5, integer: true) == [0, 1, 2]
    assert Geometry.nice_ticks(0, 1.0e-10, 3) == [0, 5.0e-11, 1.0e-10]
    assert Geometry.nice_ticks(0.7, 1.1, 5) == [0.7, 0.8, 0.9, 1, 1.1]
  end

  test "nice_ticks widen a flat range, and not below zero for values that are not" do
    assert [0 | _] = ticks = Geometry.nice_ticks(0, 0, 5)
    assert List.last(ticks) >= 1
    ticks = Geometry.nice_ticks(-10, -10, 5)
    assert hd(ticks) < -10 and List.last(ticks) > -10
  end

  test "a time scale takes the step that fits: minutes, days, months, years" do
    unix = &DateTime.to_unix(&1, :microsecond)

    labels = fn from, to ->
      for {label, _} <- Format.scale(:time, [unix.(from), unix.(to)], 6), do: label
    end

    assert labels.(~U[2026-12-01 14:01:00Z], ~U[2026-12-01 14:05:00Z]) ==
             ~w(14:01 14:02 14:03 14:04 14:05)

    assert labels.(~U[2026-12-01 00:00:00Z], ~U[2026-12-29 00:00:00Z]) ==
             ["Dec 1", "Dec 8", "Dec 15", "Dec 22", "Dec 29"]

    assert labels.(~U[2025-11-20 00:00:00Z], ~U[2026-05-20 00:00:00Z]) ==
             ["Dec 2025", "Jan 2026", "Feb 2026", "Mar 2026", "Apr 2026", "May 2026"]

    assert labels.(~U[1990-06-01 00:00:00Z], ~U[2026-05-20 00:00:00Z]) == ~w(2000 2010 2020)
  end
end
