defmodule LanternUI.Components.Slider do
  @moduledoc """
  A number picked by dragging or with the arrow keys: the browser's range input. With a `label`
  the number shows beside it.

  The form hears about a drag when the thumb is let go. A new `value` from the server moves the
  thumb. Until then it stays where the person put it, also through a patch or a reconnect.

  `value_text` is how the number is shown and read out, such as `"{value}%"`. Give the slider a
  `label`, or an `aria-label`; without either its name is the input `name`.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Components.Form
  alias LanternUI.Shared

  @doc """
  A form `field`, or `name` and `value`.

      <.slider field={@form[:volume]} label="Volume" />
      <.slider name="quality" value={80} step={5} label="Quality" value_text="{value}%" />
  """
  attr(:id, :any, default: nil, doc: "Element id; derived from field when omitted.")

  attr(:name, :string, default: nil, doc: "Form input name; derived from field when omitted.")
  attr(:value, :any, default: nil, doc: "Current value; clamped to min..max, defaults to min.")

  attr(:field, Phoenix.HTML.FormField,
    default: nil,
    doc: "Form field; derives id, name, value, and errors."
  )

  attr(:min, :any, default: 0, doc: "Minimum value.")
  attr(:max, :any, default: 100, doc: "Maximum value.")

  attr(:step, :any,
    default: 1,
    doc: "Distance between two values; PageUp and PageDown jump further."
  )

  attr(:value_text, :string,
    default: nil,
    doc: ~s(How the value is shown and read out; `{value}` is the number, as in "{value}%".)
  )

  attr(:label, :string, default: nil, doc: "Primary label above the control.")
  attr(:sublabel, :string, default: nil, doc: "Secondary label line under the primary label.")
  attr(:description, :string, default: nil, doc: "Helper text under the label stack.")
  attr(:errors, :list, default: [], doc: "Validation messages; derived from field when used.")

  attr(:disabled, :boolean, default: false, doc: "Render disabled and non-interactive.")
  attr(:class, :any, default: nil, doc: "Extra classes merged onto the root element.")

  attr(:on_change, :string,
    default: nil,
    doc: "Server event sent when the thumb is let go, with `id` and `value`."
  )

  attr(:on_change_client, :string,
    default: nil,
    doc: "Bubbling DOM CustomEvent dispatched when the thumb is let go."
  )

  attr(:rest, :global,
    include: ~w(form),
    doc: "Arbitrary HTML/`phx-*` attributes for the input that posts the value."
  )

  def slider(%{field: %Phoenix.HTML.FormField{}} = assigns),
    do: assigns |> Shared.assign_field() |> slider()

  def slider(assigns) do
    min = to_number(assigns.min, 0)
    max = to_number(assigns.max, 100)
    value = assigns.value |> to_number(min) |> clamp(min, max)
    pct = if max == min, do: 0, else: (value - min) / (max - min) * 100

    text =
      if assigns.value_text,
        do: String.replace(assigns.value_text, "{value}", to_string(value)),
        else: value

    assigns =
      assigns
      |> Shared.assign_errors()
      # References need an id that stays: a generated one changes when its text does.
      |> assign(:ref, assigns.id)
      |> Shared.put_id(assigns.id, "slider")
      |> assign(min: min, max: max, step: to_number(assigns.step, 1))
      |> assign(number: value, pct: pct, text: text)

    ~H"""
    <div
      id={"#{@id}-slider"}
      class={Class.merge(["lui-field", @class])}
      phx-hook="LanternSlider"
      data-value-text={@value_text}
      data-on-change={@on_change}
      data-on-change-client={@on_change_client}
    >
      <div :if={@label} class="lui-slider-head">
        <Form.label for={@id} sublabel={@sublabel}>{@label}</Form.label>
        <span class="lui-slider-value" aria-hidden="true">{@text}</span>
      </div>
      <p :if={@description} id={@ref && "#{@ref}-description"} class="lui-description">
        {@description}
      </p>
      <input
        type="hidden"
        name={@name}
        value={@number}
        disabled={@disabled}
        {Map.drop(@rest, [:"aria-label", :"aria-describedby"])}
      />
      <input
        type="range"
        id={@id}
        class="lui-slider"
        min={@min}
        max={@max}
        step={@step}
        value={@number}
        disabled={@disabled}
        data-invalid={@invalid? || nil}
        style={"--lui-slider-pct: #{@pct}%"}
        aria-valuetext={@value_text && @text}
        aria-label={@rest[:"aria-label"] || (!@label && @name)}
        aria-invalid={@invalid? && "true"}
        {Shared.described(@ref, @errors, @description, nil, @rest)}
      />
      <Shared.field_footer id={@ref} errors={@errors} help_text={nil} />
    </div>
    """
  end

  defp to_number(nil, fallback), do: fallback
  defp to_number(n, _fallback) when is_number(n), do: n

  defp to_number(s, fallback) when is_binary(s) do
    case Float.parse(s) do
      {f, _} -> if f == trunc(f), do: trunc(f), else: f
      :error -> fallback
    end
  end

  defp to_number(_, fallback), do: fallback

  defp clamp(v, min, max), do: v |> Kernel.max(min) |> Kernel.min(max)
end
