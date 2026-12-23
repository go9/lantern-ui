defmodule LanternUI.BasicsNilTest do
  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest, only: [render_component: 2]

  # Callers pass `attr={@x && ...}`, which can be nil. The types do not stop that.
  @modules [
    Badge,
    Icon,
    Alert,
    Separator,
    Card,
    Stat,
    Avatar,
    Skeleton,
    Loading,
    EmptyState,
    DescriptionList,
    Kbd
  ]

  @slot [%{__slot__: :inner_block, label: "Label", inner_block: &__MODULE__.body/2}]
  @required %{name: "trash", label: "Label", value: "Value", title: "Title"}

  def body(_, _), do: "Body"

  for short <- @modules,
      module = Module.concat(LanternUI.Components, short),
      {name, %{attrs: attrs, slots: slots}} <- module.__components__(),
      %{required: false, type: type, name: attr} <- attrs,
      type != :global do
    test "#{short}.#{name} renders with #{attr}={nil}" do
      required =
        for %{required: true, name: name} <- unquote(Macro.escape(attrs)), into: %{} do
          {name, Map.fetch!(@required, name)}
        end

      slots =
        for %{name: slot} <- unquote(Macro.escape(slots)), into: %{}, do: {slot, @slot}

      assigns = required |> Map.merge(slots) |> Map.put(unquote(attr), nil)

      assert render_component(&(unquote(module).unquote(name) / 1), assigns) =~ "<"
    end
  end
end
