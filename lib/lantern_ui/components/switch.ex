defmodule LanternUI.Components.Switch do
  @moduledoc """
  Toggle switch for binary settings.

      <.switch field={@form[:notifications]} label="Enable notifications" />
      <.switch name="dark" checked={@dark} label="Dark mode" size="sm" color="accent" />

  A hidden input always submits `unchecked_value` so forms receive a param even
  when the switch is off.

  The toggle is Zag-driven (a `@zag-js/switch` state machine, loaded on
  demand): the hook root carries `data-zag` plus `data-scope="switch"` /
  `data-part` anatomy, and Zag owns checked state, keyboard, and ARIA while
  the native inputs stay the form surface. Styling stays `lui-*` tokens.
  Two modes:

    * client (default) — Zag owns the value from the initial `checked`.
    * server-driven (`controlled`) — the server value (`checked`) is truth;
      toggles flow out through `on_change`, patches flow in.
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
    doc: "Force on/off; else compares value to checked_value."
  )

  attr(:checked_value, :any, default: "true", doc: "Value submitted when the switch is on.")
  attr(:unchecked_value, :any, default: "false", doc: "Hidden input value submitted when off.")
  attr(:label, :string, default: nil, doc: "Primary label text beside the switch.")
  attr(:sublabel, :string, default: nil, doc: "Secondary label line under the primary label.")
  attr(:description, :string, default: nil, doc: "Helper text under the label stack.")
  attr(:errors, :list, default: [], doc: "Validation messages; derived from field when used.")
  attr(:size, :string, default: "md", values: ~w(sm md lg), doc: "Track and thumb size.")
  attr(:color, :string, default: "accent", doc: "On-state track color token.")
  attr(:class, :any, default: nil, doc: "Extra classes merged onto the root element.")

  attr(:field, Phoenix.HTML.FormField,
    default: nil,
    doc: "Form field; derives id, name, value, and errors."
  )

  attr(:disabled, :boolean, default: false, doc: "Render disabled and non-interactive.")

  attr(:disabled_reason, :string, default: nil, doc: "Why it is `disabled`, under the label.")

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
    include: ~w(form phx-change phx-target phx-click),
    doc: "Arbitrary HTML/`phx-*` attributes passed through."
  )

  def switch(%{field: %Phoenix.HTML.FormField{}} = assigns),
    do: assigns |> Shared.assign_field() |> switch()

  def switch(assigns) do
    assigns =
      assigns
      |> assign(:invalid?, assigns.errors != [])
      |> assign(:reason, if(assigns.disabled, do: assigns.disabled_reason))
      |> then(fn a ->
        if is_nil(a.checked),
          do: assign(a, :checked, to_string(a.value) == to_string(a.checked_value)),
          else: a
      end)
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
          <input type="hidden" name={@name} value={to_string(@unchecked_value)} disabled={@disabled} />
          <input
            type="checkbox"
            id={@input_id}
            name={@name}
            value={to_string(@checked_value)}
            checked={@checked}
            disabled={@disabled}
            class="lui-switch-input"
            aria-invalid={@invalid? && "true"}
            aria-describedby={
              case {@reason, @invalid?} do
                {nil, false} -> nil
                {nil, true} -> "#{@input_id}-error"
                {_, false} -> "#{@input_id}-reason"
                {_, true} -> "#{@input_id}-reason #{@input_id}-error"
              end
            }
            {@rest}
          />
          <span class="lui-switch-track" data-scope="switch" data-part="control" aria-hidden="true">
            <span class="lui-switch-thumb" data-scope="switch" data-part="thumb"></span>
          </span>
        </label>
        <Form.label :if={@label} for={@input_id} sublabel={@sublabel} class="lui-switch-label">
          {@label}
        </Form.label>
      </div>
      <p :if={@description} class="lui-description">{@description}</p>
      <p :if={@reason} id={"#{@input_id}-reason"} class="lui-description">{@reason}</p>
      <Form.error :for={msg <- @errors} id={@input_id && "#{@input_id}-error"}>{msg}</Form.error>
    </div>
    """
  end
end
