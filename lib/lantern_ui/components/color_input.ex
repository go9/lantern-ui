defmodule LanternUI.Components.ColorInput do
  @moduledoc """
  A color: its hex value to type or paste, beside a swatch that opens the browser's picker.

  It posts the text as it is, `""` when it is empty, so validate the format on the server.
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
  attr(:value, :any, default: nil, doc: "A hex color such as `#4f46e5`, or nothing.")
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
      |> assign(:value, to_string(assigns.value))

    ~H"""
    <div class={Class.merge(["lui-field", @class])} data-size={@size || "md"}>
      <Form.label :if={@label} for={@id} sublabel={@sublabel}>{@label}</Form.label>
      <p :if={@description} id={@id && "#{@id}-description"} class="lui-description">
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
          value={String.replace(@value, ~r/^#(.)(.)(.)$/, "#\\1\\1\\2\\2\\3\\3")}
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
          placeholder="#rrggbb"
          spellcheck="false"
          autocomplete="off"
          aria-label={!@id && @label}
          aria-invalid={@invalid? && "true"}
          {Shared.described(@id, @errors, @description, @help_text, @rest)}
          {Map.delete(@rest, :list)}
        />
      </label>

      <Shared.field_footer id={@id} errors={@errors} help_text={@help_text} />
    </div>
    """
  end
end
