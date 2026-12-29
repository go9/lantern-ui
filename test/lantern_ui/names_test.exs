defmodule LanternUI.NamesTest do
  use ExUnit.Case, async: true

  # The names and what they mean are in AGENTS.md.
  @hints ~w(setting setting_row settings_section stat_card stat_grid)a
  @one_control_each ~w(chat_item nav_item prompt_bar selection_actions)a

  test "no component brings an old name back" do
    {:ok, modules} = :application.get_key(:lantern_ui, :modules)

    found =
      for module <- modules,
          Code.ensure_loaded?(module) and function_exported?(module, :__components__, 0),
          {component, %{kind: :def} = parts} <- module.__components__(),
          name <- names(parts),
          old?(component, name),
          do: {component, name}

    assert found == []
  end

  defp names(%{attrs: attrs, slots: slots}) do
    for(slot <- slots, slot.name == :action, do: :"<:action>") ++
      for(attr <- attrs ++ Enum.flat_map(slots, & &1.attrs), do: attr.name)
  end

  defp old?(component, :"<:action>"), do: component not in @one_control_each
  defp old?(component, :hint), do: component not in @hints
  # The rail stays, and the whole window: neither is about open or closed.
  defp old?(component, :collapsed), do: component != :app_shell
  defp old?(component, :expanded), do: component != :data_table
  # How `type="money"` is posted.
  defp old?(component, :submit), do: component != :input

  defp old?(_component, name),
    do:
      name in ~w(subtitle help folded expanded_ids empty_message empty_text search_no_results_text)a
end
