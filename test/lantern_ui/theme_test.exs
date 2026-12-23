defmodule LanternUI.ThemeTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  alias LanternUI.Components.Theme

  defp render(fun), do: fun.(%{__changed__: nil}) |> rendered_to_string()

  defp ids(html), do: html |> Floki.parse_fragment!() |> Floki.attribute("span", "id")

  test "two themes without an id get different ids" do
    html =
      render(fn assigns ->
        ~H"""
        <Theme.theme />
        <Theme.theme />
        """
      end)

    assert [a, b] = ids(html)
    assert a != b
  end

  test "the hook gets the storage key and preset it was given" do
    html =
      render(fn assigns ->
        ~H|<Theme.theme id="t" storage_key="acme" preset="shadcn" />|
      end)

    assert ids(html) == ["t"]
    assert html =~ ~s(data-storage-key="acme")
    assert html =~ ~s(data-preset="shadcn")
    assert html =~ ~s(phx-hook="LanternTheme")
  end

  test "optional attributes accept nil" do
    html =
      render(fn assigns ->
        ~H|<Theme.theme id={nil} storage_key={nil} preset={nil} />|
      end)

    # The hook falls back to its own key.
    refute html =~ "data-storage-key"
    refute html =~ "data-preset"
  end
end
