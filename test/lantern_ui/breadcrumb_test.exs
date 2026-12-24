defmodule LanternUI.BreadcrumbTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, except: [render: 1]

  alias LanternUI.ARIAConformance
  alias LanternUI.Components.Breadcrumb

  @endpoint LanternUI.TestEndpoint

  defmodule Live do
    use Phoenix.LiveView

    def mount(_params, _session, socket), do: {:ok, assign(socket, project: "Shop")}
    def handle_event("switch", _params, socket), do: {:noreply, assign(socket, project: "Site")}

    def render(assigns) do
      ~H"""
      <LanternUI.Components.Breadcrumb.breadcrumb id="trail">
        <:item name="project" navigate="/acme/shop">{@project}</:item>
        <:item :for={i <- 1..3} navigate={"/#{i}"}>{@project} {i}</:item>
        <:item>{@project} page</:item>
        <:menu for="project" label={"Switch project: #{@project}"}>Not {@project}</:menu>
      </LanternUI.Components.Breadcrumb.breadcrumb>
      <button phx-click="switch">Switch</button>
      """
    end
  end

  defp trail(assigns) do
    ~H"""
    <Breadcrumb.breadcrumb home="/" items={@items} />
    """
  end

  defp render(fun, assigns \\ %{}),
    do: fun.(Map.put(assigns, :__changed__, nil)) |> rendered_to_string()

  defp doc(items), do: render(&trail/1, %{items: items}) |> Floki.parse_fragment!()

  test "only the last step is the current page, with or without a path" do
    doc =
      doc([
        %{label: "Acme", path: "/o/acme"},
        %{label: "Settings", path: nil},
        %{"label" => "Billing", "path" => "/o/acme/billing"}
      ])

    assert Floki.find(doc, "[aria-current=page]") |> Floki.text() |> String.trim() == "Billing"
    assert Floki.attribute(doc, "a.lui-breadcrumb-link", "href") == ["/o/acme"]
    # A step with no page of its own is quiet text, not a second title.
    assert doc |> Floki.find("span.lui-breadcrumb-link") |> Floki.text() =~ "Settings"
    assert length(Floki.find(doc, ".lui-breadcrumb-current")) == 1
  end

  test "optional attributes accept nil" do
    html =
      render(fn assigns ->
        ~H"""
        <Breadcrumb.breadcrumb
          class={nil}
          items={nil}
          home="/"
          home_label={nil}
          home_title={nil}
          separator={nil}
          aria_label={nil}
        />
        """
      end)

    assert html =~ ~s(aria-label="Breadcrumb")
    assert html =~ ~s(aria-label="Home")
  end

  test "an earlier step marked current is the only current page" do
    doc =
      render(fn assigns ->
        ~H"""
        <Breadcrumb.breadcrumb>
          <:item current navigate="/a">One</:item>
          <:item>Two</:item>
        </Breadcrumb.breadcrumb>
        """
      end)
      |> Floki.parse_fragment!()

    assert doc |> Floki.find("[aria-current=page]") |> Floki.text() |> String.trim() == "One"
    # No target and no event: words, not a button that does nothing.
    assert Floki.find(doc, "button, a") == []
  end

  test "of more than four steps, the middle ones are in the menu, links and events included" do
    items = for i <- 1..6, do: %{label: "Step #{i}", path: "/#{i}"}
    doc = doc(items)

    assert Floki.attribute(doc, "li > a.lui-breadcrumb-link", "href") == ["/1", "/5"]
    assert Floki.attribute(doc, "[role=menuitem]", "href") == ["/2", "/3", "/4"]

    assert Floki.attribute(doc, "button.lui-breadcrumb-link", "aria-label") == [
             "More breadcrumbs"
           ]

    assert Floki.find(doc(Enum.take(items, 4)), "[role=menuitem]") == []

    doc =
      render(fn assigns ->
        ~H"""
        <Breadcrumb.breadcrumb>
          <:item :for={i <- 1..5} phx-click="open" phx-value-prefix={"p#{i}"}>{i}</:item>
        </Breadcrumb.breadcrumb>
        """
      end)
      |> Floki.parse_fragment!()

    assert Floki.attribute(doc, "[role=menuitem]", "phx-value-prefix") == ["p2", "p3"]
    assert Floki.attribute(doc, "[role=menuitem]", "disabled") == []

    # In the menu too, a step without a target is off, and the current one says so.
    doc =
      render(fn assigns ->
        ~H"""
        <Breadcrumb.breadcrumb>
          <:item navigate="/1">1</:item>
          <:item current>2</:item>
          <:item :for={i <- 3..5} navigate={"/#{i}"}>{i}</:item>
        </Breadcrumb.breadcrumb>
        """
      end)
      |> Floki.parse_fragment!()

    assert [_] = Floki.find(doc, "[role=menuitem][aria-current=page][disabled]")
  end

  test "a menu for a name that no step has raises" do
    assigns = %{}

    assert_raise ArgumentError, ~r/no step has the name "team"/, fn ->
      rendered_to_string(~H"""
      <Breadcrumb.breadcrumb id="trail">
        <:item name="org" navigate="/acme">Acme</:item>
        <:menu for="team" label="Switch team">Every team</:menu>
      </Breadcrumb.breadcrumb>
      """)
    end
  end

  test "a step with a menu has a named button beside it, and stays outside the \"…\"" do
    trail = fn assigns ->
      ~H"""
      <Breadcrumb.breadcrumb id="trail">
        <:item name="org" navigate="/acme">Acme</:item>
        <:item name="project" navigate="/acme/shop">Shop</:item>
        <:item :for={i <- @between} navigate={"/#{i}"}>{i}</:item>
        <:item name="page">Here</:item>
        <:menu for="org" label="Switch organization: Acme" class="wide">Every organization</:menu>
        <:menu for="project" label="Switch project: Shop">Every project</:menu>
        <:menu for="page" label="Switch page: Here">Every page</:menu>
      </Breadcrumb.breadcrumb>
      """
    end

    assert ARIAConformance.audit(render(trail, %{between: []})) == []

    # A step in front of it does not send it to the "…" either.
    doc =
      render(fn assigns ->
        ~H"""
        <Breadcrumb.breadcrumb id="trail">
          <:item :for={i <- 1..5} name={"s#{i}"} navigate={"/#{i}"}>{i}</:item>
          <:item>Here</:item>
          <:menu for="s3" label="Switch step 3">Every step</:menu>
        </Breadcrumb.breadcrumb>
        """
      end)
      |> Floki.parse_fragment!()

    assert Floki.attribute(doc, "li > a.lui-breadcrumb-link", "href") == ["/1", "/2", "/3", "/5"]
    assert Floki.attribute(doc, "[role=menuitem]", "href") == ["/4"]
    doc = trail |> render(%{between: [1, 2, 3]}) |> Floki.parse_fragment!()

    assert Floki.attribute(doc, "button.lui-breadcrumb-switch", "aria-label") ==
             ["Switch organization: Acme", "Switch project: Shop", "Switch page: Here"]

    # The step stays a link of its own, and the menu is not inside it.
    assert Floki.attribute(doc, "li > a.lui-breadcrumb-link", "href") ==
             ["/acme", "/acme/shop", "/3"]

    assert doc |> Floki.find("#trail-org .lui-popover-panel.wide") |> Floki.text() =~
             "Every organization"

    # The last step is still the page, with a menu or not.
    assert doc |> Floki.find("[aria-current=page]") |> Floki.text() |> String.trim() == "Here"
    assert Floki.attribute(doc, "[role=menuitem]", "href") == ["/1", "/2"]
  end

  test "a new name on the server reaches the step, its menu, the \"…\" and the page" do
    {:ok, view, html} = live_isolated(Phoenix.ConnTest.build_conn(), Live)
    assert html =~ "Not Shop"

    html = view |> element("button", ~r/^Switch$/) |> render_click()
    refute html =~ "Shop"
    assert html =~ "Not Site"
    assert html =~ "Site page"
  end

  test "passes the structural ARIA conformance gate" do
    html = render(&trail/1, %{items: [%{label: "Acme", path: "/o/acme"}, %{label: "Apps"}]})
    assert ARIAConformance.audit(html) == []
  end
end
