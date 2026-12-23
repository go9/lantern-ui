defmodule LanternUI.Agent.SearchTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest

  alias LanternUI.Agent.Search

  @endpoint LanternUI.TestEndpoint

  defmodule Live do
    use Phoenix.LiveView
    use LanternUI.Agent

    def mount(_params, _session, socket),
      do: {:ok, assign(socket, found: ~w(Peach Mint), chosen: nil)}

    def render(assigns) do
      ~H"""
      <.search id="s" on_search="find" on_select="take">
        <:result :for={name <- @found} value={name}>{name}</:result>
      </.search>
      <p>{@chosen}</p>
      """
    end

    def handle_event("find", %{"query" => query}, socket),
      do: {:noreply, assign(socket, found: Enum.filter(~w(Peach Mint), &(&1 =~ query)))}

    def handle_event("take", %{"value" => value}, socket),
      do: {:noreply, assign(socket, chosen: "Took " <> value)}
  end

  defp draw(fun, assigns \\ %{}) do
    fun.(Map.put(assigns, :__changed__, nil)) |> rendered_to_string() |> Floki.parse_fragment!()
  end

  defp seven(assigns) do
    ~H"""
    <Search.search id="s" on_search={@on_search} limit={@limit}>
      <:result :for={i <- 1..7}>{i}</:result>
    </Search.search>
    """
  end

  defp shown(assigns),
    do: draw(&seven/1, assigns) |> Floki.find("[role=option]:not([hidden])") |> length()

  test "the server searches, and gets the value of the result" do
    {:ok, view, _html} = live_isolated(Phoenix.ConnTest.build_conn(), Live)
    render_hook(view, "find", %{"query" => "Mi"})
    assert view |> element("[role=option]") |> render() =~ "Mint"
    assert view |> element("[role=option]") |> render_click() =~ "Took Mint"
    refute has_element?(view, "[data-part=empty]:not([hidden])")
    render_hook(view, "find", %{"query" => "none"})
    assert has_element?(view, "[data-part=empty]:not([hidden])")
  end

  test "a few show before anything is typed, or all when the server has chosen them" do
    assert shown(%{on_search: nil, limit: 5}) == 5
    assert shown(%{on_search: nil, limit: 2}) == 2
    assert shown(%{on_search: "find", limit: 5}) == 7
    assert [_] = Floki.find(draw(&seven/1, %{on_search: nil, limit: 2}), ~s([data-limit="2"]))
    assert Floki.find(draw(&seven/1, %{on_search: "find", limit: 2}), "[data-limit]") == []
  end

  test "results can be links, and the texts are yours" do
    html =
      draw(fn assigns ->
        ~H"""
        <Search.search
          id="s"
          placeholder="Search chats"
          no_results_text="Nothing"
          description="Try peach"
          class="mine"
          data-x
        >
          <:result navigate="/a">A</:result>
          <:result patch="/b">B</:result>
          <:result href="/c">C</:result>
        </Search.search>
        """
      end)

    assert ["/a", "/b", "/c"] = html |> Floki.find("a[role=option]") |> Floki.attribute("href")
    assert ["redirect", "patch"] = html |> Floki.find("a") |> Floki.attribute("data-phx-link")

    assert [_] =
             Floki.find(
               html,
               ~s(.mine[data-x][aria-label="Search chats"] input[aria-label="Search chats"])
             )

    assert html |> Floki.find("[data-part=empty]") |> Floki.text() =~ "Nothing"
    assert html |> Floki.find("[data-part=empty]") |> Floki.text() =~ "Try peach"
  end

  test "it is no form and in none, so that it can stand in one" do
    html =
      draw(fn assigns ->
        ~H"""
        <Search.search id="s" on_search="find" phx-target="3" />
        <Search.search id="t" on_search={Phoenix.LiveView.JS.push("find", target: "4")} />
        """
      end)

    assert Floki.find(html, "form, [phx-change]") == []
    assert Floki.attribute(html, "input", "form") == ["", ""]
    assert [first, second] = Floki.attribute(html, "[role=search]", "data-on-search")
    assert first == ~s([["push",{"event":"find"}]])
    assert second =~ ~s("target":"4")
    assert Floki.attribute(html, "#s", "phx-target") == ["3"]
  end

  test "it is named by its label, or else by its placeholder" do
    name = fn html -> html |> Floki.find("input") |> Floki.attribute("aria-label") end

    assert name.(draw(fn assigns -> ~H|<Search.search label="Find a ticket" />| end)) == [
             "Find a ticket"
           ]

    assert name.(draw(fn assigns -> ~H|<Search.search placeholder="Tickets" />| end)) == [
             "Tickets"
           ]
  end

  test "every optional attribute accepts nil" do
    html =
      draw(fn assigns ->
        ~H"""
        <Search.search
          id={nil}
          label={nil}
          placeholder={nil}
          on_select={nil}
          on_search={nil}
          limit={nil}
          no_results_text={nil}
          description={nil}
          class={nil}
        >
          <:result value={nil} navigate={nil} patch={nil} href={nil}>A</:result>
        </Search.search>
        """
      end)

    assert [_] = Floki.find(html, "[data-limit=5] div[role=option]:not([hidden])")
    assert [_] = Floki.find(html, ~s(input[aria-label="Search…"]))
  end

  test "two of them without an id do not share one" do
    html =
      draw(fn assigns ->
        ~H"""
        <Search.search>
          <:result>A</:result>
        </Search.search>
        <Search.search>
          <:result>A</:result>
        </Search.search>
        """
      end)

    ids = html |> Floki.find("[id]") |> Enum.flat_map(&Floki.attribute(&1, "id"))
    assert ids != []
    assert ids == Enum.uniq(ids)
  end

  test "a row keeps its id, and a bad address is not a link" do
    html =
      draw(fn assigns ->
        ~H"""
        <Search.search id="s">
          <:result id="mine" href="/a:b">A</:result>
          <:result href="https://a.b">A</:result>
          <:result href="mailto:a@b.c">A</:result>
          <:result patch="?q=a:b">A</:result>
          <:result href="javascript:alert(1)">A</:result>
          <:result href=" \tJavaScript:alert(1)">A</:result>
          <:result navigate="javascript:alert(1)">A</:result>
          <:result patch="mailto:a@b.c">A</:result>
          <:result href="data:text/html,x">A</:result>
        </Search.search>
        """
      end)

    assert ["/a:b", "https://a.b", "mailto:a@b.c", "?q=a:b"] =
             html |> Floki.find("a") |> Floki.attribute("href")

    assert [_] = Floki.find(html, "a#mine[role=option]")
    assert length(Floki.find(html, "div[role=option]")) == 5
  end
end
