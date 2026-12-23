defmodule LanternUI.Components806Test do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  alias LanternUI.Components.Breadcrumb
  alias LanternUI.Components.Checkbox
  alias LanternUI.Components.EmptyState

  defp render(fun, assigns \\ %{}) do
    fun.(Map.put(assigns, :__changed__, nil)) |> rendered_to_string()
  end

  describe "checkbox/1" do
    test "renders checkbox + hidden unchecked input + label" do
      html =
        render(fn assigns ->
          ~H"""
          <Checkbox.checkbox id="c" name="notify" checked label="Email me" description="Daily max." />
          """
        end)

      assert html =~ ~s(type="checkbox")
      assert html =~ ~s(type="hidden" name="notify" value="false")
      assert html =~ ~s(checked)
      assert html =~ "Email me"
      assert html =~ "Daily max."
    end

    test "FormField clause derives id/name and checked from the value" do
      form = Phoenix.Component.to_form(%{"accept" => "true"}, as: :thing)

      html =
        render(
          fn assigns ->
            ~H"""
            <Checkbox.checkbox field={@form[:accept]} label="Accept" />
            """
          end,
          %{form: form}
        )

      assert html =~ ~s(name="thing[accept]")
      assert html =~ ~s(id="thing_accept")
      assert html =~ "checked"
    end

    test "custom checked/unchecked values submit correctly" do
      html =
        render(fn assigns ->
          ~H"""
          <Checkbox.checkbox name="state" value="on" checked_value="on" unchecked_value="off" />
          """
        end)

      assert html =~ ~s(type="hidden" name="state" value="off")
      assert html =~ ~s(value="on")
      assert html =~ "checked"
    end

    test "errors render with aria wiring" do
      html =
        render(fn assigns ->
          ~H"""
          <Checkbox.checkbox id="c" name="x" errors={["must be accepted"]} label="Terms" />
          """
        end)

      assert html =~ "must be accepted"
      assert html =~ ~s(aria-invalid="true")
    end
  end

  describe "breadcrumb/1" do
    test "renders links, buttons, current, and separators" do
      html =
        render(fn assigns ->
          ~H"""
          <Breadcrumb.breadcrumb>
            <:item navigate="/b">bucket</:item>
            <:item phx-click="navigate" phx-value-prefix="a/">a</:item>
            <:item current>2026</:item>
          </Breadcrumb.breadcrumb>
          """
        end)

      assert html =~ ~s(aria-label="Breadcrumb")
      assert html =~ ~s(href="/b")
      assert html =~ ~s(phx-click="navigate")
      assert html =~ ~s(phx-value-prefix="a/")
      assert html =~ ~s(aria-current="page")
      assert html =~ "lui-breadcrumb-sep"
    end

    test "items list API renders links and marks the last segment current" do
      html =
        render(fn assigns ->
          ~H"""
          <Breadcrumb.breadcrumb items={[
            %{label: "Acme", path: "/o/acme"},
            %{label: "Apps", path: nil}
          ]} />
          """
        end)

      assert html =~ ~s(href="/o/acme")
      assert html =~ "Acme"
      assert html =~ "Apps"
      assert html =~ ~s(aria-current="page")
      assert html =~ "lui-breadcrumb-sep"
    end

    test "home renders a leading home-icon crumb before items" do
      html =
        render(fn assigns ->
          ~H"""
          <Breadcrumb.breadcrumb home="/" items={[%{label: "Tickets", path: nil}]} />
          """
        end)

      assert html =~ "lui-breadcrumb-home"
      assert html =~ ~s(aria-label="Home")
      assert html =~ ~s(href="/")
      assert html =~ "Tickets"
      assert html =~ "lui-breadcrumb-chevron"
    end
  end

  describe "empty_state/1" do
    test "renders icon, title, description, actions" do
      html =
        render(fn assigns ->
          ~H"""
          <EmptyState.empty_state icon="folder-open" title="No objects">
            Drop files anywhere.
            <:actions><button>Upload</button></:actions>
          </EmptyState.empty_state>
          """
        end)

      assert html =~ "lui-empty-icon"
      assert html =~ "No objects"
      assert html =~ "Drop files anywhere."
      assert html =~ "Upload"
    end
  end

  describe "use LanternUI registry" do
    test "new component groups are importable" do
      keys = Map.keys(LanternUI.__components__())

      for k <- [:checkbox, :modal, :dropdown, :breadcrumb, :empty_state, :tooltip, :toast] do
        assert k in keys
      end
    end
  end
end
