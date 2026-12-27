defmodule LanternUI.Components.Select do
  @moduledoc """
  `select/1` picks one option, or several, from a list.

  It comes in two forms with the same form behaviour. By default it is a button that opens a
  styled list, with type-ahead and an optional search box. With `native` it is the browser's own
  `<select>`.

  To search on the server, or to let people type freely, use `autocomplete`.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Components.Form
  alias LanternUI.Components.Icon
  alias LanternUI.Deprecated
  alias LanternUI.Shared

  @doc """
  Picks from a list of options.

      <.select field={@form[:channel]} label="Channel" options={["eBay", "Shopify"]} />

  An option is a value, a `{label, value}` tuple or a `%{label: label, value: value}` map.
  Without a form field, give it a `name` and a `value`:

      <.select name="status" value={@status} options={[{"Active", "active"}, {"Archived", "old"}]} />

  Give a long list a search box. The `keywords` of an option are found too, but not shown, and
  Enter on a whole keyword picks its option, so a barcode scanner works:

      <.select
        name="location"
        label="Location"
        options={[%{label: "Attic, bin 12", value: 12, keywords: ["LOC-12"]}, {"Garage", 1}]}
        searchable
        clearable
      />

  An option with `disabled: true` shows, but nobody can pick it. One that is already chosen stays
  chosen and is submitted. With `native` the browser leaves its value out, as in HTML:

      <.select name="plan" options={["Free", %{label: "Team", value: "team", disabled: true}]} />

  `multiple` keeps the list open and submits a list. As in HTML, it submits nothing when nothing
  is chosen:

      <.select field={@form[:tags]} label="Tags" options={@tags} multiple />

  A list in groups has `{group, options}` tuples. `:option` draws an option, in the list and on
  the button. Its `:let` is a map with the `label`, the `value` and whatever else your map has:

      <.select
        name="status"
        value={@status}
        variant="text"
        options={[{"Open", [%{label: "To do", value: "todo", color: "info"}]}, {"Closed", ["done"]}]}
      >
        <:option :let={option}>
          <.status_dot color={option[:color]}>{option.label}</.status_dot>
        </:option>
      </.select>

  The list is as wide as the button. In a narrow place, such as a cell of a table, `wide_list` lets
  it be as wide as its longest option:

      <.select name="model" value={@model} options={@models} wide_list searchable aria-label="Model" />

  `variant="text"` looks like text until people point at it, for the values of a detail page.
  `LanternUI.open(id)` opens the list from somewhere else, such as a `shortcut`.

  In a form, `phx-change` on the form reports a pick, as with any input. Without a form, use
  `on_change`:

      <.select name="role" value={@role} options={@roles} on_change="set_role" />

  A `value` that changes on the server always wins. Until then a pick stays.
  """
  attr(:field, Phoenix.HTML.FormField,
    default: nil,
    doc: "Form field. Gives the id, name, value and errors."
  )

  attr(:options, :list,
    default: [],
    doc:
      "Values, `{label, value}` tuples, `%{label, value, keywords, description, disabled}` maps, or `{group, options}`. " <>
        "The `description` is a few words at the end of the row."
  )

  attr(:value, :any, default: nil, doc: "The chosen value, or a list of them with `multiple`.")
  attr(:name, :any, default: nil, doc: "Input name.")

  attr(:id, :any,
    default: nil,
    doc:
      "Id of the button or `<select>`. Defaults to the field's, else to a generated one, which " <>
        "changes on a reconnect. The hook's element is `<id>-select`."
  )

  attr(:label, :string, default: nil, doc: "Label above it. Without one, pass `aria-label`.")
  attr(:sublabel, :string, default: nil, doc: "Quiet text beside the label.")
  attr(:description, :string, default: nil, doc: "Text between the label and the control.")
  attr(:help_text, :string, default: nil, doc: "Text under the control. Errors replace it.")
  attr(:errors, :list, default: [], doc: "Error messages. A `field` brings its own.")

  attr(:placeholder, :string,
    default: nil,
    doc: "Shown while nothing is chosen. `native` uses `prompt`. Without it: `Select…`."
  )

  attr(:size, :string,
    default: "md",
    values: ~w(xs sm md lg xl),
    doc: "Height: `xs` 24px, `sm` 28px, `md` 32px, `lg` 36px, `xl` 40px, like a button."
  )

  attr(:variant, :string,
    default: "outline",
    values: ~w(outline text),
    doc: "`text` has no box until people point at it or go there. Not with `native`."
  )

  attr(:disabled, :boolean, default: false, doc: "Dims it and submits nothing.")
  attr(:multiple, :boolean, default: false, doc: "Pick several. Not with `native`.")
  attr(:clearable, :boolean, default: false, doc: "Adds a clear button, and Delete clears it.")
  attr(:searchable, :boolean, default: false, doc: "Adds a search box to the list.")

  attr(:wide_list, :boolean,
    default: false,
    doc: "The list may be wider than the button. Not with `native`."
  )

  attr(:search_input_placeholder, :string,
    default: nil,
    doc: "Placeholder and accessible name of the search box. Without it: `Search…`."
  )

  attr(:no_results_text, :string,
    default: nil,
    doc: "Shown when the search finds nothing. Without it: `No results`."
  )

  attr(:native, :boolean, default: false, doc: "Use the browser's own list.")
  attr(:prompt, :string, default: nil, doc: "First, empty option of a `native` select.")

  attr(:controlled, :boolean,
    default: false,
    doc: "Deprecated. A `value` that changes on the server wins without it."
  )

  attr(:on_change, :string,
    default: nil,
    doc: "Event sent on a pick with `%{\"id\" => id, \"value\" => values}`, always a list."
  )

  attr(:on_change_client, :string,
    default: nil,
    doc: "Name of a bubbling DOM event with the same content in `detail`."
  )

  attr(:search_threshold, :integer,
    default: nil,
    doc: "Deprecated. Use `searchable={length(options) >= 8}`."
  )

  attr(:include_hidden, :boolean, default: true, doc: "Deprecated. Leave out `name` instead.")
  attr(:class, :any, default: nil, doc: "Extra classes for the whole field.")

  attr(:rest, :global,
    include: ~w(form required),
    doc:
      "`form`, `required` and `phx-change` go to the form control, the rest to the button. " <>
        "`phx-target` is also where `on_change` goes."
  )

  slot(:option, doc: "One option. `:let` is a map with `label` and `value`. Not with `native`.")

  def select(%{field: %Phoenix.HTML.FormField{}} = assigns),
    do: assigns |> Shared.assign_field() |> select()

  def select(assigns) do
    assigns = Shared.put_defaults(assigns, __MODULE__, :select)
    {options, values} = choices(assigns.options, assigns.value)

    old = %{assigns | include_hidden: !assigns.include_hidden}

    Deprecated.warn_attrs(:select, old,
      controlled: "a value that changes, which always wins,",
      include_hidden: "a select without name",
      search_threshold: "searchable={...}"
    )

    assigns
    |> Shared.put_id(assigns.id, "select")
    |> assign(
      # Zag's own item ids, so that a patch finds the items again.
      options: put_option_ids(options, assigns.id && "select:#{assigns.id}-select:option:"),
      values: values,
      ref: assigns.id,
      placeholder: assigns.placeholder || Shared.translate("Select…"),
      search_input_placeholder: assigns.search_input_placeholder || Shared.translate("Search…"),
      no_results_text: assigns.no_results_text || Shared.translate("No results")
    )
    |> field()
  end

  defp field(assigns) do
    ~H"""
    <div
      class={Class.merge(["lui-field", @class])}
      data-size={@size}
      data-variant={@variant == "text" && "text"}
    >
      <Form.label :if={@label} for={@id} sublabel={@sublabel}>{@label}</Form.label>
      <p :if={@description} id={@ref && "#{@ref}-description"} class="lui-description">
        {@description}
      </p>
      {if @native, do: native(assigns), else: rich(assigns)}
      <Shared.field_footer id={@ref} errors={@errors} help_text={@help_text} />
    </div>
    """
  end

  defp native(assigns) do
    ~H"""
    <div class="lui-select-native-wrap">
      <select
        id={@id}
        name={@name}
        disabled={@disabled}
        class={["lui-select-native", @errors != [] && "lui-invalid"]}
        aria-invalid={@errors != [] && "true"}
        {Shared.described(@ref, @errors, @description, @help_text, @rest)}
        {@rest}
      >
        <option :if={@prompt} value="">{@prompt}</option>
        <%= for {group, options} <- grouped(@options) do %>
          <optgroup :if={group} label={group}>
            <.native_option :for={option <- options} option={option} />
          </optgroup>
          <.native_option :for={option <- options} :if={!group} option={option} />
        <% end %>
      </select>
      <Icon.icon name="chevron-up-down" class="lui-select-caret" />
    </div>
    """
  end

  defp native_option(assigns) do
    ~H"""
    <option value={@option.value} selected={@option.selected} disabled={@option[:disabled]}>
      {@option.label}
    </option>
    """
  end

  defp grouped(options),
    do: options |> Enum.chunk_by(& &1.group) |> Enum.map(&{hd(&1).group, &1})

  # The markup of a Zag select: `connect()` in zag/select.js writes state onto each `data-part`.
  # The hidden <select> is the form control, so forms work as they do with a native one.
  defp rich(assigns) do
    {control, button} =
      Map.split(assigns.rest, [:form, :required, :"phx-change", :"phx-target"])

    assigns =
      assign(assigns,
        search?: searchable?(assigns),
        name_text: assigns.label || assigns.rest[:"aria-label"] || assigns.placeholder,
        # The hook writes "3 selected" instead when the names do not fit.
        text: chosen_text(assigns.options),
        chosen: Enum.filter(assigns.options, & &1.selected),
        control: control,
        button: button
      )

    ~H"""
    <div
      id={"#{@id}-select"}
      class="lui-select"
      phx-hook="LanternSelect"
      phx-target={@control[:"phx-target"]}
      phx-mounted={Shared.ignore_zag_attrs("select")}
      data-zag
      data-value={Jason.encode!(@values)}
      data-controlled={@controlled}
      data-trigger-id={@id}
      data-disabled={@disabled}
      data-invalid={@errors != []}
      data-required={@control[:required]}
      data-multiple={@multiple}
      data-wide-list={@wide_list}
      data-on-change={@on_change}
      data-on-change-client={@on_change_client}
    >
      <div data-scope="select" data-part="root">
        <select
          :if={@include_hidden}
          class="lui-sr-only"
          data-scope="select"
          data-part="hidden-select"
          name={if @multiple, do: String.replace_suffix("#{@name}", "[]", "") <> "[]", else: @name}
          multiple={@multiple}
          disabled={@disabled}
          aria-hidden="true"
          tabindex="-1"
          {@control}
        >
          <option :if={!@multiple} value="" selected={@values == []}></option>
          <option :for={option <- @options} value={option.value} selected={option.selected}>
            {option.label}
          </option>
        </select>
        <button
          type="button"
          id={@id}
          class={["lui-select-toggle", @errors != [] && "lui-invalid"]}
          data-scope="select"
          data-part="trigger"
          disabled={@disabled}
          aria-haspopup={if @search?, do: "dialog", else: "listbox"}
          aria-expanded="false"
          {Shared.described(@ref, @errors, @description, @help_text, @button)}
          {@button}
        >
          <span class="lui-select-value" data-placeholder={@placeholder} data-empty={!@text}>
            <%= if @option != [] && match?([_], @chosen) do %>
              {render_slot(@option, hd(@chosen))}
            <% else %>
              {@text || @placeholder}
            <% end %>
          </span>
          <Icon.icon name="chevron-up-down" class="lui-select-caret" />
        </button>
        <button
          :if={@clearable}
          type="button"
          class="lui-select-clear"
          data-scope="select"
          data-part="clear-trigger"
          aria-label={Shared.translate("Clear selection")}
          tabindex="-1"
          hidden={@values in [[], [""]]}
        >
          <Icon.icon name="x-mark" />
        </button>
        <div data-scope="select" data-part="positioner" popover="manual">
          <div
            class="lui-select-listbox"
            data-scope="select"
            data-part="content"
            role={if @search?, do: "dialog", else: "listbox"}
            aria-label={@name_text}
            hidden
            tabindex="-1"
          >
            <div :if={@search?} class="lui-select-search">
              <Icon.icon name="magnifying-glass" />
              <input
                type="text"
                data-part="search-input"
                role="combobox"
                aria-expanded="true"
                aria-autocomplete="list"
                aria-controls={"#{@id}-select-list"}
                aria-label={@search_input_placeholder}
                placeholder={@search_input_placeholder}
                autocomplete="off"
              />
            </div>
            <div
              id={"#{@id}-select-list"}
              class="lui-select-options"
              role={@search? && "listbox"}
              aria-label={@search? && @name_text}
              aria-multiselectable={@search? && @multiple && "true"}
            >
              <%= for {group, options} <- grouped(@options) do %>
                <div :if={group} class="lui-select-group" role="group" aria-label={group}>
                  <div class="lui-select-group-label" aria-hidden="true">{group}</div>
                  <.rich_option :for={option <- options} item={option} option={@option} ref={@id} />
                </div>
                <.rich_option
                  :for={option <- options}
                  :if={!group}
                  item={option}
                  option={@option}
                  ref={@id}
                />
              <% end %>
            </div>
            <p :if={@search?} class="lui-select-noresults" role="status" hidden>
              {@no_results_text}
            </p>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp rich_option(assigns) do
    ~H"""
    <div
      id={@item.id || "select:#{@ref}-select:option:#{@item.value}"}
      class="lui-select-option"
      role="option"
      data-scope="select"
      data-part="item"
      data-value={@item.value}
      data-label={@option != [] && @item.label}
      data-keywords={@item.keywords}
      data-description={@item[:description]}
      data-off={@item[:disabled]}
      aria-selected={to_string(@item.selected)}
    >
      <%= if @option == [] do %>
        {@item.label}
      <% else %>
        <span class="lui-select-custom">{render_slot(@option, @item)}</span>
      <% end %>
    </div>
    """
  end

  defp searchable?(%{search_threshold: nil} = assigns), do: assigns.searchable

  defp searchable?(assigns),
    do: assigns.searchable || length(assigns.options) >= assigns.search_threshold

  # A patch sends an option again when it changed. So a known id is part of the option, and a
  # generated one, which differs on every render, is not.
  @doc false
  def put_option_ids(options, prefix),
    do: for(o <- options, do: Map.put(o, :id, prefix && "#{prefix}#{o.value}"))

  # "" is a value like any other when an option has it, such as {"All", ""}.
  @doc false
  def choices(options, value) do
    values = for v <- List.wrap(value), v = to_string(v), v != "", do: v
    choices = Enum.flat_map(options, &choice/1)

    values =
      if values == [] and Enum.any?(choices, &(&1.value in ["", nil])), do: [""], else: values

    {for(c <- choices, do: Map.put(c, :selected, to_string(c.value) in values)), values}
  end

  defp choice({group, options}) when is_list(options),
    do: for(o <- options, c <- choice(o), do: %{c | group: group})

  defp choice(%{label: _, value: _} = option) do
    keywords = Enum.map_join(option[:keywords] || [], "\n", &String.downcase(to_string(&1)))
    [Map.merge(option, %{keywords: if(keywords != "", do: keywords), group: nil})]
  end

  defp choice({label, value}), do: choice(%{label: label, value: value})
  defp choice(value), do: choice({to_string(value), value})

  defp chosen_text(options) do
    chosen = for %{selected: true, label: label} <- options, do: label
    if chosen != [], do: Enum.join(chosen, ", ")
  end
end
