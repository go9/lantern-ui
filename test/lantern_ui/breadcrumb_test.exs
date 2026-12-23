defmodule LanternUI.BreadcrumbTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  alias LanternUI.ARIAConformance
  alias LanternUI.Components.Breadcrumb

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

  test "an earlier slot item marked current is not a link" do
    html =
      render(fn assigns ->
        ~H"""
        <Breadcrumb.breadcrumb>
          <:item current navigate="/a">Here</:item>
          <:item>After</:item>
        </Breadcrumb.breadcrumb>
        """
      end)

    assert html |> Floki.parse_fragment!() |> Floki.find("a") == []
  end

  test "passes the structural ARIA conformance gate" do
    html = render(&trail/1, %{items: [%{label: "Acme", path: "/o/acme"}, %{label: "Apps"}]})
    assert ARIAConformance.audit(html) == []
  end
end
