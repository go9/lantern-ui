defmodule LanternUI.Components.Checkbox do
  @moduledoc """
  A checkbox with its label and errors. `<.input type="checkbox">` renders it too.

  A hidden input sends `unchecked_value` when the box is off, so the server always gets
  the field. Put several in a `form_group` to ask one question.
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

  attr(:checked_value, :any, default: "true", doc: "Value submitted when the box is checked.")

  attr(:unchecked_value, :any,
    default: "false",
    doc: "Hidden input value submitted when unchecked."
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
          type="hidden"
          name={@name}
          value={to_string(@unchecked_value)}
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
          aria-invalid={@invalid? && "true"}
          aria-describedby={Shared.describedby(@id, @errors, nil, nil, @rest[:"aria-describedby"])}
          {@rest}
        />
        <span :if={@label || @description} class="lui-checkbox-label">
          {@label}
          <span :if={@sublabel} class="lui-sublabel">{@sublabel}</span>
          <span :if={@description} class="lui-checkbox-desc">{@description}</span>
        </span>
      </label>
      <Shared.field_footer id={@id} errors={@errors} help_text={nil} />
    </div>
    """
  end
end
