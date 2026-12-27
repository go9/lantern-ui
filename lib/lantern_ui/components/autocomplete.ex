defmodule LanternUI.Components.Autocomplete do
  @moduledoc """
  `autocomplete/1` finds an option by typing. The options come with the page, or from the server
  while people type.

  To pick from a short list, use `select`. It has a search box too, for longer lists that fit in
  the page.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Components.Form
  alias LanternUI.Components.Icon
  alias LanternUI.Components.Select
  alias LanternUI.Shared
  alias Phoenix.LiveView.JS

  @doc """
  Finds an option by typing, and submits its value.

      <.autocomplete field={@form[:assignee]} label="Assignee" options={[{"Priya", 1}, {"Tom", 2}]} />

  With `on_search` the server looks for the options while people type:

      <.autocomplete
        field={@form[:customer_id]}
        label="Customer"
        options={@customers}
        on_search="search_customers"
        clearable
      />

  The handler assigns what it finds:

      def handle_event("search_customers", %{"query" => query}, socket) do
        {:noreply, assign(socket, customers: Customers.search(query))}
      end

  A choice stays until the server sends another `value`. After a search the chosen option may be
  gone from `options`, and the input still shows its label. On the first render it has to be there.

  Only an option can be chosen. Other text goes away when people leave the input. A handler that
  replies before its results are there should ignore the results of an older search, as
  `start_async/3` with one name does.

  Use `:option` to show more than the label, and `:empty` to offer a way on:

      <.autocomplete name="customer" options={@customers} on_search="search_customers">
        <:option :let={{name, id}}>{name} <small>{id}</small></:option>
        <:empty>
          No such customer. <.button size="sm" phx-click="new_customer">Add one</.button>
        </:empty>
      </.autocomplete>
  """
  attr(:field, Phoenix.HTML.FormField,
    default: nil,
    doc: "Form field. Gives the id, name, value and errors."
  )

  attr(:options, :list,
    default: [],
    doc: "Values, `{label, value}` tuples, or `%{label, value, disabled}` maps."
  )

  attr(:value, :any, default: nil, doc: "The chosen value.")
  attr(:name, :any, default: nil, doc: "Input name.")

  attr(:id, :any,
    default: nil,
    doc:
      "Id of the text input. Defaults to the field's, else to a generated one, which changes " <>
        "on a reconnect."
  )

  attr(:on_search, :string,
    default: nil,
    doc: "Event that asks the server for options, with `%{\"query\" => text}`."
  )

  attr(:debounce, :integer,
    default: 200,
    doc: "Milliseconds without a key before `on_search` is sent."
  )

  attr(:search_threshold, :integer,
    default: 0,
    doc: "Characters to type before options show. For a list too long to start with."
  )

  attr(:label, :string, default: nil, doc: "Label above it. Without one, pass `aria-label`.")
  attr(:sublabel, :string, default: nil, doc: "Quiet text beside the label.")
  attr(:description, :string, default: nil, doc: "Text between the label and the control.")
  attr(:help_text, :string, default: nil, doc: "Text under the control. Errors replace it.")
  attr(:errors, :list, default: [], doc: "Error messages. A `field` brings its own.")

  attr(:placeholder, :string,
    default: nil,
    doc: "Shown in the empty input. Without it: `Search…`."
  )

  attr(:no_results_text, :string,
    default: nil,
    doc:
      "Shown when nothing matches. `%{query}` in it becomes the text. Without it: `No results`."
  )

  attr(:size, :string,
    default: "md",
    values: ~w(xs sm md lg xl),
    doc: "Height: `xs` 24px, `sm` 28px, `md` 32px, `lg` 36px, `xl` 40px, like a button."
  )

  attr(:disabled, :boolean, default: false, doc: "Dims it and submits nothing.")

  attr(:clearable, :boolean,
    default: false,
    doc: "Adds a clear button, and leaving the input empty clears it."
  )

  attr(:class, :any, default: nil, doc: "Extra classes for the whole field.")

  attr(:rest, :global,
    include: ~w(form required),
    doc:
      "`form` and `phx-change` go to the form control, the rest to the text input. " <>
        "`phx-target` is also where `on_search` goes."
  )

  slot(:inner_prefix, doc: "Inside the control, before the text. For an icon.")
  slot(:inner_suffix, doc: "Inside the control, after the text.")
  slot(:option, doc: "Content of an option. Gets `{label, value}`.")
  slot(:empty, doc: "Replaces `no_results_text`.")

  def autocomplete(%{field: %Phoenix.HTML.FormField{}} = assigns),
    do: assigns |> Shared.assign_field() |> autocomplete()

  def autocomplete(assigns) do
    assigns = Shared.put_defaults(assigns, __MODULE__, :autocomplete)
    {options, values} = Select.choices(assigns.options, assigns.value)
    {control, input} = Map.split(assigns.rest, [:form, :"phx-change", :"phx-target"])

    assigns =
      assigns
      |> Shared.put_id(assigns.id, "autocomplete")
      |> assign(
        options: Select.put_option_ids(options, assigns.id && "#{assigns.id}-option-"),
        value: List.first(values),
        text: Enum.find_value(options, &(&1.selected && &1.label)),
        ref: assigns.id,
        control: control,
        input: input,
        placeholder: assigns.placeholder || Shared.translate("Search…"),
        no_results: assigns.no_results_text || Shared.translate("No results")
      )

    ~H"""
    <div class={Class.merge(["lui-field", @class])} data-size={@size}>
      <Form.label :if={@label} for={@id} sublabel={@sublabel}>{@label}</Form.label>
      <p :if={@description} id={@ref && "#{@ref}-description"} class="lui-description">
        {@description}
      </p>
      <div
        id={"#{@id}-ac"}
        class="lui-autocomplete"
        phx-hook="LanternAutocomplete"
        phx-target={@control[:"phx-target"]}
        data-value={@value}
        data-server-search={@on_search}
        data-debounce={@debounce}
        data-search-threshold={@search_threshold}
      >
        <input
          type="hidden"
          name={@name}
          value={@value}
          data-part="value"
          disabled={@disabled}
          {@control}
        />
        <div class={["lui-autocomplete-control", @errors != [] && "lui-invalid"]}>
          <span :for={slot <- @inner_prefix} class="lui-inner-affix">{render_slot(slot)}</span>
          <input
            type="text"
            id={@id}
            class="lui-autocomplete-input"
            data-part="input"
            value={@text}
            placeholder={@placeholder}
            disabled={@disabled}
            autocomplete="off"
            role="combobox"
            aria-expanded="false"
            aria-autocomplete="list"
            aria-controls={"#{@id}-listbox"}
            aria-invalid={@errors != [] && "true"}
            {Shared.described(@ref, @errors, @description, @help_text, @input)}
            {@input}
          />
          <span :for={slot <- @inner_suffix} class="lui-inner-affix">{render_slot(slot)}</span>
          <button
            :if={@clearable}
            type="button"
            class="lui-autocomplete-clear"
            data-part="clear"
            aria-label={Shared.translate("Clear selection")}
            tabindex="-1"
            hidden={!@value}
            disabled={@disabled}
          >
            <Icon.icon name="x-mark" />
          </button>
          <span
            class="lui-command-spinner"
            data-part="loading"
            role="status"
            aria-label={Shared.translate("Loading results")}
            hidden
          />
        </div>
        <div
          id={"#{@id}-panel"}
          class="lui-select-listbox"
          data-part="panel"
          popover="manual"
          phx-mounted={JS.ignore_attributes(["hidden", "style"])}
          hidden
        >
          <div id={"#{@id}-listbox"} role="listbox" aria-label={@label || @placeholder}>
            <div
              :for={option <- @options}
              id={option.id || "#{@id}-option-#{option.value}"}
              class="lui-select-option"
              role="option"
              data-part="item"
              data-value={option.value}
              data-label={@option != [] && option.label}
              aria-selected={to_string(option.selected)}
              aria-disabled={option[:disabled] && "true"}
            >
              {if @option == [],
                do: option.label,
                else: render_slot(@option, {option.label, option.value})}
            </div>
          </div>
          <div
            class="lui-select-noresults"
            data-part="no-results"
            data-text={@empty == [] && @no_results}
            role="status"
            hidden
          >
            {if @empty == [], do: @no_results, else: render_slot(@empty)}
          </div>
        </div>
      </div>
      <Shared.field_footer id={@ref} errors={@errors} help_text={@help_text} />
    </div>
    """
  end
end
