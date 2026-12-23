defmodule LanternUI.Shared do
  @moduledoc false

  alias Phoenix.Component
  alias Phoenix.HTML.FormField
  alias Phoenix.LiveView.JS

  # Zag writes these after mount, so a patch must not put the stale server copy
  # back. Deliberately not listed: form state (`value`, `selected`),
  # `aria-describedby` (server-owned errors) and `data-value` (server-owned).
  @part_attrs ~w(
    data-state data-orientation dir id data-disabled data-readonly
    data-invalid data-required data-open data-focus data-focus-visible
    data-active data-hover data-placement data-highlighted
    aria-expanded aria-controls aria-haspopup aria-labelledby aria-label
    aria-modal aria-selected aria-checked aria-disabled aria-multiselectable
    aria-valuemin aria-valuemax aria-valuenow aria-valuetext
    disabled hidden role tabindex style
  )

  @doc """
  `phx-mounted` for a Zag hook root: shields the parts inside that component.
  The root itself stays the server's: its `data-*` attributes are how the hook
  hears about a new controlled value.
  """
  def ignore_zag_attrs(scope, attrs \\ @part_attrs) do
    JS.ignore_attributes(attrs, to: {:inner, ~s|[data-scope="#{scope}"]:not([data-zag])|})
  end

  @doc """
  The same for a popup: only what a patch would break before the hook runs again.
  The hook puts the rest back, and the server keeps `disabled`.
  """
  def ignore_popup_attrs(scope), do: ignore_zag_attrs(scope, ~w(hidden style tabindex))

  @doc """
  Assigns the caller's id, or a generated one. The generated id is not marked as
  changed, so LiveView sends it once and later patches keep the element.
  """
  def put_id(assigns, key \\ :id, given, prefix)

  def put_id(assigns, key, nil, prefix),
    do: Map.put(assigns, key, "lui-#{prefix}-#{System.unique_integer([:positive])}")

  def put_id(assigns, key, given, _prefix), do: Component.assign(assigns, key, given)

  @doc "Puts the default of each attribute where the caller passed `nil`."
  def put_defaults(assigns, module, component) do
    for %{name: name, opts: opts} <- module.__components__()[component].attrs,
        is_nil(assigns[name]),
        default = opts[:default],
        reduce: assigns do
      assigns -> Map.put(assigns, name, default)
    end
  end

  @doc "Unwraps a form field into `id`, `name`, `value` and translated `errors`."
  def assign_field(%{field: %FormField{} = field} = assigns) do
    errors = if Component.used_input?(field), do: field.errors, else: []

    Component.assign(assigns,
      field: nil,
      id: assigns.id || field.id,
      name: assigns.name || field.name,
      value: assigns.value || field.value,
      errors: Enum.map(errors, &LanternUI.Components.Form.translate_error/1)
    )
  end
end
