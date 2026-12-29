# Theming

Every color, size and font comes from a CSS variable. Set the ones you want to change on `:root`,
or on any element for that part of the page.

Three stylesheets ship in `priv/static`, built without comments from `assets/css`:

- **`lantern_ui.css`**: the components. Always import it. Charts alone do not need it.
- **`lantern_ui_theme.css`**: the default theme, light and dark, with its density modes.
- **`lantern_ui_tailwind.css`**: the tokens as Tailwind 4 utilities (`bg-base`, `text-foreground-soft`,
  `border-danger`, `rounded-base`, …). It brings the theme along; import it right after
  `tailwindcss`. `lantern_ui_compat.css` is its deprecated old name.

## Without your own tokens

```css
/* assets/css/app.css */
@import "tailwindcss";
@import "../../deps/lantern_ui/priv/static/lantern_ui_tailwind.css";
@import "../../deps/lantern_ui/priv/static/lantern_ui.css";
```

Without Tailwind, import `lantern_ui_theme.css` in place of the first two.

With Tailwind 3, import `lantern_ui_theme.css` in place of the second, and add
`safelist: [{ pattern: /^lui-/ }]` to `tailwind.config.js`. Without that line Tailwind 3 drops the
styles of all classes that it does not find in your own files.

## Your CSS wins

Lantern's rules are in the layer `components`, so a Tailwind class on a component wins, and so does
each rule of yours that is in no layer, also a broad one such as `button { padding: 0 }`. Put a reset
in the layer `base`: `@import "./reset.css" layer(base);`. Tokens are in no layer.

The theme reads these variables of your app first, if they exist:

| Lantern | Your variable |
|---|---|
| `--lantern-fg` | `--foreground` |
| `--lantern-fg-muted` | `--foreground-soft` |
| `--lantern-fg-subtle` | `--foreground-softest`, `--foreground-softer` |
| `--lantern-surface` | `--background-base` |
| `--lantern-surface-raised` | `--surface` |
| `--lantern-surface-sunken`, `--lantern-surface-hover` | `--background-accent` |
| `--lantern-border` | `--border-base` |
| `--lantern-primary`, `--lantern-accent` | `--primary` |
| `--lantern-primary-fg`, `--lantern-accent-fg` | `--foreground-primary` |
| `--lantern-accent-soft` | `--primary-soft` |
| `--lantern-danger`, `-success`, `-warning`, `-info` | `--danger`, `--success`, `--warning`, `--info` |

Lantern's own text colors reach 4.5:1 on its surfaces. Yours are yours to check.

## With your own tokens

Leave the theme out and point Lantern's variables at yours:

```css
@import "../../deps/lantern_ui/priv/static/lantern_ui.css";

:root {
  --lantern-fg: var(--foreground);
  --lantern-fg-muted: var(--foreground-softer);
  --lantern-surface: var(--background-base);
  --lantern-surface-raised: var(--card, var(--background-base));
  --lantern-surface-sunken: var(--background-accent);
  --lantern-surface-hover: var(--background-accent);
  --lantern-border: var(--border-base);
  --lantern-primary: var(--foreground);
  --lantern-primary-fg: var(--background-base);
  --lantern-accent: var(--primary);
  --lantern-ring: var(--primary);
  --lantern-danger: var(--danger);
  --lantern-success: var(--success);
  --lantern-warning: var(--warning);
}
```

## Presets

`data-lantern-theme` on `<html>`, or on any element, picks a whole look: `shadcn`, `beautiful` or `ember`.
For `beautiful`, import `lantern_ui_preset_beautiful.css` after `lantern_ui_agent.css`. It looks best
with the Inter font on the page.

`ember` has one warm button per page, the one for the next step. What is chosen or switched on is dark,
and white in the dark. Panels are white on grey, with round corners. To use it:

1. Import its file after Lantern's others:

   ```css
   @import "lantern_ui/priv/static/lantern_ui_theme.css";
   @import "lantern_ui/priv/static/lantern_ui.css";
   @import "lantern_ui/priv/static/lantern_ui_agent.css"; /* only with LanternUI.Agent */
   @import "lantern_ui/priv/static/lantern_ui_preset_ember.css";
   ```

2. Put `data-lantern-theme="ember"` on `<html>`. The class `dark` there makes it dark, as in every preset.
3. It asks for the font Archivo, which your app supplies with `@font-face`. Without it, the font of the
   system shows.

## The look of the components

These change the look beyond colors and sizes. None is set by default: each place then keeps the
value in the second column. `assets/agent/beautiful.css` sets them all.

| Variable | Without it | What it changes |
|---|---|---|
| `--lui-button-radius` | `--lui-control-radius` | Buttons with text. `999px` makes pills; icon buttons keep their corners |
| `--lui-button-shadow` | `--lantern-shadow` | The shadow of a solid button |
| `--lui-press` | `none` | The `scale` of a button while it is pressed |
| `--lui-control-border` | `--lantern-border` | The edge of fields, selects and outline buttons |
| `--lui-field-bg` | `--lantern-surface` | The inside of a field |
| `--lui-panel-border-width` | `1px` | The border of cards, menus, dialogs, tooltips and toasts. With `0px` the edge can be part of the shadow |
| `--lui-card-shadow` | `none` | The shadow of cards and other panels on the page |
| `--lui-dialog-shadow`, `--lui-dialog-radius` | `--lantern-shadow-md`, `--lantern-radius-lg` | Dialogs |
| `--lui-menu-radius` | `--lantern-radius-md` | Menus and popovers |
| `--lui-tooltip-bg`, `--lui-tooltip-fg` | the surface and text colors | Tooltips |
| `--lui-hover` | `--lantern-surface-sunken` | Buttons, menu items and commands under the pointer |
| `--lui-sidebar-bg` | `--lantern-surface` | The sidebar of `app_shell` |
| `--lui-strip-bg` | `--lantern-surface-sunken` | Of two bars, the one that is a strip |
| `--lui-nav-fg`, `--lui-nav-weight` | `--lantern-fg-muted`, `500` | The text of navigation items |
| `--lui-nav-fill` | an accent tint, grey on hover | Behind the active and the hovered navigation item |
| `--lui-nav-mark` | the accent | The bar at the active item, and behind counts |
| `--lui-success-fill`, `--lui-warning-fill`, `--lui-danger-fill` | the color itself | Progress and status dots, where a brighter color than for words is good |
| `--lui-weight-strong` | 550 to 700 | Titles, labels and other strong text |
| `--lui-label-case`, `--lui-label-tracking` | `uppercase`, with wide letters | Small labels above groups and columns |

`--lui-waiting` and `--lui-working` are the colors of `status_glyph` for what waits for a person and
for what runs. Without them they are `--lantern-warning` and `--lantern-fg`.

## Small text and greys

Dense chrome uses `text-meta` (11px), `text-caption` (12px) and `text-mono-meta` instead of
`text-[11px]`. The four greys are `text-foreground`, `text-foreground-soft`,
`text-foreground-softest` and `text-muted-foreground`; `text-foreground-softer` is a deprecated
alias of `-soft`. The full table and the consumer lint (`mix lantern.lint`) are in
[scale.md](scale.md).
