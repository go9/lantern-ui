defmodule LanternUI.Components.Form do
  @moduledoc """
  Form chrome — `label`, `error`, and `input`.

      <.input name="email" value="" label="Email" help_text="Used for billing." errors={["is required"]} />
      <.input name="q" value="" placeholder="Search…">
        <:inner_prefix><.icon name="magnifying-glass" /></:inner_prefix>
      </.input>

  `input/1` takes a form `field`, or `name` and `value`. The errors, `description` and
  `help_text` are read out with the input. Without an `id` or `field` the `label` is still
  its accessible name, but clicking the label does not focus it.

  ## Forms

      <.form for={@form} id="user" phx-change="validate" phx-submit="save">
        <.input field={@form[:email]} type="email" label="Email" />
        <.input field={@form[:bio]} type="textarea" label="Bio" />
        <.input field={@form[:admin]} type="checkbox" label="Admin" />
      </.form>

  A field shows its errors once it was used. `type="textarea"` and `type="checkbox"` render
  `textarea/1` and `checkbox/1`; for a select, call `select/1`. To translate errors with
  your gettext function:

      config :lantern_ui, :translate_error, {MyAppWeb.CoreComponents, :translate_error}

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
  alias LanternUI.Components.Checkbox
  alias LanternUI.Components.Textarea
  alias LanternUI.Shared
  alias Phoenix.LiveView.JS

  @sizes ~w(xs sm md lg xl)

  @doc """
  The label of a control. `input/1` and its siblings render it for you.

      <.label for="token" sublabel="Optional">API token</.label>
  """
  attr(:for, :string, default: nil, doc: "id of the labeled control.")
  attr(:class, :any, default: nil, doc: "Extra classes merged onto the root element.")
  attr(:sublabel, :string, default: nil, doc: "Secondary line under the primary label text.")

  attr(:description, :string,
    default: nil,
    doc: "Helper line under the label."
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

  @doc """
  One error line with its icon, for a control that is not a Lantern one.

      <.error id="avatar-error">is too large</.error>
  """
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

  @doc """
  What came of a save: "Saved", or why it failed. Keep it on the page, so that a screen reader
  hears the change:

      <.form_status saved={@saved} error={@error} />
      <.form_status saved="Saved. New orders use it." />

  It also reports what a click did, with a way back:

      <.form_status saved="Order archived.">
        <.button type="button" size="xs" phx-click="restore">Undo</.button>
      </.form_status>
  """
  attr(:saved, :any, default: false, doc: "`true`, or your own words for it.")
  attr(:error, :string, default: nil, doc: "Why it was not saved. It wins over `saved`.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML attributes.")
  slot(:inner_block, doc: "A button after the words. It shows only with them.")

  def form_status(assigns) do
    ~H"""
    <div class={Class.merge(["lui-form-status", @class])} role="status" {@rest}>
      <.error :if={@error} role="alert">{@error}</.error>
      <span :if={@saved && !@error}>
        <LanternUI.Components.Icon.icon name="check" /> {if is_binary(@saved),
          do: @saved,
          else: Shared.translate("Saved")}
      </span>
      {if @saved || @error, do: render_slot(@inner_block)}
    </div>
    """
  end

  @doc """
  A text field with its label, help and errors. Give it a form `field`, or `name` and `value`.

      <.input field={@form[:email]} type="email" label="Email" help_text="For receipts." />
      <.input name="q" value={@q} aria-label="Search" placeholder="Search…">
        <:inner_prefix><.icon name="magnifying-glass" /></:inner_prefix>
      </.input>

  A code of six digits, from an app or a message, has a box for each digit. It is one field, so
  pasting and the phone's own suggestion work. The last digit sends the form:

      <.form for={@form} id="code-form" phx-submit="verify">
        <.input field={@form[:code]} type="code" label="Code" help_text="Open your authenticator app." />
        <.button variant="solid">Verify</.button>
      </.form>

  Put what is wrong with the code into its errors. The field then has the focus, and the next
  digit starts a new code.
  """
  attr(:id, :any, default: nil, doc: "Element id; derived from field when omitted.")
  attr(:label, :string, default: nil, doc: "Primary label above the control.")
  attr(:sublabel, :string, default: nil, doc: "Secondary label line under the primary label.")

  attr(:help_text, :string,
    default: nil,
    doc: "Trailing help line under the field when no errors."
  )

  attr(:description, :string, default: nil, doc: "Helper text under the label stack.")
  attr(:class, :any, default: nil, doc: "Extra classes merged onto the root element.")

  attr(:size, :string,
    default: "md",
    values: @sizes,
    doc: "Control density / type scale. Not for `code`."
  )

  attr(:mono, :boolean, default: false, doc: "Fixed-width text in the field, for code and keys.")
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
    doc:
      "HTML input type (text, email, hidden, …), `money` for a grouped amount, " <>
        "`code` for six digits in boxes, or `textarea` or `checkbox`."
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
    include:
      ~w(accept autocomplete autofocus capture checked cols draft form inputmode list max max_rows
                maxlength min minlength multiple pattern placeholder readonly required rows step),
    doc: "Arbitrary HTML/`phx-*` attributes passed through."
  )

  attr(:suggestions, :list,
    default: nil,
    doc: "Texts to pick from while people type. They can write something else too."
  )

  slot(:inner_prefix, doc: "Affix inside the control, before the input.")
  slot(:outer_prefix, doc: "Affix outside the control, before the wrap.")
  slot(:inner_suffix, doc: "Affix inside the control, after the input.")
  slot(:outer_suffix, doc: "Affix outside the control, after the wrap.")

  def input(%{field: %Phoenix.HTML.FormField{}} = assigns),
    do: assigns |> Shared.assign_field() |> input()

  def input(%{type: nil} = assigns), do: assigns |> assign(:type, "text") |> input()

  # In a list of boxes `value` is what this box posts, as in HTML; alone it is the current state.
  def input(%{type: "checkbox"} = assigns) do
    assigns = assign(assigns, :list?, Checkbox.list?(assigns.name))

    ~H"""
    <Checkbox.checkbox
      id={@id}
      name={@name}
      value={!@list? && @value}
      checked_value={@list? && @value}
      checked={@rest[:checked]}
      label={@label}
      sublabel={@sublabel}
      description={@description || @help_text}
      errors={@errors}
      disabled={@disabled}
      class={@class}
      {Map.delete(@rest, :checked)}
    />
    """
  end

  def input(%{type: "textarea"} = assigns) do
    ~H"""
    <Textarea.textarea
      id={@id}
      name={@name}
      value={@value}
      label={@label}
      sublabel={@sublabel}
      description={@description}
      help_text={@help_text}
      errors={@errors}
      size={@size}
      mono={@mono}
      disabled={@disabled}
      class={@class}
      rows={@rest[:rows] || 4}
      max_rows={@rest[:max_rows]}
      {Map.drop(@rest, [:rows, :max_rows])}
    />
    """
  end

  for type <- ~w(select switch radio slider) do
    def input(%{type: unquote(type)}),
      do:
        raise(
          ArgumentError,
          ~s(use <.#{unquote(type)} field={@form[:name]}> for a #{unquote(type)})
        )
  end

  def input(%{type: "money"} = assigns) do
    opts = Map.take(assigns, [:separator, :decimal_mark, :decimals, :max_digits])
    raw = assigns.submit == "raw" && (LanternUI.Money.parse(assigns.value, opts) || "")

    money_rest = %{
      :inputmode => if(assigns.decimals == 2, do: "decimal", else: "numeric"),
      :autocomplete => "off",
      :"phx-hook" => "LanternMoney",
      :"data-separator" => assigns.separator,
      :"data-decimal-mark" => assigns.decimal_mark,
      :"data-decimals" => assigns.decimals || 0,
      :"data-max-digits" => assigns.max_digits,
      :"data-raw" => raw
    }

    assigns
    |> assign(:type, "text")
    |> assign(:ref, assigns.id)
    |> Shared.put_id(assigns.id, "money")
    |> assign(:value, LanternUI.Money.format(assigns.value, opts))
    |> assign(:currency, if(is_nil(assigns.currency), do: "$", else: assigns.currency))
    |> assign(:raw, raw)
    |> assign(:rest, Map.merge(money_rest, assigns.rest))
    |> render_input()
  end

  def input(%{type: "code"} = assigns) do
    assigns =
      assigns
      |> assign(:ref, assigns.id)
      |> Shared.put_id(assigns.id, "code")
      |> Shared.assign_errors()

    ~H"""
    <div class={Class.merge(["lui-field", @class])}>
      <.label :if={@label} for={@id} sublabel={@sublabel}>{@label}</.label>
      <p :if={@description} id={@ref && "#{@ref}-description"} class="lui-description">
        {@description}
      </p>
      <div class="lui-code" data-invalid={@invalid?} data-disabled={@disabled}>
        <div>
          <div class="lui-code-boxes" aria-hidden="true" phx-mounted={JS.ignore_attributes("style")}>
            <i :for={_ <- 1..6}></i>
          </div>
          <input
            type="text"
            id={@id}
            name={@name}
            value={@value}
            disabled={@disabled}
            inputmode="numeric"
            autocomplete="one-time-code"
            phx-hook="LanternCode"
            aria-label={!@ref && @label}
            aria-invalid={@invalid? && "true"}
            {Shared.described(@ref, @errors, @description, @help_text, @rest)}
            {@rest}
          />
        </div>
      </div>
      <Shared.field_footer :if={!@invalid?} id={@ref} errors={[]} help_text={@help_text} />
      <%!-- The focus stays in the field, so nothing else would say that the code was wrong. --%>
      <div class="lui-code-errors" aria-live="polite">
        <Shared.field_footer :if={@invalid?} id={@ref} errors={@errors} help_text={nil} />
      </div>
    </div>
    """
  end

  def input(%{type: "hidden"} = assigns) do
    ~H"""
    <input type="hidden" id={@id} name={@name} value={@value} disabled={@disabled} {@rest} />
    """
  end

  def input(%{suggestions: list, id: nil} = assigns) when is_list(list),
    do: assigns |> Shared.put_id(nil, "input") |> input()

  def input(assigns), do: assigns |> assign(ref: assigns.id, raw: false) |> render_input()

  # Private so the money clause can hand over `raw` and `ref`: re-entering the
  # public `input/1` would drop them as undeclared assigns.
  defp render_input(assigns) do
    assigns = Shared.assign_errors(assigns)

    ~H"""
    <div class={Class.merge(["lui-field", @class])} data-size={@size || "md"} data-mono={@mono}>
      <.label :if={@label} for={@id} sublabel={@sublabel}>{@label}</.label>
      <p :if={@description} id={@ref && "#{@ref}-description"} class="lui-description">
        {@description}
      </p>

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
            list={@suggestions && "#{@id}-suggestions"}
            aria-label={!@ref && @label}
            aria-invalid={@invalid? && "true"}
            {Shared.described(@ref, @errors, @description, @help_text, @rest)}
            {@rest}
          />
          <datalist :if={@suggestions} id={"#{@id}-suggestions"}>
            <option :for={text <- @suggestions} value={text} />
          </datalist>
          <input :if={@raw} type="hidden" name={@name} value={@raw} disabled={@disabled} />
          <span :for={slot <- @inner_suffix} class="lui-inner-affix">{render_slot(slot)}</span>
        </div>

        <span :for={slot <- @outer_suffix} class="lui-outer-affix">{render_slot(slot)}</span>
      </div>

      <Shared.field_footer id={@ref} errors={@errors} help_text={@help_text} />
    </div>
    """
  end

  @doc """
  A group of related fields: a legend, one description line, fields on one gap.

      <.form_group legend="Billing address" columns={2}>
        <.input field={@form[:city]} label="City" />
        <.input field={@form[:postcode]} label="Postcode" />
      </.form_group>
  """
  attr(:legend, :string, default: nil, doc: "Group heading (a `legend`).")
  attr(:description, :string, default: nil, doc: "One line under the legend.")
  attr(:columns, :integer, default: 1, values: [1, 2], doc: "Fields per row when wide.")
  attr(:class, :any, default: nil, doc: "Extra classes merged onto the root element.")
  attr(:rest, :global, doc: "Arbitrary HTML/`phx-*` attributes passed through.")
  slot(:inner_block, required: true, doc: "The group's `input`s, `select`s, `textarea`s.")

  def form_group(assigns) do
    ~H"""
    <fieldset class={Class.merge(["lui-form-group", @class])} data-columns={@columns || 1} {@rest}>
      <legend :if={@legend} class="lui-form-group-legend">{@legend}</legend>
      <p :if={@description} class="lui-description">{@description}</p>
      <div class="lui-form-group-fields">{render_slot(@inner_block)}</div>
    </fieldset>
    """
  end

  @doc """
  The form's action row, right-aligned. When people stay on the page after saving, give the
  button `saved`, and it says so itself.

      <.form_actions>
        <.button variant="ghost" type="button" phx-click="cancel">Cancel</.button>
        <.button variant="solid">Save</.button>
      </.form_actions>
  """
  attr(:class, :any, default: nil, doc: "Extra classes merged onto the root element.")
  attr(:rest, :global, doc: "Arbitrary HTML/`phx-*` attributes passed through.")
  slot(:inner_block, required: true, doc: "Cancel (ghost) then the ONE primary submit.")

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
  @doc "Fills the `%{count}` style placeholders of a changeset error. The default translator."
  def translate_error({msg, opts}) do
    Enum.reduce(opts, msg, fn {key, value}, acc ->
      String.replace(acc, "%{#{key}}", fn _ -> to_string(value) end)
    end)
  end

  def translate_error(msg) when is_binary(msg), do: msg
end
