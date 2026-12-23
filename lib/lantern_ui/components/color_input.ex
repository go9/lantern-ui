defmodule LanternUI.Components.ColorInput do
  @moduledoc """
  A color: its hex value to type or paste, beside a swatch that opens the browser's picker.

  It posts `#rrggbb`, or `""` when it is empty. The browser refuses to submit anything else, but
  `phx-change` also sends what is half typed, so validate the format on the server too.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Components.Form
  alias LanternUI.Shared

  @sizes ~w(xs sm md lg xl)

  @doc """
  A form `field`, or `name` and `value`.

      <.color_input field={@form[:brand]} label="Brand color" />
      <.color_input name="theme[primary]" value="#4f46e5" aria-label="Primary" />
  """
  attr(:id, :any, default: nil, doc: "Element id; derived from field when omitted.")
  attr(:name, :any, default: nil, doc: "Form input name; derived from field when omitted.")
  attr(:value, :any, default: nil, doc: "A `#rrggbb` color, or nothing.")
  attr(:label, :string, default: nil, doc: "Primary label above the control.")
  attr(:sublabel, :string, default: nil, doc: "Secondary label line under the primary label.")
  attr(:description, :string, default: nil, doc: "Helper text under the label stack.")

  attr(:help_text, :string,
    default: nil,
    doc: "Trailing help line under the field when no errors."
  )

  attr(:errors, :list, default: [], doc: "Validation messages; derived from field when used.")
  attr(:size, :string, default: "md", values: @sizes, doc: "Control density / type scale.")
  attr(:class, :any, default: nil, doc: "Extra classes merged onto the root element.")

  attr(:field, Phoenix.HTML.FormField,
    default: nil,
    doc: "Form field; derives id, name, value, and errors."
  )

  attr(:disabled, :boolean, default: false, doc: "Render disabled and non-interactive.")

  attr(:rest, :global,
    include: ~w(autofocus required form list),
    doc: "Arbitrary HTML/`phx-*` attributes for the text input; `list` goes to the picker."
  )

  def color_input(%{field: %Phoenix.HTML.FormField{}} = assigns),
    do: assigns |> Shared.assign_field() |> color_input()

  def color_input(assigns) do
    assigns =
      assigns
      |> Shared.assign_errors()
      # References need an id that stays: a generated one changes when its text does.
      |> assign(:ref, assigns.id)
      |> Shared.put_id(assigns.id, "color")
      |> assign(:value, to_string(assigns.value))

    ~H"""
    <div class={Class.merge(["lui-field", @class])} data-size={@size || "md"}>
      <Form.label :if={@label} for={@id} sublabel={@sublabel}>{@label}</Form.label>
      <p :if={@description} id={@ref && "#{@ref}-description"} class="lui-description">
        {@description}
      </p>

      <%!-- A click on a label goes to its first control: anywhere but in the text opens the picker. --%>
      <label
        class="lui-input-wrap lui-color-wrap"
        data-invalid={@invalid? || nil}
        data-disabled={@disabled || nil}
        aria-disabled={@disabled && "true"}
      >
        <input
          type="color"
          value={if @value =~ ~r/^#[[:xdigit:]]{6}$/, do: @value, else: "#000000"}
          disabled={@disabled}
          list={@rest[:list]}
          class="lui-color-swatch"
          aria-label={@label || @rest[:"aria-label"] || @name}
        />
        <input
          type="text"
          id={@id}
          name={@name}
          value={@value}
          disabled={@disabled}
          class="lui-input lui-color-hex"
          phx-hook="LanternColor"
          pattern="#[0-9A-Fa-f]{6}"
          placeholder="#rrggbb"
          maxlength="7"
          spellcheck="false"
          autocomplete="off"
          aria-label={!@ref && @label}
          aria-invalid={@invalid? && "true"}
          {Shared.described(@ref, @errors, @description, @help_text, @rest)}
          {Map.delete(@rest, :list)}
        />
      </label>

      <Shared.field_footer id={@ref} errors={@errors} help_text={@help_text} />
    </div>
    """
  end
end
