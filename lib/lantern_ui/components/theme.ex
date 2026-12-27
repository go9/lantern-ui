defmodule LanternUI.Components.Theme do
  @moduledoc """
  Runtime theming — persisted `--lantern-*` token overrides.

  Render `theme/1` once, in a layout your LiveViews render (hooks do not run in the
  root layout). The `LanternTheme` hook loads the overrides kept in localStorage and
  applies them as a stylesheet, so a chosen theme survives reloads.

  Change the theme from the client:

      window.dispatchEvent(new CustomEvent("lantern:set-theme", {detail: {
        light: {accent: "oklch(0.637 0.192 38)"},
        dark:  {accent: "oklch(0.72 0.15 250)"},
        radius: "0.75rem",
        density: "comfortable"
      }}))

  or from the server: `LanternUI.set_theme(socket, %{...})` /
  `LanternUI.reset_theme(socket)`. Keys in `light`/`dark` become
  `--lantern-<key>` custom properties scoped to the matching theme (class or
  system); `radius` maps to `--lantern-radius`; `density` sets
  `data-lantern-density` on `<html>`. A `nil`/empty detail resets.

  Built-in presets (opt-in, never default): `preset="shadcn"` sets
  `data-lantern-theme="shadcn"` on `<html>`, swapping lantern's tokens onto
  shadcn's neutral vocabulary (light + dark) with shadcn proportions
  (see `priv/static/lantern_ui_theme.css`). `preset="shadcn-app"` adds the dense
  app overlay on top (`data-lantern-preset="app"`, import `lantern_ui_preset_app.css`: Inter/Space Grotesk, warm
  accent, 13.5px table rows, 224px sidebar, 42px bar; see `docs/shadcn-preset.md`).
  `preset="beautiful"`: import `lantern_ui_preset_beautiful.css` after `lantern_ui_agent.css`.
  `preset="ember"`: soft grey ground, round light panels and one orange pill for the next step. Import
  `lantern_ui_preset_ember.css` after the other files, and put the Archivo font on the page.
  Or set the attributes by hand on `<html>` or any subtree — no hook needed.
  """
  use Phoenix.Component

  alias LanternUI.Shared

  @doc """
  An invisible element that applies the theme. Render it once.

      <.theme />

      <.theme preset="shadcn" />
  """
  attr(:id, :string, default: nil, doc: "Element id. A unique id is generated when omitted.")

  attr(:storage_key, :string,
    default: "lui-theme",
    doc: "localStorage key for persisted token overrides."
  )

  attr(:preset, :string,
    default: nil,
    values: ["shadcn", "shadcn-app", "beautiful", "ember", nil],
    doc: "Built-in theme preset. Sets data-lantern-theme on <html> via the hook."
  )

  def theme(assigns) do
    assigns = Shared.put_id(assigns, assigns.id, "theme")

    ~H"""
    <span
      id={@id}
      phx-hook="LanternTheme"
      data-storage-key={@storage_key}
      data-preset={@preset}
      hidden
    ></span>
    """
  end
end
