defmodule LanternUI.Deprecated do
  @moduledoc """
  Deprecation registry for overlapping LanternUI APIs.

  `deprecated/0` lists components that still render until their `removed_in`
  version (each call site also warns via `warn/3`). `confusables/0` lists names that
  never existed but models guess anyway, with the evidence that proves the
  confusion is real. Both feed `mix lantern.lint` hints and the generated
  `llms.txt`, so there is one source of truth for "use X instead of Y".
  """
  require Logger

  @doc """
  Emit a deprecation warning once per BEAM node per component name, or per `{component, attr}`.

  `removed_in` is the version the component goes away in.
  """
  def warn(component, replacement, removed_in \\ "1.0")
      when is_atom(component) and is_binary(replacement) and is_binary(removed_in) do
    once(
      component,
      "#{component}/1 is deprecated and will be removed in #{removed_in}; use #{replacement} instead"
    )
  end

  @doc """
  The same for attributes of a component that stays: warns when one of them is set.

      warn_attrs(:modal, assigns, aria_label: "aria-label")
  """
  def warn_attrs(component, assigns, replacements) do
    for {attr, replacement} <- replacements, assigns[attr] do
      once(
        {component, attr},
        "#{component}/1 #{attr} is deprecated and will be removed in 1.0; use #{replacement} instead"
      )
    end

    :ok
  end

  @doc false
  # For a renamed attr or value: one warning per `key` per node.
  def once(key, message) do
    unless :persistent_term.get({__MODULE__, key}, false) do
      :persistent_term.put({__MODULE__, key}, true)
      Logger.warning("LanternUI " <> message)
    end

    :ok
  end

  @doc false
  # Enum attrs are strings. An atom, the old form, still works until 1.0 and warns.
  def string(value, attr) when is_atom(value) and not is_nil(value) do
    once({attr, value}, "#{attr}={#{inspect(value)}} is deprecated; write #{attr}=\"#{value}\"")
    Atom.to_string(value)
  end

  def string(value, _attr), do: value

  @doc """
  Deprecated components: `%{component, replacement, since, removed_in, evidence}`.
  `since` is the first release that deprecated the component. `removed_in` is the
  planned removal version, or `nil` when no removal is scheduled.

  Every entry has a `@deprecated` annotation on the component itself and warns
  through `warn/3` at render time. Lint flags call sites. An entry is not removed
  before its `removed_in` version.
  """
  def deprecated do
    [
      %{
        component: :area_chart,
        replacement: ~s|<.time_series_chart type="area">|,
        since: "0.13",
        removed_in: "1.0",
        evidence: "drew the same chart with an engine, a tooltip and a color of its own"
      },
      %{
        component: :line_chart,
        replacement: "<.time_series_chart>",
        since: "0.13",
        removed_in: "1.0",
        evidence: "drew the same chart with an engine, a tooltip and a color of its own"
      },
      %{
        component: :menu,
        replacement: "<.dropdown>",
        since: "0.13",
        removed_in: "1.0",
        evidence: "the same button with a list as dropdown/1; it takes the same items"
      },
      %{
        component: :icon_button,
        replacement: ~s|<.button size="icon" label="...">|,
        since: "0.8.2",
        removed_in: "1.0",
        evidence: "eval tasks 01/05 steer models to icon_button; same chrome as button/1"
      },
      %{
        component: :segmented,
        replacement: ~s|<.tabs_list variant="segmented">|,
        since: "0.8.2",
        removed_in: "1.0",
        evidence: "eval tasks 01 + brief steer models to segmented; duplicate filter-chip API"
      },
      %{
        component: :progress_ring,
        replacement: ~s|<.progress shape="ring" ...>|,
        since: "0.8.2",
        removed_in: "1.0",
        evidence: ~s|duplicate of progress/1 shape="ring"; both in eval inventory|
      },
      %{
        component: :property_row,
        replacement: ~s|<.description_list layout="dense"> with <:item>|,
        since: "0.8.2",
        removed_in: "1.0",
        evidence:
          "eval task 03 steers models to property_row; same rows as dense description_list"
      },
      %{
        component: :page_heading,
        replacement: "title and actions of page_shell",
        since: "0.13",
        removed_in: "1.0",
        evidence: "repeats in the body the title that page_shell already shows"
      },
      %{
        component: :topology_svg,
        replacement:
          "<.flow_canvas> (edges take source and target, on_select sends id, a node's state goes in the :node slot)",
        since: "0.13",
        removed_in: "1.0",
        evidence: "fixed columns, raises on a backward edge; flow_canvas draws every graph"
      },
      %{
        component: :page_header,
        replacement: "<.page_shell>",
        since: "0.10",
        removed_in: "1.0",
        evidence:
          "shell contract 0.10: page_header draws a second visible title row under the breadcrumb; page_shell makes the breadcrumb the one title"
      }
    ]
  end

  @doc """
  Guessed-but-nonexistent names: `{guess, suggestion, evidence}`.

  The guesses come from the step-1 eval baseline (`eval/results/baseline-2026-10-03.md`
  run notes): models wrote these names from HexDocs alone, so the lint gives a
  precise "did you mean" instead of a compile error.
  """
  def confusables do
    [
      %{
        guess: "stat",
        suggestion: "<.stat_card> for one metric, <.stat_grid> for a group",
        evidence: "baseline 2026-10-03 run notes (stat→stat_card prompt fix)"
      },
      %{
        guess: "toast",
        suggestion: "<.toast_group> on the page + LanternUI.send_toast/3",
        evidence: "baseline 2026-10-03 run notes; eval tasks 02/05/08/09"
      }
    ]
  end
end
