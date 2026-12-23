defmodule LanternUI.Components.Checkbox do
  @moduledoc """
  A checkbox with its label and errors. `<.input type="checkbox">` renders it too.

  A hidden input sends `unchecked_value` when the box is off, so the server always gets
  the field.

  Several boxes that ask one question share a `name` that ends in `[]`, inside a `form_group`.
  Then only the ticked values are sent. The empty value lets the person untick the last one;
  Ecto drops it from the list:

      <.form_group legend="Topics">
        <input type="hidden" name={@form[:topics].name <> "[]"} value="" />
        <.checkbox
          :for={topic <- @topics}
          id={"topic-" <> topic}
          name={@form[:topics].name <> "[]"}
          checked_value={topic}
          checked={topic in @form[:topics].value}
          label={topic}
        />
      </.form_group>
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Shared

  @doc """
  A form `field`, or `name` and `checked`.

      <.checkbox field={@form[:accept]} label="Accept the terms" />
      <.checkbox name="notify" checked={@notify} label="Email me" description="Once a day." />
  """
  attr(:id, :any, default: nil, doc: "Element id; derived from field when omitted.")
  attr(:name, :string, default: nil, doc: "Form input name; derived from field when omitted.")
  attr(:value, :any, default: nil, doc: "Current value used to derive checked state.")

  attr(:checked, :boolean,
    default: nil,
    doc: "Force checked state; else compares value to checked_value."
  )

  attr(:indeterminate, :boolean,
    default: nil,
    doc: "Show a dash, for a box that stands for a list of which some are on. Looks only."
  )

  attr(:checked_value, :any, default: "true", doc: "Value submitted when the box is checked.")

  attr(:unchecked_value, :any,
    default: "false",
    doc: "Sent when the box is off. A name that ends in `[]` sends nothing then."
  )

  attr(:label, :string, default: nil, doc: "Primary label text beside the control.")
  attr(:sublabel, :string, default: nil, doc: "Secondary label line under the primary label.")
  attr(:description, :string, default: nil, doc: "Helper text under the label stack.")
  attr(:errors, :list, default: [], doc: "Validation messages; derived from field when used.")
  attr(:class, :any, default: nil, doc: "Extra classes merged onto the root element.")

  attr(:field, Phoenix.HTML.FormField,
    default: nil,
    doc: "Form field; derives id, name, value, and errors."
  )

  attr(:disabled, :boolean, default: false, doc: "Render disabled and non-interactive.")

  attr(:rest, :global,
    include: ~w(autofocus form required),
    doc: "Arbitrary HTML/`phx-*` attributes passed through."
  )

  def checkbox(%{field: %Phoenix.HTML.FormField{}} = assigns),
    do: assigns |> Shared.assign_field() |> checkbox()

  def checkbox(%{id: nil, indeterminate: some?} = assigns) when is_boolean(some?),
    do: assigns |> Shared.put_id(nil, "checkbox") |> checkbox()

  def checkbox(assigns) do
    assigns =
      assigns
      |> Shared.assign_errors()
      |> assign(
        :checked,
        Shared.checked?(assigns.checked, assigns.value, assigns.checked_value || "true")
      )

    ~H"""
    <div class={Class.merge(["lui-checkbox-field", @class])}>
      <label class="lui-checkbox-row" data-disabled={@disabled}>
        <input
          :if={!list?(@name)}
          type="hidden"
          name={@name}
          value={to_string(@unchecked_value || "false")}
          disabled={@disabled}
          form={@rest[:form]}
        />
        <input
          type="checkbox"
          id={@id}
          name={@name}
          value={to_string(@checked_value || "true")}
          checked={@checked}
          disabled={@disabled}
          class="lui-checkbox"
          data-indeterminate={@indeterminate}
          phx-hook={is_boolean(@indeterminate) && "LanternCheckbox"}
          aria-invalid={@invalid? && "true"}
          {Shared.described(@id, @errors, nil, nil, @rest)}
          {@rest}
        />
        <span :if={@label || @description} class="lui-checkbox-label">
          {@label}
          <span :if={@sublabel} class="lui-sublabel">{@sublabel}</span>
          <span :if={@description} class="lui-description">{@description}</span>
        </span>
      </label>
      <Shared.field_footer id={@id} errors={@errors} help_text={nil} />
    </div>
    """
  end

  @doc """
  Several boxes that together are one list in the form. A `field`, or `name` and `value`:

      <.checkbox_group field={@form[:scopes]} label="What the key may do">
        <:checkbox value="read" label="Read" description="See orders and customers." />
        <:checkbox value="write" label="Write" description="Change orders." />
      </.checkbox_group>

  The form sends a list with the values that are on. With none it sends `[""]`, which Ecto takes
  as an empty list. For a few short words there is `toggle_group`.
  """
  attr(:field, Phoenix.HTML.FormField,
    default: nil,
    doc: "Form field; derives id, name, value, and errors."
  )

  attr(:id, :any, default: nil, doc: "Element id; derived from field when omitted.")
  attr(:name, :string, default: nil, doc: "Name in the form, without `[]`.")
  attr(:value, :list, default: nil, doc: "The values that are on.")
  attr(:label, :string, default: nil, doc: "Label above the boxes, and name of the group.")
  attr(:description, :string, default: nil, doc: "Helper text under the label.")
  attr(:errors, :list, default: [], doc: "Validation messages; derived from field when used.")
  attr(:disabled, :boolean, default: false, doc: "Render disabled and non-interactive.")
  attr(:class, :any, default: nil, doc: "Extra classes merged onto the root element.")
  attr(:rest, :global, doc: "Arbitrary HTML/`phx-*` attributes passed through.")

  slot :checkbox, required: true, doc: "One box. What you put inside it shows after the label." do
    attr(:value, :any, required: true, doc: "Sent when it is on.")
    attr(:label, :string, doc: "Text beside the box.")
    attr(:sublabel, :string, doc: "Secondary label.")
    attr(:description, :string, doc: "Helper text under the label.")
    attr(:disabled, :boolean, doc: "Disable this box only.")
  end

  def checkbox_group(%{field: %Phoenix.HTML.FormField{}} = assigns),
    do: assigns |> Shared.assign_field() |> checkbox_group()

  def checkbox_group(assigns) do
    on = assigns.value |> List.wrap() |> Enum.map(&to_string/1)
    assigns = assigns |> Shared.assign_errors() |> assign(:on, on)

    ~H"""
    <fieldset
      id={@id}
      class={Class.merge(["lui-radio-group", @class])}
      {Shared.described(@id, @errors, @description, nil, @rest)}
      {@rest}
    >
      <legend :if={@label} class="lui-label">{@label}</legend>
      <p :if={@description} id={@id && "#{@id}-description"} class="lui-description">
        {@description}
      </p>
      <input type="hidden" name={"#{@name}[]"} value="" disabled={@disabled} />
      <div :for={{box, index} <- Enum.with_index(@checkbox)} class="lui-checkbox-group-item">
        <.checkbox
          id={@id && "#{@id}-#{index}"}
          name={"#{@name}[]"}
          checked_value={box.value}
          checked={to_string(box.value) in @on}
          label={box[:label]}
          sublabel={box[:sublabel]}
          description={box[:description]}
          disabled={!!(@disabled || box[:disabled])}
        />
        {box[:inner_block] && render_slot(box)}
      </div>
      <Shared.field_footer id={@id} errors={@errors} help_text={nil} />
    </fieldset>
    """
  end

  @doc false
  # `tags[]` is one of several boxes: each posts its value when it is ticked, and else nothing.
  def list?(name), do: String.ends_with?(to_string(name), "[]")
end
