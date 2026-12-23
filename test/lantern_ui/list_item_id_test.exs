defmodule LanternUI.ListItemIdTest do
  @moduledoc """
  What people opened belongs to one line or event. The client finds it by its id, so another
  line may never get the id of an open one.
  """
  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest

  @endpoint LanternUI.TestEndpoint

  defmodule Live do
    use Phoenix.LiveView
    use LanternUI, only: [:log_view, :timeline]

    def mount(_params, _session, socket),
      do: {:ok, assign(socket, items: ["one", "two"], severity: "info", status: "active")}

    def handle_event("prepend", _params, socket),
      do: {:noreply, update(socket, :items, &["zero" | &1])}

    def handle_event("append", _params, socket),
      do: {:noreply, update(socket, :items, &(&1 ++ ["three"]))}

    def handle_event("state", _params, socket),
      do: {:noreply, assign(socket, severity: "error", status: "done")}

    def render(assigns) do
      ~H"""
      <.log_view id="text">
        <.log_line :for={item <- @items} text={item} severity={@severity}>
          <:detail>{item}</:detail>
        </.log_line>
      </.log_view>
      <.log_view id="markup">
        <.log_line :for={item <- @items} severity={@severity}>
          <b>{item}</b>
          <:detail>{item}</:detail>
        </.log_line>
      </.log_view>
      <.log_view id="keyed">
        <.log_line :for={item <- @items} :key={item} text={item} severity={@severity}>
          <:detail>{item}</:detail>
        </.log_line>
      </.log_view>
      <.log_view id="given">
        <.log_line :for={item <- @items} id={item} text={item} severity={@severity}>
          <:detail>{item}</:detail>
        </.log_line>
      </.log_view>
      <.timeline id="events">
        <.timeline_item :for={item <- @items} title={item} status={@status}>
          <:detail>{item}</:detail>
        </.timeline_item>
      </.timeline>
      <.timeline id="keyed-events">
        <.timeline_item :for={item <- @items} :key={item} title={item} status={@status}>
          <:detail>{item}</:detail>
        </.timeline_item>
      </.timeline>
      """
    end
  end

  setup do
    {:ok, view, html} = live_isolated(Phoenix.ConnTest.build_conn(), Live)
    {:ok, view: view, before: ids(html)}
  end

  # %{"text" => %{"one" => id, "two" => id}, ...}
  defp ids(html) do
    for list <- html |> Floki.parse_document!() |> Floki.find(".lui-log-view, .lui-timeline"),
        into: %{} do
      items =
        for item <- Floki.find(list, "li"), into: %{} do
          [id] = Floki.attribute(item, "id")
          detail = Floki.find(item, ".lui-log-line-detail, .lui-timeline-detail")
          {detail |> Floki.text() |> String.trim(), id}
        end

      [name] = Floki.attribute(list, "id")
      {name, items}
    end
  end

  test "every line and event with a detail has its own id", %{before: before} do
    ids = Enum.flat_map(before, fn {_list, items} -> Map.values(items) end)
    assert length(ids) == 12
    assert ids == Enum.uniq(ids)
  end

  # The client of LiveViewTest crashed on an item that moves (phoenix_live_view#3963). Browsers do not.
  if Version.match?(to_string(Application.spec(:phoenix_live_view, :vsn)), "< 1.1.9"),
    do: @tag(skip: "needs LiveViewTest 1.1.9")

  test "an id never moves to another line", %{view: view, before: before} do
    now = view |> render_click("prepend") |> ids()

    for {list, items} <- now, {name, id} <- items, {other, old} <- before[list], id == old do
      assert name == other, "in #{list}, #{name} got the id of #{other}"
    end

    for list <- ~w(keyed given keyed-events) do
      assert Map.take(now[list], ~w(one two)) == before[list]
    end
  end

  test "new lines and another state keep every id", %{view: view, before: before} do
    render_click(view, "append")
    now = view |> render_click("state") |> ids()
    for {list, items} <- before, do: assert(Map.take(now[list], ~w(one two)) == items)
  end
end
