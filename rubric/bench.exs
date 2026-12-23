# A10: server render time. Fails when a median is over its limit.
# usage: MIX_ENV=test mix run rubric/bench.exs
defmodule Rubric.Bench do
  use Phoenix.Component
  use LanternUI

  @runs 2000
  # GitHub's machines differ: the same code took 609 to 1066 us there. The limit itself is for a laptop.
  @slack if System.get_env("CI"), do: 1.5, else: 1
  @known "test/known_failures/bench.txt" |> File.read!() |> String.split("\n", trim: true)

  def table(assigns) do
    ~H"""
    <.data_table id="dt" rows={@rows} meta={@meta} path="/x">
      <:col :let={r} label="Name" field={:name} sortable>{r.name}</:col>
      <:col :let={r} label="Qty" field={:qty} sortable>{r.qty}</:col>
      <:col :let={r} label="Status">{r.status}</:col>
      <:col :let={r} label="Owner">{r.owner}</:col>
      <:col :let={r} label="Price" field={:price} sortable>{r.price}</:col>
      <:col :let={r} label="Updated">{r.updated}</:col>
    </.data_table>
    """
  end

  def chart(assigns), do: ~H|<.time_series_chart id="ch" type={:line} series={@series} />|

  # Prints the times and returns whether the median is allowed.
  def run(name, limit, component, assigns) do
    assigns = Map.put(assigns, :__changed__, nil)
    render = fn -> assigns |> component.() |> Phoenix.HTML.Safe.to_iodata() end
    for _ <- 1..200, do: render.()
    times = Enum.sort(for _ <- 1..@runs, do: render |> :timer.tc() |> elem(0))
    [median, p99] = for share <- [0.5, 0.99], do: Enum.at(times, trunc(@runs * share))

    result =
      cond do
        median <= limit * @slack -> "yes"
        name in @known -> "no, a known failure"
        true -> "NO"
      end

    IO.puts("A10 #{name}: median #{median} us, limit #{limit} us (p99 #{p99} us) -> #{result}")
    result != "NO"
  end
end

rows =
  for i <- 1..100 do
    day = rem(i, 28) + 1

    %{
      id: i,
      name: "Row #{i}",
      qty: i,
      status: "ok",
      owner: "User #{i}",
      price: i * 3,
      updated: "2026-12-#{day}"
    }
  end

meta = %{
  flop: %{order_by: [], order_directions: []},
  params: %{},
  current_page: 1,
  total_pages: 4,
  page_size: 100,
  total_count: 400
}

series =
  for s <- 1..3 do
    points = for i <- 1..365, do: %{x: i, y: :math.sin(i / 9 + s) * 50 + s * 10}
    %{id: "s#{s}", label: "S#{s}", points: points}
  end

allowed = [
  Rubric.Bench.run("data_table 100 rows x 6 columns", 1000, &Rubric.Bench.table/1, %{
    rows: rows,
    meta: meta
  }),
  Rubric.Bench.run("time_series_chart 3 series x 365 points", 4000, &Rubric.Bench.chart/1, %{
    series: series
  })
]

if not Enum.all?(allowed), do: System.halt(1)
