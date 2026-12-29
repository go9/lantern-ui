defmodule LanternUI.AppShellTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1, live_isolated: 3]

  alias LanternUI.ARIAConformance
  alias LanternUI.Components.Layout

  @endpoint LanternUI.TestEndpoint

  defmodule Late do
    use Phoenix.LiveView

    def mount(_params, %{"two" => two}, socket), do: {:ok, assign(socket, two: two, n: 0)}
    def handle_info(:count, socket), do: {:noreply, assign(socket, n: 7)}

    def render(assigns) do
      ~H"""
      <Layout.app_shell id="app">
        <:brand>Acme</:brand>
        <:sidebar_header><i class="n">{@n}</i></:sidebar_header>
        <:sidebar><i class="n">{@n}</i></:sidebar>
        <:sidebar_footer><i class="n">{@n}</i></:sidebar_footer>
        <:second_sidebar :if={@two} label="Chats"><i class="n">{@n}</i></:second_sidebar>
        Body
      </Layout.app_shell>
      """
    end
  end

  # A slot that a component hands on under another name is not drawn again after a patch.
  test "what the sidebar shows changes with the page, with one bar and with two" do
    for {two, count} <- [{false, 3}, {true, 4}] do
      {:ok, view, html} =
        live_isolated(Phoenix.ConnTest.build_conn(), Late, session: %{"two" => two})

      numbers =
        &(&1
          |> Floki.parse_fragment!()
          |> Floki.find(".n")
          |> Enum.map(fn n -> Floki.text(n) end))

      assert numbers.(html) == List.duplicate("0", count)
      send(view.pid, :count)
      assert numbers.(Phoenix.LiveViewTest.render(view)) == List.duplicate("7", count)
    end
  end

  defp render(fun, assigns \\ %{}),
    do: fun.(Map.put(assigns, :__changed__, nil)) |> rendered_to_string()

  defp shell(assigns) do
    ~H"""
    <Layout.app_shell id="app" collapsible={@collapsible} collapsed={@collapsed}>
      <:brand>Acme</:brand>
      <:sidebar><Layout.nav_item label="Home" navigate="/" /></:sidebar>
      Body
    </Layout.app_shell>
    """
  end

  defp parsed(assigns), do: render(&shell/1, assigns) |> Floki.parse_fragment!()

  defp toggle(doc), do: Floki.find(doc, ~s([data-part="sidebar-collapse"]))

  describe "folding the sidebar" do
    test "the button says whether the sidebar is folded" do
      open = parsed(%{collapsible: true, collapsed: false})
      folded = parsed(%{collapsible: true, collapsed: true})

      assert Floki.attribute(toggle(open), "aria-pressed") == ["false"]
      assert Floki.attribute(toggle(folded), "aria-pressed") == ["true"]
      assert Floki.attribute(open, "#app", "data-collapsed") == []
      assert Floki.attribute(folded, "#app", "data-collapsed") == ["data-collapsed"]
    end

    test "collapsible={false} removes the button and its restore script" do
      doc = parsed(%{collapsible: false, collapsed: false})

      assert toggle(doc) == []
      # Left: the one that puts back the scroll position, once the list has its height.
      assert [_] = Floki.find(doc, "script")
      assert [_] = Floki.find(doc, "aside > script:last-child")
    end

    test "the moduledoc's CSP hashes are those of the scripts that are rendered" do
      html = render(&shell/1, %{collapsible: nil, collapsed: nil})
      {:docs_v1, _, _, _, %{"en" => moduledoc}, _, _} = Code.fetch_docs(Layout)

      assert [_, _] = scripts = Regex.scan(~r|<script>(.*?)</script>|s, html)

      for [_, script] <- scripts do
        assert moduledoc =~ "'sha256-" <> Base.encode64(:crypto.hash(:sha256, script)) <> "'"
      end
    end

    test "the script comes before everything it affects" do
      assert [{"div", _, [{"script", _, _} | _]}] =
               parsed(%{collapsible: true, collapsed: false})
    end
  end

  # One `@active` per kind of item; each has its own markup.
  test "the current page is marked in every kind of item" do
    html =
      render(fn assigns ->
        ~H"""
        <Layout.nav_item id="link" label="Link" navigate="/" active />
        <Layout.nav_item id="button" label="Button" phx-click="go" active />
        <Layout.nav_item id="pinned" label="Pinned" navigate="/" active>
          <:action label="Unpin" />
        </Layout.nav_item>
        <Layout.nav_item id="split" label="Split" navigate="/" active>
          <:subnav>a</:subnav>
        </Layout.nav_item>
        <Layout.nav_item id="group" label="Group" active>
          <:subnav>b</:subnav>
        </Layout.nav_item>
        """
      end)

    doc = Floki.parse_fragment!(html)

    for selector <- ["#link", "#button", "#pinned > a", "#split a", "#group > button"] do
      item = Floki.find(doc, selector)
      assert [class] = Floki.attribute(item, "class"), selector
      assert class =~ "lui-nav-item-active", selector
    end

    for selector <- ["#link", "#button", "#pinned > a", "#split a"] do
      assert Floki.attribute(doc, selector, "aria-current") == ["page"], selector
    end
  end

  # The hook draws the rail's tooltip from the label; a native title would show a second one.
  # The hook compares these after a patch and after a navigation: a new answer from the
  # server wins over what the person folded.
  test "the server says what it wants folded, apart from what is folded now" do
    for collapsed <- [true, false] do
      doc = parsed(%{collapsible: true, collapsed: collapsed})
      assert Floki.attribute(doc, "#app", "data-default-collapsed") == ["#{collapsed}"]

      doc =
        render(
          fn assigns ->
            ~H"""
            <Layout.nav_item label="Docs" open={@open}>
              <:subnav><Layout.nav_item label="Intro" navigate="/intro" /></:subnav>
            </Layout.nav_item>
            """
          end,
          %{open: collapsed}
        )
        |> Floki.parse_fragment!()

      assert Floki.attribute(doc, "[data-default-expanded]", "data-default-expanded") ==
               ["#{collapsed}"]
    end
  end

  test "nav items have no native title" do
    html =
      render(fn assigns ->
        ~H"""
        <Layout.nav_item label="Link" navigate="/" />
        <Layout.nav_item label="Button" />
        <Layout.nav_item label="Group">
          <:subnav>b</:subnav>
        </Layout.nav_item>
        """
      end)

    refute html =~ "title="
  end

  test "optional attributes accept nil" do
    html =
      render(fn assigns ->
        ~H"""
        <Layout.app_shell
          id="app"
          collapsible={nil}
          collapsed={nil}
          compact={nil}
          inset={nil}
          nav_label={nil}
          class={nil}
        >
          <:brand>Acme</:brand>
          <:sidebar>
            <Layout.nav_group label={nil} class={nil}>
              <Layout.nav_item
                id={nil}
                label="Home"
                open={nil}
                icon={nil}
                badge={nil}
                active={nil}
                navigate={nil}
                storage_key={nil}
                disclosure_label={nil}
              >
                <:subnav>a</:subnav>
              </Layout.nav_item>
              <Layout.nav_link label="Docs" href="/docs" icon={nil} external={nil} />
            </Layout.nav_group>
          </:sidebar>
          <Layout.breadcrumb_bar id={nil} max_inline={nil}>
            trail
            <:actions label="A">a</:actions>
          </Layout.breadcrumb_bar>
          <Layout.page_shell
            id="p"
            title="Page"
            layout={nil}
            breadcrumbs={nil}
            actions={nil}
            notice={nil}
            dismissed={nil}
            on_dismiss={nil}
            breadcrumb_label={nil}
            home={nil}
            home_label={nil}
            more_breadcrumbs_label={nil}
            more_actions_label={nil}
            dismiss_label={nil}
          >
            body
          </Layout.page_shell>
          <Layout.stack gap={nil}>x</Layout.stack>
        </Layout.app_shell>
        """
      end)

    assert html =~ ~s(aria-label="Navigation")
    assert html =~ ~s(aria-expanded="false")
    assert html =~ ~s(data-part="sidebar-collapse")
  end

  test "the shell and a strip page pass the structural ARIA conformance gate" do
    html =
      render(fn assigns ->
        ~H"""
        <Layout.app_shell id="app">
          <:brand>Acme</:brand>
          <:sidebar>
            <Layout.nav_item id="team" label="Team" navigate="/t">
              <:action label="Pin team" pressed={false} />
              <:subnav><Layout.nav_item label="People" navigate="/p" /></:subnav>
            </Layout.nav_item>
          </:sidebar>
          <Layout.page_shell
            id="page"
            layout="strip"
            title="Website"
            breadcrumbs={[%{label: "A", path: "/a"}, %{label: "B", path: "/b"}]}
          >
            body
          </Layout.page_shell>
        </Layout.app_shell>
        """
      end)

    # The menu hook names its menu and wires the trigger at runtime.
    assert ARIAConformance.audit(html, hook_owned: ["aria-label", "aria-expanded"]) == []
  end

  test "a dismissed notice stays away in every page layout" do
    for layout <- ~w(stacked strip bare), dismissed <- [false, true] do
      html =
        render(
          fn assigns ->
            ~H"""
            <Layout.page_shell
              id="p"
              layout={@layout}
              title="Website"
              notice={%{id: "n", tone: "info", title: "Saved today"}}
              dismissed={@dismissed}
              actions={[%{label: "Edit", path: "/e"}]}
            >
              body
            </Layout.page_shell>
            """
          end,
          %{layout: layout, dismissed: dismissed}
        )

      assert html =~ ~s(data-server-dismissed="#{dismissed}"),
             "#{layout}, dismissed: #{dismissed}"
    end
  end

  test "an expanded nav item says so, with a link of its own or without" do
    for path <- ["/t", nil], expanded <- [false, true] do
      doc =
        render(
          fn assigns ->
            ~H"""
            <Layout.nav_item id="team" label="Team" navigate={@path} open={@expanded} storage_key="k">
              <:subnav>People</:subnav>
            </Layout.nav_item>
            """
          end,
          %{path: path, expanded: expanded}
        )
        |> Floki.parse_fragment!()

      toggle = Floki.find(doc, ~s([data-part="nav-disclosure"]))
      assert Floki.attribute(toggle, "aria-expanded") == [to_string(expanded)]
      assert Floki.attribute(toggle, "data-default-expanded") == [to_string(expanded)]
      assert Floki.attribute(toggle, "data-expanded") != [] == expanded
    end
  end
end
