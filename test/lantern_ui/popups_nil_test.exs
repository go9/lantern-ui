defmodule LanternUI.PopupsNilTest do
  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest, only: [render_component: 2]
  alias LanternUI.Components.{AlertDialog, Dropdown, Modal, Popover, Sheet, Tooltip}

  # Callers pass `disabled={@x && ...}`, which can be nil. That is the same as leaving it out.
  for module <- [AlertDialog, Dropdown, Modal, Popover, Sheet, Tooltip],
      {name, %{attrs: attrs, slots: slots}} <- module.__components__(),
      %{required: false, type: type, name: attr} <- attrs,
      type != :global and attr != :id do
    test "#{name} with #{attr}={nil} is #{name} without #{attr}" do
      slots =
        for name <- unquote(for slot <- slots, slot.required, do: slot.name), into: %{} do
          {name, [%{__slot__: name, inner_block: fn _, _ -> "Text" end}]}
        end

      render = &render_component(fn a -> unquote(module).unquote(name)(a) end, &1)
      assigns = Map.put(slots, :id, "x")

      assert render.(Map.put(assigns, unquote(attr), nil)) ==
               render.(Map.delete(assigns, unquote(attr)))
    end
  end
end
