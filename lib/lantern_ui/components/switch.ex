defmodule LanternUI.Components.Switch do
  @moduledoc """
  A switch for a setting that acts at once. Where there is a Save button, use `checkbox/1`.

  A hidden input sends `unchecked_value` when the switch is off, so the server always gets
  the field.

  With `controlled`, the switch moves only when the server changes `checked`, and each
  click is sent to `on_change`.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Components.Form
  alias LanternUI.Shared

  @doc """
  A form `field`, or `name` and `checked`.

      <.switch field={@form[:notifications]} label="Notifications" />
      <.switch name="public" checked={@public} label="Public page" on_change="public" controlled />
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

  attr(:controlled, :boolean,
    default: false,
    doc: "Server-driven checked state: `checked` is truth, patches flow into the machine."
  )

  attr(:on_change, :string,
    default: nil,
    doc: "Server event pushed on toggle (`lantern:switch:set-checked` replies)."
  )

  attr(:on_change_client, :string,
    default: nil,
    doc: "Bubbling DOM CustomEvent dispatched on toggle."
  )

  attr(:rest, :global,
    include: ~w(autofocus form required),
    doc: "Arbitrary HTML/`phx-*` attributes passed through."
  )

  def switch(%{field: %Phoenix.HTML.FormField{}} = assigns),
    do: assigns |> Shared.assign_field() |> switch()

  def switch(assigns) do
    assigns =
      assigns
      |> Shared.assign_errors()
      |> assign(
        :checked,
        Shared.checked?(assigns.checked, assigns.value, assigns.checked_value || "true")
      )
      # References need an id that stays: a generated one changes when its text does.
      |> assign(:ref, assigns.id)
      |> Shared.put_id(:input_id, assigns.id, "switch")
      |> then(&assign(&1, :checked_json, Jason.encode!(!!&1.checked)))

    ~H"""
    <div
      id={"#{@input_id}-switch"}
      class={Class.merge(["lui-switch-field", @class])}
      phx-hook="LanternSwitch"
      phx-mounted={Shared.ignore_zag_attrs("switch")}
      data-zag
      data-input-id={@input_id}
      data-controlled={@controlled || nil}
      data-value={if @controlled, do: @checked_json}
      data-default-value={unless @controlled, do: @checked_json}
      data-disabled={@disabled || nil}
      data-invalid={@invalid? || nil}
      data-on-change={@on_change}
      data-on-change-client={@on_change_client}
    >
      <div class="lui-switch-row">
        <label
          class="lui-switch"
          data-scope="switch"
          data-part="root"
          data-size={@size}
          data-color={@color}
          data-disabled={@disabled || nil}
        >
          <input
            type="hidden"
            name={@name}
            value={to_string(@unchecked_value)}
            disabled={@disabled}
            form={@rest[:form]}
          />
          <input
            type="checkbox"
            id={@input_id}
            name={@name}
            value={to_string(@checked_value || "true")}
            checked={@checked}
            disabled={@disabled}
            class="lui-switch-input"
            aria-labelledby={@ref && @label && "#{@ref}-label"}
            aria-invalid={@invalid? && "true"}
            aria-describedby={
              Shared.describedby(@ref, @errors, @description, nil, @rest[:"aria-describedby"])
            }
            {@rest}
          />
          <span class="lui-switch-track" data-scope="switch" data-part="control" aria-hidden="true">
            <span class="lui-switch-thumb" data-scope="switch" data-part="thumb"></span>
          </span>
        </label>
        <Form.label
          :if={@label}
          id={@ref && "#{@ref}-label"}
          for={@input_id}
          sublabel={@sublabel}
          class="lui-switch-label"
        >
          {@label}
        </Form.label>
      </div>
      <p :if={@description} id={@ref && "#{@ref}-description"} class="lui-description">
        {@description}
      </p>
      <Shared.field_footer id={@ref} errors={@errors} help_text={nil} />
    </div>
    """
  end
end
