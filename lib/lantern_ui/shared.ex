defmodule LanternUI.Shared do
  @moduledoc false

  use Phoenix.Component

  alias LanternUI.Components.Form
  alias LanternUI.Deprecated
  alias Phoenix.Component
  alias Phoenix.HTML.FormField
  alias Phoenix.LiveView.JS

  # Zag writes these after mount, so a patch must not put the stale server copy
  # back. Deliberately not listed: form state (`value`, `selected`),
  # `aria-describedby` (server-owned errors), `aria-label` and `data-value` (server-owned).
  @part_attrs ~w(
    data-state data-orientation dir id data-disabled data-readonly
    data-invalid data-required data-open data-focus data-focus-visible
    data-active data-hover data-placement data-highlighted
    aria-expanded aria-controls aria-haspopup aria-labelledby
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

  @doc """
  `ratio` for the `style` of a box, or `default`. "16:9" or "wide" would make the box 0 high, and a
  `;` would end the declaration.
  """
  def aspect_ratio(ratio, default) do
    parts = String.split(ratio || "", "/")
    positive? = &match?({n, ""} when n > 0, Float.parse(String.trim(&1)))
    if length(parts) <= 2 and Enum.all?(parts, positive?), do: ratio, else: default
  end

  @doc "What the colors of the bars mean, in `gantt/1` and `time_strip/1`."
  attr(:class, :string, required: true)
  attr(:legend, :list, required: true)
  slot(:inner_block)

  def legend(assigns) do
    ~H"""
    <ul class={@class}>
      <li :for={legend <- @legend}>
        <span
          class={if legend[:variant] == "pin", do: "lui-gantt-pin", else: "lui-gantt-bar"}
          data-color={legend[:color]}
          data-variant={legend[:variant]}
          aria-hidden="true"
        ></span>
        <span>{render_slot(legend)}</span>
      </li>
      <li :if={@inner_block != []}>{render_slot(@inner_block)}</li>
    </ul>
    """
  end

  @doc """
  The caller's `phx-target` as `target`. LiveView marks all of `rest` as changed at every patch,
  so each row that reads it there is sent again.
  """
  # shortcut: a target that changes later does not reach the parts that are there already.
  # Assign it, at the price of those bytes, when somebody needs that.
  def put_target(assigns), do: Map.put(assigns, :target, assigns.rest[:"phx-target"])

  @doc """
  The id of a list item that people can open. Without a given id the client finds an item by its
  place in the list. So other `content` in this place gets another id, and what was open closes
  instead of staying open at the wrong item.
  """
  def put_item_id(%{id: nil, detail: []} = assigns, _prefix, _content), do: assigns

  def put_item_id(assigns, prefix, content) do
    with_id = put_id(assigns, assigns.id, prefix)

    if Enum.any?(content, &Component.changed?(assigns, &1)),
      do: Component.assign(assigns, :id, with_id.id),
      else: with_id
  end

  @doc """
  Gives every optional attribute that is `nil` its default, except those where `nil` means "none".
  Like a generated id it is not marked as changed.
  """
  def put_defaults(assigns, module, component, none \\ []) do
    for %{name: name, opts: opts} <- module.__components__()[component].attrs,
        opts[:default] != nil and is_nil(assigns[name]) and name not in none,
        into: assigns,
        do: {name, opts[:default]}
  end

  @doc """
  Unwraps a form field into `id`, `name`, `value` and `errors`. Errors show once the field was
  used, in the language of the page: see `translate/2`.
  """
  def assign_field(%{field: %FormField{} = field} = assigns) do
    errors = if Component.used_input?(field), do: field.errors, else: []

    Component.assign(assigns,
      field: nil,
      id: assigns.id || field.id,
      name: assigns.name || field.name,
      value: if(is_nil(assigns.value), do: field.value, else: assigns.value),
      errors: Enum.map(errors, &error/1)
    )
  end

  @doc """
  What is left of a control's attributes when it stays in the tab order but may not act:
  nothing LiveView, a form or a popover listens to.
  """
  def inert(rest) do
    Map.filter(rest, fn {name, _} ->
      name = to_string(name)
      name in ~w(id style title role tabindex) or String.starts_with?(name, ["data-", "aria-"])
    end)
  end

  @doc """
  A text of the library itself, in the language of the page when the app names its Gettext
  module. `values` go in the `%{name}` places; one without a value stays, for the browser to
  fill. With a `count`, a language can have a form for each number, and so can English:
  `translate({"1 file", "%{count} files"}, count: 3)`.
  """
  def translate(text, values \\ []) do
    {one, many} = if is_tuple(text), do: text, else: {text, text}

    places =
      for [place, name] <- Regex.scan(~r/%\{(\w+)\}/, many), do: {String.to_atom(name), place}

    gettext("lantern_ui", one, many, Keyword.merge(places, values), values[:count])
  end

  # An app without Gettext has no such module.
  @compile {:no_warn_undefined, Gettext}

  # As the `translate_error` that Phoenix writes in an app.
  defp error({text, values}), do: gettext("errors", text, text, values, values[:count])
  defp error(text), do: text

  defp gettext(domain, one, many, values, count) do
    case Application.get_env(:lantern_ui, :gettext) do
      nil -> Form.translate_error({if(count == 1, do: one, else: many), values})
      app when is_integer(count) -> Gettext.dngettext(app, domain, one, many, count, values)
      app -> Gettext.dgettext(app, domain, one, values)
    end
  end

  @doc """
  `href` when it is a path, a query or a fragment, where a colon is only text, or has one of
  a few known schemes; else `nil`. A `javascript:` address, also one disguised with a tab or
  a control character, is never a link.
  """
  def safe_href(href) when is_binary(href),
    do: if(href =~ ~r/\A(https?:|ftps?:|mailto:|tel:|[^:\/?#\s\x00-\x1f]*([\/?#]|\z))/i, do: href)

  def safe_href(_href), do: nil

  @doc """
  Until 1.0, a `href` with an app path keeps navigating inside the LiveView in a component that
  always did that. A download or another tab is the browser's work.
  """
  def legacy_href(%{href: "/" <> path, navigate: nil, patch: nil} = assigns, component) do
    if String.starts_with?(path, "/") || assigns.rest[:download] || assigns.rest[:target] do
      assigns
    else
      Deprecated.once(
        {:href, component},
        ~s|#{component}/1: href="/#{path}" navigates inside the LiveView only until 1.0; use navigate instead|
      )

      assign(assigns, navigate: assigns.href, href: nil)
    end
  end

  def legacy_href(assigns, _component), do: assigns

  # These describe a dialog, not the element around it.
  @dialog_attrs [:role, :"aria-label", :"aria-labelledby", :"aria-describedby"]

  @doc "The attributes in `rest` for the dialog itself, over the component's own."
  def dialog_attrs(rest, own), do: Map.merge(Map.new(own), Map.take(rest, @dialog_attrs))

  @doc "The attributes in `rest` for the element around the dialog."
  def around_dialog_attrs(rest), do: Map.drop(rest, @dialog_attrs)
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

  @doc "The arrow in the header of a column, from its `aria-sort`."
  def sort_arrow("ascending"), do: "↑"
  def sort_arrow("descending"), do: "↓"
  # iPhones draw this one as a blue emoji without the text selector after it.
  def sort_arrow("none"), do: "↕\uFE0E"
end
