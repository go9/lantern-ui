defmodule LanternUI.Shared do
  @moduledoc false

  use Phoenix.Component

  alias LanternUI.Components.Form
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
  def ignore_zag_attrs(scope) do
    JS.ignore_attributes(@part_attrs, to: {:inner, ~s|[data-scope="#{scope}"]:not([data-zag])|})
  end

  @doc """
  Assigns the caller's id, or a generated one. The generated id is not marked as
  changed, so LiveView sends it once and later patches keep the element.
  """
  def put_id(assigns, key \\ :id, given, prefix)

  def put_id(assigns, key, nil, prefix),
    do: Map.put(assigns, key, "lui-#{prefix}-#{System.unique_integer([:positive])}")

  def put_id(assigns, key, given, _prefix), do: Component.assign(assigns, key, given)

  @doc """
  Unwraps a form field into `id`, `name`, `value` and `errors`. Errors show once the field was
  used, translated by the app's `config :lantern_ui, :translate_error, {Module, :function}`.
  """
  def assign_field(%{field: %FormField{} = field} = assigns) do
    errors = if Component.used_input?(field), do: field.errors, else: []

    {module, function} =
      Application.get_env(
        :lantern_ui,
        :translate_error,
        {LanternUI.Components.Form, :translate_error}
      )

    Component.assign(assigns,
      field: nil,
      id: assigns.id || field.id,
      name: assigns.name || field.name,
      value: if(is_nil(assigns.value), do: field.value, else: assigns.value),
      errors: Enum.map(errors, &apply(module, function, [&1]))
    )
  end

  @doc "Makes `errors={nil}` an empty list and assigns `invalid?`."
  def assign_errors(assigns) do
    errors = assigns.errors || []
    Component.assign(assigns, errors: errors, invalid?: errors != [])
  end

  @doc "`checked` when given, else whether `value` is the `checked_value`."
  def checked?(nil, nil, _checked_value), do: false
  def checked?(nil, value, checked_value), do: to_string(value) == to_string(checked_value)
  def checked?(checked, _value, _checked_value), do: checked

  @doc "The id of the error at `index`: `<id>-error`, then `<id>-error-2`."
  def error_id(nil, _index), do: nil
  def error_id(id, 0), do: "#{id}-error"
  def error_id(id, index), do: "#{id}-error-#{index + 1}"

  # Here and not in `Form`: `use LanternUI` imports every public function there, and an app
  # may well have a `footer` or `field_footer` of its own.
  @doc "Under a control: the errors, or else the help line. `describedby/5` names them."
  def field_footer(assigns) do
    ~H"""
    <p :if={@help_text && @errors == []} id={@id && "#{@id}-help"} class="lui-help">{@help_text}</p>
    <Form.error :for={{message, index} <- Enum.with_index(@errors)} id={error_id(@id, index)}>
      {message}
    </Form.error>
    """
  end

  @doc """
  Spread on a control: ties its description, help and errors to it. Without an id of its own a
  control names no ids, because a generated one changes when the text does; the text itself goes
  in `aria-description` then.
  """
  def described(nil, errors, description, help, rest) do
    lines = if errors == [], do: [help], else: errors

    text =
      case Enum.filter([description | lines], & &1) do
        [] -> nil
        texts -> Enum.join(texts, " ")
      end

    ["aria-describedby": rest[:"aria-describedby"], "aria-description": text]
  end

  def described(id, errors, description, help, rest),
    do: [
      "aria-describedby": describedby(id, errors, description, help, rest[:"aria-describedby"])
    ]

  @doc """
  Adds the hook that keeps what the person typed or ticked when a patch arrives. A hook needs an
  id, and an element has one hook, so the caller's own comes first.
  """
  def keep_edits(rest, nil), do: rest
  def keep_edits(rest, _id), do: Map.put_new(rest, :"phx-hook", "LanternField")

  @doc """
  `aria-describedby` of a control: the caller's own ids, the description, and then the errors
  or, without errors, the help line.
  """
  def describedby(id, errors, description, help, own) do
    lines =
      case errors do
        [] -> [help && "#{id}-help"]
        errors -> Enum.map(0..(length(errors) - 1), &error_id(id, &1))
      end

    texts = if id, do: [description && "#{id}-description" | lines], else: []

    case Enum.filter([own | texts], & &1) do
      [] -> nil
      ids -> Enum.join(ids, " ")
    end
  end
end
