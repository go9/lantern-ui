defmodule LanternUI.Components.Checkbox do
  @moduledoc """
  Checkbox with label, description, and error states.

      <.checkbox field={@form[:accept]} label="Accept the terms" />
      <.checkbox name="notify" checked={@notify} label="Email me" description="At most one per day." />

  Attrs: `field`/`name`/`checked`,
  `checked_value`/`unchecked_value`, `label`/`sublabel`/`description`,
  `errors`.
  A hidden input submits `unchecked_value` when the box is unchecked, so forms
  always receive the param. (`checkbox_group/1` is not yet implemented.)
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Components.Form
  alias LanternUI.Shared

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
  attr(:rest, :global, doc: "Arbitrary HTML/`phx-*` attributes passed through.")

  def checkbox(%{field: %Phoenix.HTML.FormField{}} = assigns),
    do: assigns |> Shared.assign_field() |> checkbox()

  def checkbox(%{id: nil, indeterminate: some?} = assigns) when is_boolean(some?),
    do: assigns |> Shared.put_id(nil, "checkbox") |> checkbox()

  def checkbox(assigns) do
    assigns =
      assigns
      |> assign(:invalid?, assigns.errors != [])
      |> then(fn a ->
        if is_nil(a.checked),
          do: assign(a, :checked, to_string(a.value) == to_string(a.checked_value)),
          else: a
      end)

    ~H"""
    <div class={Class.merge(["lui-checkbox-field", @class])}>
      <label class="lui-checkbox-row" data-disabled={@disabled}>
        <input type="hidden" name={@name} value={to_string(@unchecked_value)} disabled={@disabled} />
        <input
          type="checkbox"
          id={@id}
          name={@name}
          value={to_string(@checked_value)}
          checked={@checked}
          disabled={@disabled}
          class="lui-checkbox"
          data-indeterminate={@indeterminate}
          phx-hook={is_boolean(@indeterminate) && "LanternCheckbox"}
          aria-invalid={@invalid? && "true"}
          aria-describedby={@invalid? && @id && "#{@id}-error"}
          {@rest}
        />
        <span :if={@label} class="lui-checkbox-label">
          {@label}
          <span :if={@sublabel} class="lui-sublabel">{@sublabel}</span>
          <span :if={@description} class="lui-checkbox-desc">{@description}</span>
        </span>
      </label>
      <Form.error :for={msg <- @errors} id={@id && "#{@id}-error"}>{msg}</Form.error>
    </div>
    """
  end
end
