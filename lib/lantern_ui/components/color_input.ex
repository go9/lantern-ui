defmodule LanternUI.Components.ColorInput do
  @moduledoc """
  The browser's color picker as a swatch, with its hex value beside it.

  The swatch is a native `<input type="color">`, so it submits without JavaScript. With
  Lantern's JavaScript the hex follows the picker at once; without it, on the next patch.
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
  attr(:value, :any, default: nil, doc: "A `#rrggbb` color. Empty is black, as in HTML.")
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
    doc: "Arbitrary HTML/`phx-*` attributes passed through to the color input."
  )

  def color_input(%{field: %Phoenix.HTML.FormField{}} = assigns),
    do: assigns |> Shared.assign_field() |> color_input()

  def color_input(assigns) do
    assigns = Shared.assign_errors(assigns)
    color = if assigns.value in [nil, ""], do: "#000000", else: assigns.value
    assigns = assign(assigns, :color, color)

    ~H"""
    <div class={Class.merge(["lui-field", @class])} data-size={@size}>
      <Form.label :if={@label} for={@id} sublabel={@sublabel}>{@label}</Form.label>
      <p :if={@description} id={@id && "#{@id}-description"} class="lui-description">
        {@description}
      </p>

      <div
        class="lui-color-wrap"
        data-invalid={@invalid? || nil}
        data-disabled={@disabled || nil}
        aria-disabled={@disabled && "true"}
      >
        <input
          type="color"
          id={@id}
          name={@name}
          value={@color}
          disabled={@disabled}
          class="lui-color-swatch"
          aria-label={!@id && @label}
          aria-invalid={@invalid? && "true"}
          aria-describedby={
            Shared.describedby(@id, @errors, @description, @help_text, @rest[:"aria-describedby"])
          }
          {@rest}
        />
        <span class="lui-color-hex" aria-hidden="true">{@color}</span>
      </div>

      <Shared.field_footer id={@id} errors={@errors} help_text={@help_text} />
    </div>
    """
  end
end
