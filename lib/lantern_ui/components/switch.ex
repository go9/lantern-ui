defmodule LanternUI.Components.Switch do
  @moduledoc """
  A switch for a setting that is on or off, saved at once or with the form around it. To choose
  several from a list, or for "I agree", use `checkbox/1`.

  A hidden input sends `unchecked_value` when the switch is off, so the server always gets
  the field.

  In a form, `phx-change` hears about it. Outside one, use `phx-click`: the event has the
  `value` when the switch is on, and no `value` when it is off.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Components.Form
  alias LanternUI.Shared

  @doc """
  A form `field`, or `name` and `checked`.

      <.switch field={@form[:notifications]} label="Notifications" />
      <.switch name="public" checked={@public} label="Public page" phx-click="public" />
  """
  attr(:id, :any, default: nil, doc: "Element id; derived from field when omitted.")
  attr(:name, :string, default: nil, doc: "Form input name; derived from field when omitted.")
  attr(:value, :any, default: nil, doc: "Current value used to derive checked state.")

  attr(:checked, :boolean,
    default: nil,
    doc: "Force on/off; else compares value to checked_value."
  )

  attr(:checked_value, :any, default: "true", doc: "Value submitted when the switch is on.")
  attr(:unchecked_value, :any, default: "false", doc: "Hidden input value submitted when off.")
  attr(:label, :string, default: nil, doc: "Primary label text beside the switch.")
  attr(:sublabel, :string, default: nil, doc: "Secondary label line under the primary label.")
  attr(:description, :string, default: nil, doc: "Helper text under the label stack.")
  attr(:errors, :list, default: [], doc: "Validation messages; derived from field when used.")
  attr(:size, :string, default: "md", values: ~w(sm md lg), doc: "Track and thumb size.")

  attr(:color, :string,
    default: "accent",
    values: ~w(primary accent info success warning danger),
    doc: "Color of the track when on."
  )

  attr(:class, :any, default: nil, doc: "Extra classes merged onto the root element.")

  attr(:field, Phoenix.HTML.FormField,
    default: nil,
    doc: "Form field; derives id, name, value, and errors."
  )

  attr(:disabled, :boolean, default: false, doc: "Render disabled and non-interactive.")

  attr(:disabled_reason, :string,
    default: nil,
    doc: "Why it is `disabled`. Shows after the `description`."
  )

  attr(:rest, :global,
    include: ~w(autofocus form required),
    doc: "Arbitrary HTML/`phx-*` attributes passed through."
  )

  def switch(%{field: %Phoenix.HTML.FormField{}} = assigns),
    do: assigns |> Shared.assign_field() |> switch()

  def switch(assigns) do
    reason = if assigns.disabled, do: assigns.disabled_reason
    notes = Enum.filter([assigns.description, reason], & &1)

    assigns =
      assigns
      |> assign(:description, if(notes != [], do: Enum.join(notes, " ")))
      |> Shared.assign_errors()
      |> assign(
        :checked,
        Shared.checked?(assigns.checked, assigns.value, assigns.checked_value || "true")
      )
      # References need an id that stays: a generated one changes when its text does.
      |> assign(:ref, assigns.id)
      |> Shared.put_id(:input_id, assigns.id, "switch")

    ~H"""
    <div
      class={Class.merge(["lui-switch-field", @class])}
      data-size={@size || "md"}
      data-disabled={@disabled || nil}
      data-invalid={@invalid? || nil}
    >
      <label class="lui-switch" style={"--lui-c: var(--lantern-#{@color || "accent"})"}>
        <input
          type="hidden"
          name={@name}
          value={to_string(@unchecked_value || "false")}
          disabled={@disabled}
          form={@rest[:form]}
        />
        <input
          type="checkbox"
          role="switch"
          id={@input_id}
          name={@name}
          value={to_string(@checked_value || "true")}
          checked={@checked}
          disabled={@disabled}
          class="lui-switch-input"
          aria-labelledby={@ref && @label && "#{@ref}-label"}
          aria-invalid={@invalid? && "true"}
          {Shared.described(@ref, @errors, @description, nil, @rest)}
          {@rest}
        />
        <span class="lui-switch-track" aria-hidden="true"><span class="lui-switch-thumb"></span></span>
      </label>
      <div :if={@label || @description || @invalid?} class="lui-switch-texts">
        <Form.label
          :if={@label}
          id={@ref && "#{@ref}-label"}
          for={@input_id}
          sublabel={@sublabel}
          class="lui-switch-label"
        >
          {@label}
        </Form.label>
        <p :if={@description} id={@ref && "#{@ref}-description"} class="lui-description">
          {@description}
        </p>
        <Shared.field_footer id={@ref} errors={@errors} help_text={nil} />
      </div>
    </div>
    """
  end

  @doc """
  A line with a switch that has fields of its own, such as the opening hours of a day. While it
  is off, a word stands in their place:

      <.form for={@form} id="hours" phx-submit="save">
        <.inputs_for :let={day} field={@form[:hours]}>
          <.switch_row field={day[:open]} label={day[:name].value} off="Closed">
            <.input field={day[:from]} type="time" aria-label="From" />
            <.input field={day[:to]} type="time" aria-label="To" />
          </.switch_row>
        </.inputs_for>
      </.form>

  The browser hides and shows them, so there is no event for it. The form sends them also while
  they are hidden, and nothing that people typed is lost. For the same reason they cannot be
  `required`: check them on the server when the switch is on.
  """
  attr(:field, Phoenix.HTML.FormField, default: nil, doc: "Form field of the switch.")
  attr(:id, :any, default: nil, doc: "Element id of the switch; derived from field when omitted.")
  attr(:name, :string, default: nil, doc: "Form name; derived from field when omitted.")
  attr(:checked, :boolean, default: nil, doc: "On or off, without a `field`.")
  attr(:label, :string, required: true, doc: "Text beside the switch.")
  attr(:off, :string, default: nil, doc: "What to say while it is off.")
  attr(:disabled, :boolean, default: false, doc: "Nobody can press the switch.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML attributes.")
  slot(:inner_block, required: true, doc: "The fields.")

  def switch_row(assigns) do
    ~H"""
    <div class={Class.merge(["lui-switch-row", @class])} {@rest}>
      <.switch
        field={@field}
        id={@id}
        name={@name}
        checked={@checked}
        label={@label}
        disabled={@disabled}
      />
      <span :if={@off} class="lui-switch-row-off">{@off}</span>
      <div class="lui-switch-row-fields">{render_slot(@inner_block)}</div>
    </div>
    """
  end
end
