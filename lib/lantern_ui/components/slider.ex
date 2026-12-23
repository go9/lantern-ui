defmodule LanternUI.Components.Slider do
  @moduledoc """
  A number picked by dragging or with the arrow keys (the WAI-ARIA APG slider pattern).

  It posts a hidden input, so `phx-change` and submit see it like any other field. The server
  hears about a drag when the thumb is let go. With `controlled`, `value` from the server
  wins, and each change is sent to `on_change`.

  `value_text` is what a screen reader says instead of the bare number. Give the slider a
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
  attr(:id, :any, default: nil, doc: "Element id; derived from field or name when omitted.")

  attr(:name, :string, default: nil, doc: "Form input name; derived from field when omitted.")
  attr(:value, :any, default: nil, doc: "Current value; clamped to min..max, defaults to min.")

  attr(:field, Phoenix.HTML.FormField,
    default: nil,
    doc: "Form field; derives id, name, value, and errors."
  )

  attr(:min, :any, default: 0, doc: "Minimum value.")
  attr(:max, :any, default: 100, doc: "Maximum value.")
  attr(:step, :any, default: 1, doc: "Step increment; PageUp/PageDown jump 10 steps.")

  attr(:value_text, :string,
    default: nil,
    doc: ~s(Template for `aria-valuetext`; `{value}` interpolates, e.g. "{value}%".)
  )

  attr(:label, :string, default: nil, doc: "Primary label above the control.")
  attr(:sublabel, :string, default: nil, doc: "Secondary label line under the primary label.")
  attr(:description, :string, default: nil, doc: "Helper text under the label stack.")
  attr(:errors, :list, default: [], doc: "Validation messages; derived from field when used.")

  attr(:disabled, :boolean, default: false, doc: "Render disabled and non-interactive.")
  attr(:class, :any, default: nil, doc: "Extra classes merged onto the root element.")

  attr(:controlled, :boolean,
    default: false,
    doc: "Server-driven value: `value` is truth, patches flow into the machine."
  )

  attr(:on_change, :string,
    default: nil,
    doc: "Server event pushed on commit (`lantern:slider:set-value` replies)."
  )

  attr(:on_change_client, :string,
    default: nil,
    doc: "Bubbling DOM CustomEvent dispatched on commit."
  )

  attr(:rest, :global,
    include: ~w(form),
    doc: "Arbitrary HTML/`phx-*` attributes passed through (ride on the hidden input)."
  )

  def slider(%{field: %Phoenix.HTML.FormField{}} = assigns),
    do: assigns |> Shared.assign_field() |> slider()

  def slider(assigns) do
    min = to_number(assigns.min, 0)
    max = to_number(assigns.max, 100)
    value = assigns.value |> to_number(min) |> clamp(min, max)
    pct = if max == min, do: 0, else: (value - min) / (max - min) * 100

    assigns =
      assigns
      |> Shared.assign_errors()
      # References need an id that stays: a generated one changes when its text does.
      |> assign(:ref, assigns.id || assigns.name)
      |> Shared.put_id(assigns.id || assigns.name, "slider")
      |> assign(min: min, max: max, step: to_number(assigns.step, 1), value_n: value, pct: pct)

    ~H"""
    <div class={Class.merge(["lui-field", @class])}>
      <Form.label :if={@label} id={@ref && "#{@ref}-label"} sublabel={@sublabel}>{@label}</Form.label>
      <p :if={@description} id={@ref && "#{@ref}-description"} class="lui-description">
        {@description}
      </p>
      <div
        id={"#{@id}-slider"}
        class="lui-slider"
        phx-hook="LanternSlider"
        phx-mounted={Shared.ignore_zag_attrs("slider")}
        data-zag
        data-scope="slider"
        data-part="root"
        data-min={@min}
        data-max={@max}
        data-step={@step}
        data-value-text={@value_text}
        data-controlled={@controlled || nil}
        data-value={if @controlled, do: @value_n}
        data-default-value={unless @controlled, do: @value_n}
        data-disabled={@disabled || nil}
        data-invalid={@invalid? || nil}
        data-on-change={@on_change}
        data-on-change-client={@on_change_client}
        style={"--lui-slider-pct: #{@pct}%"}
      >
        <input
          type="hidden"
          data-part="input"
          id={@id}
          name={@name}
          value={@value_n}
          disabled={@disabled}
          {@rest}
        />
        <div
          class="lui-slider-track"
          data-scope="slider"
          data-part="control"
        >
          <div
            class="lui-slider-range"
            data-scope="slider"
            data-part="range"
          >
          </div>
          <span
            class="lui-slider-thumb"
            data-scope="slider"
            data-part="thumb"
            role="slider"
            tabindex={(@disabled && "-1") || "0"}
            aria-valuemin={@min}
            aria-valuemax={@max}
            aria-valuenow={@value_n}
            aria-valuetext={
              @value_text && String.replace(@value_text, "{value}", to_string(@value_n))
            }
            aria-labelledby={@ref && @label && "#{@ref}-label"}
            aria-label={(is_nil(@ref) || is_nil(@label)) && (@label || @rest[:"aria-label"] || @name)}
            aria-disabled={@disabled && "true"}
            aria-invalid={@invalid? && "true"}
            aria-describedby={Shared.describedby(@ref, @errors, @description, nil, nil)}
          ></span>
        </div>
      </div>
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
