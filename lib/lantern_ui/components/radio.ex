defmodule LanternUI.Components.Radio do
  @moduledoc """
  One choice out of a few, as a list or as cards. Called as `<.radio>`.

  When nothing is chosen the form sends `""`, so a required field shows its error on submit.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Shared

  @doc """
  A form `field`, or `name` and `value`, with one `radio` slot for each option.

      <.radio field={@form[:plan]} label="Plan">
        <:radio value="basic" label="Basic" />
        <:radio value="pro" label="Pro" sublabel="Popular" />
      </.radio>

      <.radio name="tier" value={@tier} variant="cards" label="Tier">
        <:radio value="free" label="Free" description="Hobby projects" />
        <:radio value="team" label="Team" description="Collaboration" />
      </.radio>
  """
  attr(:id, :any, default: nil, doc: "Element id; derived from field or name when omitted.")
  attr(:name, :string, default: nil, doc: "Shared radio name; derived from field when omitted.")
  attr(:value, :any, default: nil, doc: "Currently selected option value.")
  attr(:label, :string, default: nil, doc: "Group label above the options.")
  attr(:sublabel, :string, default: nil, doc: "Secondary line under the group label.")
  attr(:description, :string, default: nil, doc: "Helper text under the group label.")
  attr(:errors, :list, default: [], doc: "Validation messages; derived from field when used.")

  attr(:variant, :string,
    default: "list",
    values: ~w(list cards),
    doc: "list is compact radios; cards is selectable panels."
  )

  attr(:class, :any, default: nil, doc: "Extra classes merged onto the root element.")

  attr(:field, Phoenix.HTML.FormField,
    default: nil,
    doc: "Form field; derives id, name, value, and errors."
  )

  attr(:disabled, :boolean, default: false, doc: "Render disabled and non-interactive.")

  attr(:controlled, :boolean,
    default: false,
    doc: "Server-driven value: `value` is truth, patches flow into the machine."
  )

  attr(:on_change, :string,
    default: nil,
    doc: "Server event pushed on pick (`lantern:radio:set-value` replies)."
  )

  attr(:on_change_client, :string,
    default: nil,
    doc: "Bubbling DOM CustomEvent dispatched on pick."
  )

  attr(:rest, :global, doc: "Arbitrary HTML/`phx-*` attributes passed through.")

  slot :radio,
    required: true,
    doc: "One option. What you put inside it shows after the label." do
    attr(:value, :any, required: true, doc: "Option value submitted when selected.")
    attr(:label, :string, doc: "Primary label for this option.")
    attr(:sublabel, :string, doc: "Secondary label for this option.")
    attr(:description, :string, doc: "Helper text under this option's labels.")
    attr(:disabled, :boolean, doc: "Disable this option only.")
  end

  def radio(%{field: %Phoenix.HTML.FormField{}} = assigns),
    do: assigns |> Shared.assign_field() |> radio()

  def radio(assigns) do
    assigns =
      assigns
      |> Shared.assign_errors()
      # References need an id that stays: a generated one changes when its text does.
      |> assign(:ref, assigns.id || assigns.name)
      |> Shared.put_id(assigns.id || assigns.name, "radio")

    ~H"""
    <fieldset
      id={@id}
      class={Class.merge(["lui-radio-group", @class])}
      data-scope="radio-group"
      data-part="root"
      data-variant={@variant}
      data-disabled={@disabled || nil}
      data-invalid={@invalid? || nil}
      phx-hook="LanternRadio"
      phx-mounted={Shared.ignore_zag_attrs("radio-group")}
      data-zag
      data-name={@name}
      data-controlled={@controlled || nil}
      data-value={if @controlled, do: to_string(@value)}
      data-default-value={unless @controlled, do: to_string(@value)}
      data-on-change={@on_change}
      data-on-change-client={@on_change_client}
      aria-describedby={
        Shared.describedby(@ref, @errors, @description, nil, @rest[:"aria-describedby"])
      }
      {@rest}
    >
      <legend :if={@label} class="lui-radio-legend">
        {@label}
        <span :if={@sublabel} class="lui-sublabel">{@sublabel}</span>
      </legend>
      <p :if={@description} id={@ref && "#{@ref}-description"} class="lui-description">
        {@description}
      </p>
      <input :if={@name} type="hidden" name={@name} value="" disabled={@disabled} />

      <label
        :for={{opt, index} <- Enum.with_index(@radio)}
        class="lui-radio"
        data-scope="radio-group"
        data-part="item"
        data-value={to_string(opt[:value])}
        data-disabled-item={@disabled || opt[:disabled] || nil}
        data-disabled={@disabled || opt[:disabled] || nil}
      >
        <input
          type="radio"
          id={"#{@id}-#{index}"}
          name={@name}
          value={to_string(opt[:value])}
          checked={to_string(opt[:value]) == to_string(@value)}
          disabled={@disabled || opt[:disabled]}
          class="lui-radio-input"
          aria-invalid={@invalid? && "true"}
        />
        <span
          class="lui-radio-dot"
          data-scope="radio-group"
          data-part="item-control"
          aria-hidden="true"
        ></span>
        <span :if={opt[:label]} class="lui-radio-texts">
          <span class="lui-radio-label">
            {opt[:label]}
            <span :if={opt[:sublabel]} class="lui-sublabel">{opt[:sublabel]}</span>
          </span>
          <span :if={opt[:description]} class="lui-radio-desc">{opt[:description]}</span>
        </span>
        {opt[:inner_block] && render_slot(opt)}
      </label>

      <Shared.field_footer id={@ref} errors={@errors} help_text={nil} />
    </fieldset>
    """
  end
end
