defmodule LanternUI.Components.Form do
  @moduledoc """
  Form chrome — `label`, `error`, and a Fluxon-compatible `input`.

      <.input name="email" value="" label="Email" help_text="Used for billing." errors={["is required"]} />
      <.input name="q" value="" placeholder="Search…">
        <:inner_prefix><.icon name="magnifying-glass" /></:inner_prefix>
      </.input>

  `input/1` mirrors Fluxon's surface: `field` (a `Phoenix.HTML.FormField`) or
  explicit `name`/`value`, plus `label`, `sublabel`, `description`, `help_text`,
  `errors`, `size`, and the four `inner/outer_prefix/suffix` slots. Styling is
  LanternUI's shadcn-density look; errors flip the border to danger and get
  announced via `aria-describedby`/`aria-invalid`.

  ## Money

      <.input field={@form[:amount]} type="money" label="Amount" />
      <.input field={@form[:price]} type="money" decimals={2} currency="€" submit="raw" />

  A text input (`inputmode="numeric"`, or `decimal` with `decimals={2}`) that
  groups the amount as the user types: `4,000` → `40,000` → `400,000`. The
  `LanternMoney` hook keeps the caret where the user expects (typing in the
  middle, backspace over a separator, select-all and type, pasting
  `$4,000,000.00`) and strips everything but digits and one decimal mark.
  `currency` sets the prefix (default `"$"`, `false` hides it), `separator` and
  `decimal_mark` set the locale (default `","` and `"."`), `max_digits` caps the
  whole-number digits.

  What gets submitted: by default the visible text, `"40,000"` (or `"1,234.50"`),
  so the server must parse it: `LanternUI.Money.parse("40,000")` returns
  `"40000"` (`nil` when empty), which Ecto casts to `:integer` or `:decimal`.
  `submit="raw"` adds a hidden input after the visible one under the same name,
  carrying `"40000"`; Plug keeps the last value for a repeated name (the trick
  Phoenix checkboxes use), so params get the plain number and nothing to parse.
  The visible input keeps the name either way, so `_target`, unused-field error
  hiding and form recovery work as for any input. The server renders the value
  already grouped (`LanternUI.Money.format/2`), so the first paint matches; while
  the input has focus LiveView leaves its value alone and the hook owns it.
  """

  use Phoenix.Component

  alias LanternUI.Class

  @sizes ~w(xs sm md lg xl)

  attr(:for, :string, default: nil, doc: "id of the labeled control.")
  attr(:class, :any, default: nil, doc: "Extra classes merged onto the root element.")
  attr(:sublabel, :string, default: nil, doc: "Secondary line under the primary label text.")

  attr(:description, :string,
    default: nil,
    doc: "Helper line under the label (Fluxon parity)."
  )

  attr(:rest, :global, doc: "Arbitrary HTML/`phx-*` attributes passed through.")
  slot(:inner_block, required: true, doc: "Primary label text.")

  def label(assigns) do
    ~H"""
    <label for={@for} class={Class.merge(["lui-label", @class])} {@rest}>
      {render_slot(@inner_block)}
      <span :if={@sublabel} class="lui-sublabel">{@sublabel}</span>
      <span :if={@description} class="lui-description">{@description}</span>
    </label>
    """
  end

  attr(:class, :any, default: nil, doc: "Extra classes merged onto the root element.")
  attr(:rest, :global, doc: "Arbitrary HTML/`phx-*` attributes passed through.")
  slot(:inner_block, required: true, doc: "Error message text.")

  def error(assigns) do
    ~H"""
    <p class={Class.merge(["lui-error", @class])} {@rest}>
      <LanternUI.Components.Icon.icon name="exclamation-circle" class="lui-error-icon" />
      {render_slot(@inner_block)}
    </p>
    """
  end

  attr(:id, :any, default: nil, doc: "Element id; derived from field when omitted.")
  attr(:label, :string, default: nil, doc: "Primary label above the control.")
  attr(:sublabel, :string, default: nil, doc: "Secondary label line under the primary label.")

  attr(:help_text, :string,
    default: nil,
    doc: "Trailing help line under the field when no errors."
  )

  attr(:description, :string, default: nil, doc: "Helper text under the label stack.")
  attr(:class, :any, default: nil, doc: "Extra classes merged onto the root element.")
  attr(:size, :string, default: "md", values: @sizes, doc: "Control density / type scale.")
  attr(:disabled, :boolean, default: false, doc: "Render disabled and non-interactive.")

  attr(:field, Phoenix.HTML.FormField,
    default: nil,
    doc: "Form field; derives id, name, value, and errors."
  )

  attr(:value, :any, default: nil, doc: "Current input value.")
  attr(:name, :any, default: nil, doc: "Form input name; derived from field when omitted.")
  attr(:errors, :list, default: [], doc: "Validation messages; derived from field when used.")

  attr(:type, :string,
    default: "text",
    doc: "HTML input type (text, email, hidden, …), or `money` for a grouped amount."
  )

  attr(:currency, :any,
    default: nil,
    doc: "`type=\"money\"`: prefix shown before the amount (default `\"$\"`; `false` hides it)."
  )

  attr(:decimals, :integer,
    default: 0,
    values: [0, 2],
    doc: "`type=\"money\"`: digits allowed after the decimal mark."
  )

  attr(:separator, :string, default: ",", doc: "`type=\"money\"`: grouping separator.")
  attr(:decimal_mark, :string, default: ".", doc: "`type=\"money\"`: decimal mark.")

  attr(:max_digits, :integer,
    default: nil,
    doc: "`type=\"money\"`: most whole-number digits the user can type."
  )

  attr(:submit, :string,
    default: "formatted",
    values: ~w(formatted raw),
    doc:
      "`type=\"money\"`: `formatted` posts `\"40,000\"`; `raw` adds a hidden input so `name` posts `\"40000\"`."
  )

  attr(:rest, :global,
    include: ~w(placeholder autocomplete autofocus readonly required min max step
                minlength maxlength pattern inputmode list form),
    doc: "Arbitrary HTML/`phx-*` attributes passed through."
  )

  slot(:inner_prefix, doc: "Affix inside the control, before the input.")
  slot(:outer_prefix, doc: "Affix outside the control, before the wrap.")
  slot(:inner_suffix, doc: "Affix inside the control, after the input.")
  slot(:outer_suffix, doc: "Affix outside the control, after the wrap.")

  def input(%{field: %Phoenix.HTML.FormField{} = field} = assigns) do
    errors = if Phoenix.Component.used_input?(field), do: field.errors, else: []

    assigns
    |> assign(:field, nil)
    |> assign(:id, assigns.id || field.id)
    |> assign(:name, assigns.name || field.name)
    |> assign(:value, assigns.value || field.value)
    |> assign(:errors, Enum.map(errors, &translate_error/1))
    |> input()
  end

  def input(%{type: "money"} = assigns) do
    opts = Map.take(assigns, [:separator, :decimal_mark, :decimals, :max_digits])
    id = assigns.id || money_id(assigns.name)

    money_rest = %{
      :inputmode => if(assigns.decimals > 0, do: "decimal", else: "numeric"),
      :autocomplete => "off",
      :"phx-hook" => "LanternMoney",
      :"data-separator" => assigns.separator,
      :"data-decimal-mark" => assigns.decimal_mark,
      :"data-decimals" => assigns.decimals,
      :"data-max-digits" => assigns.max_digits,
      :"data-raw-input" => assigns.submit == "raw" && "#{id}-raw"
    }

    raw =
      assigns.submit == "raw" &&
        %{id: "#{id}-raw", value: LanternUI.Money.parse(assigns.value, opts)}

    assigns
    |> assign(:type, "text")
    |> assign(:id, id)
    |> assign(:value, LanternUI.Money.format(assigns.value, opts))
    |> assign(:currency, if(is_nil(assigns.currency), do: "$", else: assigns.currency))
    |> assign(:money_raw, raw)
    |> assign(:rest, Map.merge(money_rest, assigns.rest))
    |> render_input()
  end

  def input(%{type: "hidden"} = assigns) do
    ~H"""
    <input type="hidden" id={@id} name={@name} value={@value} {@rest} />
    """
  end

  def input(assigns), do: assigns |> assign(:money_raw, false) |> render_input()

  # Private so the money clause can hand over `money_raw`: re-entering the
  # public `input/1` would drop it as an undeclared assign.
  defp render_input(assigns) do
    assigns = assign(assigns, :invalid?, assigns.errors != [])

    ~H"""
    <div class={Class.merge(["lui-field", @class])} data-size={@size}>
      <.label :if={@label} for={@id} sublabel={@sublabel}>{@label}</.label>
      <p :if={@description} class="lui-description">{@description}</p>

      <div class="lui-input-row">
        <span :for={slot <- @outer_prefix} class="lui-outer-affix">{render_slot(slot)}</span>

        <div class="lui-input-wrap" data-invalid={@invalid?} data-disabled={@disabled}>
          <span :if={@currency} class="lui-inner-affix">{@currency}</span>
          <span :for={slot <- @inner_prefix} class="lui-inner-affix">{render_slot(slot)}</span>
          <input
            type={@type}
            id={@id}
            name={@name}
            value={Phoenix.HTML.Form.normalize_value(@type, @value)}
            disabled={@disabled}
            class="lui-input"
            aria-invalid={@invalid? && "true"}
            aria-describedby={@invalid? && "#{@id}-error"}
            {@rest}
          />
          <input
            :if={@money_raw}
            type="hidden"
            id={@money_raw.id}
            name={@name}
            value={@money_raw.value}
            phx-update="ignore"
          />
          <span :for={slot <- @inner_suffix} class="lui-inner-affix">{render_slot(slot)}</span>
        </div>

        <span :for={slot <- @outer_suffix} class="lui-outer-affix">{render_slot(slot)}</span>
      </div>

      <p :if={@help_text && !@invalid?} class="lui-help">{@help_text}</p>
      <.error :for={msg <- @errors} id={@id && "#{@id}-error"}>{msg}</.error>
    </div>
    """
  end

  # The hook needs an id; a bare `name="deal[amount]"` still gets a stable one.
  defp money_id(nil),
    do: raise(ArgumentError, ~s(<.input type="money"> needs an id, name or field))

  defp money_id(name), do: "money-" <> String.replace(to_string(name), ~r/[^A-Za-z0-9_-]+/, "_")

  # Minimal error translation: apply interpolated bindings. Hosts with gettext
  # can pre-translate and pass `errors` explicitly.
  #
  attr(:legend, :string, default: nil, doc: "Group heading (a `legend`).")
  attr(:description, :string, default: nil, doc: "One line under the legend.")
  attr(:columns, :integer, default: 1, values: [1, 2], doc: "Fields per row when wide.")
  attr(:class, :any, default: nil, doc: "Extra classes merged onto the root element.")
  attr(:rest, :global, doc: "Arbitrary HTML/`phx-*` attributes passed through.")
  slot(:inner_block, required: true, doc: "The group's `input`s, `select`s, `textarea`s.")

  @doc """
  A group of related fields: legend, one description line, fields on one gap.
  Field spacing (label, control, help, error) belongs to `input/1`; the group
  only owns the gap between fields, so every form on the page breathes alike.
  """
  def form_group(assigns) do
    ~H"""
    <fieldset class={Class.merge(["lui-form-group", @class])} data-columns={@columns} {@rest}>
      <legend :if={@legend} class="lui-form-group-legend">{@legend}</legend>
      <p :if={@description} class="lui-form-group-desc">{@description}</p>
      <div class="lui-form-group-fields">{render_slot(@inner_block)}</div>
    </fieldset>
    """
  end

  attr(:class, :any, default: nil, doc: "Extra classes merged onto the root element.")
  attr(:rest, :global, doc: "Arbitrary HTML/`phx-*` attributes passed through.")
  slot(:inner_block, required: true, doc: "Cancel (ghost) then the ONE primary submit.")

  @doc "The form's action row: right-aligned, cancel then the one primary submit."
  def form_actions(assigns) do
    ~H"""
    <div class={Class.merge(["lui-form-actions", @class])} {@rest}>{render_slot(@inner_block)}</div>
    """
  end

  # The replacement MUST stay lazy (`fn _ -> ... end`, as Phoenix's own
  # translate_error does). An eager `to_string(value)` is evaluated for every
  # opt even when the message never references it, and changeset opts routinely
  # carry values that cannot be stringified — a unique-constraint error ships
  # `[:email]`, and `to_string([:email])` raises ArgumentError. That crashed
  # every "email has already been taken" render.
  @doc "Interpolate a changeset error tuple into a message string for host-owned forms."
  def translate_error({msg, opts}) do
    Enum.reduce(opts, msg, fn {key, value}, acc ->
      String.replace(acc, "%{#{key}}", fn _ -> to_string(value) end)
    end)
  end

  def translate_error(msg) when is_binary(msg), do: msg
end
