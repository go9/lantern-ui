defmodule LanternUI.LoadingTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  alias LanternUI.Components.Loading

  defp render(fun, assigns \\ %{}) do
    fun.(Map.put(assigns, :__changed__, nil)) |> rendered_to_string()
  end

  describe "loading/1" do
    test "defaults to ring variant with role status and sr-only label" do
      html =
        render(fn assigns ->
          ~H"""
          <Loading.loading />
          """
        end)

      assert html =~ ~s(class="lui-loading")
      assert html =~ ~s(data-variant="ring")
      assert html =~ ~s(data-size="md")
      assert html =~ ~s(role="status")
      assert html =~ ~s(<span class="lui-sr-only">Loading</span>)
      refute html =~ "aria-label"
      assert html =~ "lui-loading-ring"
    end

    test "dots, and the three former dots values, draw dots" do
      for variant <- ~w(dots dots-bounce dots-fade dots-scale) do
        html =
          render(
            fn assigns ->
              ~H"""
              <Loading.loading variant={@variant} />
              """
            end,
            %{variant: variant}
          )

        assert html =~ ~s(data-variant="#{variant}")
        assert html =~ ~s(role="status")
        assert html =~ "lui-loading-dot"
        refute html =~ "lui-loading-ring"
        assert html =~ "lui-sr-only"
      end
    end

    test "size sets data-size and custom label" do
      html =
        render(fn assigns ->
          ~H"""
          <Loading.loading size="xl" label="Saving" />
          """
        end)

      assert html =~ ~s(data-size="xl")
      assert html =~ ~s(<span class="lui-sr-only">Saving</span>)
    end
  end
end
