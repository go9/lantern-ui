# Support helpers

These functions are helpers around LanternUI components, not components
themselves. They are documented here to make the boundary explicit. Unless a
function is marked public below, hosts should use the component API instead of
calling the helper directly. Internal helpers have no compatibility promise.

## Form

### `LanternUI.Components.Form.translate_error/1`

```elixir
translate_error({message, options}) :: String.t()
translate_error(message) when is_binary(message) :: String.t()
```

This host-facing helper interpolates `%{key}` bindings in a changeset error
tuple and returns a message string. It performs only interpolation and is what
every control with a `field` uses by default. To translate with Gettext, name your
function once:

```elixir
config :lantern_ui, :translate_error, {MyAppWeb.CoreComponents, :translate_error}
```

The function is public and intended for form integration, but its
stability follows the component's current error contract rather than a separate
versioned API.

## Pagination

### LanternUI.Components.Pagination.window/3

```elixir
window(page, total, sibling_count) :: [pos_integer() | :gap]
```

This internal helper builds the page-number window used by `pagination/1`,
including `:gap` markers between non-adjacent pages. It is marked `@doc false`.
Hosts should provide `meta` and `patch_fn` to `pagination/1`; the window
algorithm is not a public compatibility surface.

