# Theming

Components read colors from CSS variables with chained fallbacks:

| Purpose | Variable chain |
|---|---|
| accent | `--lantern-accent` → `--color-primary-500` → `#3b82f6` |
| text | `--lantern-fg` → `--foreground` → `#111827` |
| muted text | `--lantern-fg-muted` → `--foreground-softer` → `#6b7280` |
| surface (tooltip) | `--lantern-surface` → `--background-base` → `#ffffff` |

Three stylesheets ship in `priv/static`:

- **`lantern_ui.css` — component styles, always import it** when using any
  `lui-*` component (button, pickers, modal, dropdown, …). Charts don't need it.
- **`lantern_ui_theme.css` — the optional default theme** (tokens, light/dark,
  density modes).
- **`lantern_ui_tailwind.css` — lantern's tokens as Tailwind 4 utilities**
  (`bg-base`, `text-foreground-soft`, `border-danger`, `rounded-base`, …). It
  brings the theme along; import it right after `tailwindcss`.
  `lantern_ui_compat.css` is its deprecated old name.

Pick per host:

- **Standalone / public?** Import both:

  ```css
  /* assets/css/app.css */
  @import "../../deps/lantern_ui/priv/static/lantern_ui_theme.css";
  @import "../../deps/lantern_ui/priv/static/lantern_ui.css";
  ```

- **Using a system with its own design tokens?** Import only the
  component styles and bridge `--lantern-*` onto your tokens (full example in
  the `lantern_ui.css` header). Charts need neither — they inherit through
  their built-in fallbacks.
- **Recolor** by setting any `--lantern-*` variable yourself.

**Compact type + grey roles.** Dense chrome uses `text-meta` (11px),
`text-caption` (12px), and `text-mono-meta` instead of `text-[11px]`. The four
grey roles are `text-foreground`, `text-foreground-soft`,
`text-foreground-softest`, and `text-muted-foreground`.
`text-foreground-softer` is a deprecated alias of `-soft`. Full table and the
consumer lint (`mix lantern.lint`) are in [scale.md](scale.md).
