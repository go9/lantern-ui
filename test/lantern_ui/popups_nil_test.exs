defmodule LanternUI.PopupsNilTest do
  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest, only: [render_component: 2]
  alias LanternUI.Components.{AlertDialog, Dropdown, Modal, Popover, Sheet, Tooltip}

  # Callers pass `disabled={@x && ...}`, which can be nil. The types do not stop that.
  for module <- [AlertDialog, Dropdown, Modal, Popover, Sheet, Tooltip],
      {name, %{attrs: attrs, slots: slots}} <- module.__components__(),
      %{required: false, type: type, name: attr} <- attrs,
      type != :global do
    test "#{name} renders with #{attr}={nil}" do
      slots =
        for name <- unquote(for slot <- slots, slot.required, do: slot.name), into: %{} do
          {name, [%{__slot__: name, inner_block: fn _, _ -> "Text" end}]}
        end

      assigns = slots |> Map.put(:id, "x") |> Map.put(unquote(attr), nil)
      assert render_component(&(unquote(module).unquote(name) / 1), assigns) =~ "<"
    end
  end
end
