defmodule LanternUI.FilterBarTest do
  use ExUnit.Case, async: true

  import Phoenix.ConnTest
  import Phoenix.LiveViewTest

  @endpoint LanternUI.TestEndpoint

  defmodule Live do
    use Phoenix.LiveView
    use LanternUI

    def mount(_params, _session, socket), do: {:ok, assign(socket, got: nil, status: ["done"])}

    def handle_event("filter", params, socket),
      do: {:noreply, assign(socket, got: params, status: ["done", "7"])}

    def render(assigns) do
      ~H"""
      <.filter_bar id="f" on_change="filter">
        <:filter
          key="status"
          label="Status"
          options={[{"Done", :done}, %{label: "Seven", value: 7, count: 3}]}
          value={@status}
          multiple
        />
        <:filter key="owner" label="Owner" options={["Mira"]} />
        <:filter key="old" label="Old" options={[]} value="gone" hidden />
        <:icon :let={option} key="status"><i>{option.value}</i></:icon>
      </.filter_bar>
      <output>{inspect(@got)}</output>
      """
    end
  end

  setup do
    {:ok, view, _html} = live_isolated(build_conn(), Live)
    %{view: view}
  end

  defp chips(view),
    do:
      view
      |> render()
      |> Floki.parse_document!()
      |> Floki.find(".lui-filter-bar-chip")
      |> Enum.map(&Floki.text(&1, sep: "|"))

  test "a filter with a value has a chip, also a hidden one and a value without an option", %{
    view: view
  } do
    assert [status, old] = chips(view)
    assert status =~ ~r/Status\|\s*Done/
    assert old =~ ~r/Old\|\s*gone/
    refute has_element?(view, "[data-open=old]")
  end

  test "a press sends key and value, and the chip follows", %{view: view} do
    view |> element("#f-status-7") |> render_click()

    assert render(view) =~
             ~s(%{&quot;key&quot; =&gt; &quot;status&quot;, &quot;value&quot; =&gt; &quot;7&quot;})

    assert has_element?(view, "#f-status-7[aria-selected=true]")
    assert view |> chips() |> hd() =~ "Done, Seven"
  end

  test "the button of a chip sends an empty value", %{view: view} do
    view |> element("[aria-label='Remove filter: Status']") |> render_click()
    assert render(view) =~ ~s(&quot;value&quot; =&gt; &quot;&quot;)
  end

  test "icons go to their own filter, counts show, and only one choice closes the list", %{
    view: view
  } do
    assert has_element?(view, "#f-status-7 i", "7")
    assert has_element?(view, "#f-status-7 .lui-filter-bar-count", "3")
    refute has_element?(view, "#f-owner-Mira i")
    assert has_element?(view, "#f-owner-Mira[data-close]")
    refute has_element?(view, "#f-status-7[data-close]")
  end

  defp targeted(assigns) do
    import Phoenix.Component, only: [sigil_H: 2]
    import LanternUI.Components.FilterBar

    ~H"""
    <.filter_bar id="f" on_change="filter" phx-target="3">
      <:filter key="s" label="S" options={["a"]} value="a" />
    </.filter_bar>
    """
  end

  test "phx-target is where every press goes" do
    html = render_component(&targeted/1)
    doc = Floki.parse_fragment!(html)
    assert Floki.find(doc, "[phx-click]:not([phx-target='3'])") == []
    assert length(Floki.find(doc, "[phx-click]")) == 2
    # Typing in it is no change of a form around the bar.
    assert Floki.attribute(doc, "input", "form") == [""]
  end
end
