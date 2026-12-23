defmodule LanternUI.Agent.SidebarNavTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  alias LanternUI.Agent.SidebarNav

  defp render(fun, assigns \\ %{}) do
    fun.(Map.put(assigns, :__changed__, nil)) |> rendered_to_string() |> Floki.parse_fragment!()
  end

  defp texts(html, selector),
    do: html |> Floki.find(selector) |> Enum.map(&String.trim(Floki.text(&1)))

  test "rows are links or buttons, one is marked, and counts show" do
    html =
      render(fn assigns ->
        ~H"""
        <SidebarNav.sidebar_nav id="s" label="Creamery" class="mine" data-x>
          <:logo><i>logo</i></:logo>
          <:workspace name="Ops"><b>menu</b></:workspace>
          <:item label="New" on_click="new"><i>+</i></:item>
          <:item label="Inbox" navigate="/inbox" count={3} active><i>i</i></:item>
          <:chat label="One" patch="/1" />
          <:chat label="Two" href="/2" />
          <:chat label="Three" on_click="open" active />
          <:footer><u>Upgrade</u></:footer>
        </SidebarNav.sidebar_nav>
        """
      end)

    assert [_] =
             Floki.find(html, ~s(nav#s.mine[data-x][aria-label="Creamery"][data-remember="s"]))

    assert ["New", "Inbox"] = texts(html, "#s-items li span")
    assert ["3"] = texts(html, "small")
    assert ["/inbox", "/1", "/2"] = html |> Floki.find("li a") |> Floki.attribute("href")
    assert ["new", "open"] = html |> Floki.find("li button") |> Floki.attribute("phx-click")

    assert ["page", "true"] =
             html
             |> Floki.find("[data-glide-row][data-active]")
             |> Floki.attribute("aria-current")

    assert ["Ops"] = texts(html, "#s-workspace .lui-agent-sidebar-workspace > span")
    assert ["Upgrade"] = texts(html, ".lui-agent-sidebar-foot")
  end

  test "what is not used is not there" do
    html =
      render(fn assigns ->
        ~H"""
        <SidebarNav.sidebar_nav id="s" collapsible={false} search={false}>
          <:chat label="One" />
        </SidebarNav.sidebar_nav>
        """
      end)

    gone = ".lui-agent-sidebar-head, .lui-agent-sidebar-foot, form, #s-items, [data-part=search]"
    assert Floki.find(html, gone) == []
    assert ["One"] = texts(html, "#s-rows li")
  end

  test "your own list, its actions and its search" do
    html =
      render(fn assigns ->
        ~H"""
        <SidebarNav.sidebar_nav id="s" list_label="Tickets" on_search="find">
          <:workspace><b>Mine</b></:workspace>
          <:list_action><u>Filter</u></:list_action>
          <:list><i data-glide-row>One</i></:list>
        </SidebarNav.sidebar_nav>
        """
      end)

    assert [_] = Floki.find(html, "nav:not([data-filter]) #s-rows > i")
    assert Floki.find(html, "ul") == []

    assert [_] =
             Floki.find(
               html,
               "form[phx-change=find][phx-submit=find] #s-query[phx-update=ignore]"
             )

    assert [_] = Floki.find(html, ~s(input[aria-label="Search tickets"]))
    assert [_] = Floki.find(html, ~s([role=status][data-text="No tickets found"]))
    assert ["Filter"] = texts(html, ".lui-agent-sidebar-label u")
    assert ["Mine"] = texts(html, ".lui-agent-sidebar-head b")
    assert Floki.find(html, ".lui-dropdown") == []
  end

  test "the heading folds the list" do
    html =
      render(fn assigns ->
        ~H|<SidebarNav.sidebar_nav id="s"><:chat label="One" /></SidebarNav.sidebar_nav>|
      end)

    assert [_] =
             Floki.find(
               html,
               ~s([data-part=fold][aria-expanded=true][aria-controls="s-fold"][phx-click])
             )

    assert [_] = Floki.find(html, ~s(#s-fold[data-open=true] li))
  end

  test "every optional attribute accepts nil, and nothing is remembered without an id" do
    html =
      render(fn assigns ->
        ~H"""
        <SidebarNav.sidebar_nav
          id={nil}
          label={nil}
          list_label={nil}
          search={nil}
          on_search={nil}
          collapsible={nil}
          class={nil}
        >
          <:workspace name={nil}>W</:workspace>
          <:item
            label="A"
            active={nil}
            count={nil}
            on_click={nil}
            navigate={nil}
            patch={nil}
            href={nil}
          />
          <:chat
            label="B"
            active={nil}
            count={nil}
            on_click={nil}
            navigate={nil}
            patch={nil}
            href={nil}
          />
        </SidebarNav.sidebar_nav>
        """
      end)

    assert [_] =
             Floki.find(html, ~s|nav[aria-label="Workspace"][data-filter]:not([data-remember])|)

    assert length(Floki.find(html, "li button[type=button]")) == 2
    assert Floki.find(html, "[aria-current], [data-active], small, form") == []
  end

  test "two of them without an id do not share one" do
    html =
      render(fn assigns ->
        ~H"""
        <SidebarNav.sidebar_nav>
          <:workspace name="W">Menu</:workspace>
          <:item label="A" />
          <:chat label="B" />
        </SidebarNav.sidebar_nav>
        <SidebarNav.sidebar_nav>
          <:workspace name="W">Menu</:workspace>
          <:item label="A" />
          <:chat label="B" />
        </SidebarNav.sidebar_nav>
        """
      end)

    ids = html |> Floki.find("[id]") |> Enum.flat_map(&Floki.attribute(&1, "id"))
    assert ids != []
    assert ids == Enum.uniq(ids)
  end

  test "a row keeps its id, and a bad address is not a link" do
    html =
      render(fn assigns ->
        ~H"""
        <SidebarNav.sidebar_nav id="s" collapsible={false} search={false}>
          <:chat id="mine" label={nil} href="/a:b">A</:chat>
          <:chat label={nil} href="https://a.b">A</:chat>
          <:chat label={nil} href="mailto:a@b.c">A</:chat>
          <:chat label={nil} patch="?q=a:b">A</:chat>
          <:chat label={nil} href="javascript:alert(1)">A</:chat>
          <:chat label={nil} href=" \tJavaScript:alert(1)">A</:chat>
          <:chat label={nil} navigate="javascript:alert(1)">A</:chat>
          <:chat label={nil} patch="mailto:a@b.c">A</:chat>
          <:chat label={nil} href="data:text/html,x">A</:chat>
        </SidebarNav.sidebar_nav>
        """
      end)

    assert ["/a:b", "https://a.b", "mailto:a@b.c", "?q=a:b"] =
             html |> Floki.find("a") |> Floki.attribute("href")

    assert [_] = Floki.find(html, "li#mine > a")
    assert length(Floki.find(html, "li > button")) == 5
  end
end
