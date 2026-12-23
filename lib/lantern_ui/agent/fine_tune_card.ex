defmodule LanternUI.Agent.FineTuneCard do
  @moduledoc """
  `fine_tune_card/1` is a small inspector: the properties an agent has set, open to correction
  by dragging, typing or choosing.
  """
  use Phoenix.Component

  import LanternUI.Agent.Text, only: [shimmer: 1]
  import LanternUI.Components.Icon

  alias LanternUI.Class
  alias LanternUI.Components.Select
  alias LanternUI.Shared

  @doc """
  The card is a form. Each edit sends all its values, as `phx-change` does:

      <.fine_tune_card title="Flavor card" on_change="tune">
        <:choice name="layout" label="Layout" value={@card.layout} options={["Row", "Grid"]} />
        <:number name="width" label="Width" short="W" value={@card.width} min={40} max={999} />
        <:number name="opacity" label="Opacity" value={@card.opacity} default={100} max={100} suffix="%" />
        <:select name="type" label="Type" value={@card.type} options={["Classic", "Limited"]} />
      </.fine_tune_card>

  `handle_event/3` gets `%{"layout" => "Row", "width" => "324", …}`, numbers as text.

  A number changes when the person drags its name sideways, types, or presses the arrows, with
  Shift for steps of ten. The browser sends no number outside `min` and `max`. Check it on the
  server all the same.

  Do not put it inside another form. HTML has no form in a form: the browser drops this one and
  ends the other too early.

  What the person is dragging or typing stays theirs until they let go. Everything else follows
  the server, so an agent can go on working in the same card. Say so with `state`:

      <.fine_tune_card title="Flavor card" on_change="tune" state="working" label="Adjusting">
        <:number name="radius" label="Radius" value={@card.radius} default={28} max={64} />
      </.fine_tune_card>
  """
  attr(:id, :string, default: nil, doc: "Element id. One is generated without it.")
  attr(:title, :string, required: true, doc: "What is being adjusted.")

  attr(:on_change, :string,
    required: true,
    doc: "Event for every edit, with all values of the card by name."
  )

  attr(:state, :string,
    default: nil,
    values: [nil, "working", "edited"],
    doc: "`working` shimmers beside the title, `edited` has a check. Nothing without it."
  )

  attr(:label, :string,
    default: nil,
    doc: "Words for the state. Screen readers hear them. `Adjust` or `Edited` without it."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes, `phx-target` for instance.")

  slot :choice, doc: "Two to four options side by side. A block draws one: `:let={value}`." do
    attr(:name, :string, required: true, doc: "Name of the value in the event.")
    attr(:label, :string, required: true, doc: "Heading above the options.")
    attr(:value, :any, doc: "The chosen option.")
    attr(:options, :list, required: true, doc: "Texts, or `{label, value}` pairs.")
  end

  slot :number, doc: "A number to drag or type, two in a row." do
    attr(:name, :string, required: true, doc: "Name of the value in the event.")
    attr(:label, :string, required: true, doc: "Its name, and the handle to drag.")
    attr(:short, :string, doc: "What to show for a long label. Screen readers get the label.")
    attr(:value, :any, required: true, doc: "The number.")
    attr(:default, :any, doc: "The number it had. It lights up while the value differs.")
    attr(:min, :any, doc: "Lowest number, 0 without it.")
    attr(:max, :any, doc: "Highest number, 100 without it.")
    attr(:step, :any, doc: "Distance between two values, 1 without it.")
    attr(:suffix, :string, doc: "Unit after the number.")
  end

  slot :select, doc: "One of a longer list, at the foot of the card." do
    attr(:name, :string, required: true, doc: "Name of the value in the event.")
    attr(:label, :string, required: true, doc: "Text before the list.")
    attr(:value, :any, doc: "The chosen option.")
    attr(:options, :list, required: true, doc: "Texts, or `{label, value}` pairs.")
    attr(:placeholder, :string, doc: "Text while nothing is chosen.")
  end

  def fine_tune_card(assigns) do
    assigns =
      assigns
      # `id` stays what was given: a list with an id made from a generated one would be a new one.
      |> Shared.put_id(:form_id, assigns.id, "fine-tune")
      |> assign(
        :status,
        assigns.label ||
          case assigns.state do
            "working" -> Shared.translate("Adjust")
            "edited" -> Shared.translate("Edited")
            _ -> nil
          end
      )

    ~H"""
    <form
      id={@form_id}
      class={Class.merge(["lui-agent-card lui-agent-tune", @class])}
      phx-hook="LanternAgentFineTuneCard"
      phx-change={@on_change}
      phx-submit={@on_change}
      novalidate
      autocomplete="off"
      aria-label={@title}
      {@rest}
    >
      <div class="lui-agent-tune-head">
        <span>{@title}</span>
        <span class="lui-agent-tune-state" data-state={@state} role="status">
          <span :if={@state == "working"} class="lui-agent-tune-star" aria-hidden="true">
            <svg viewBox="0 0 24 24" fill="currentColor">
              <path d="M12 2l2.4 7.2L22 12l-7.6 2.8L12 22l-2.4-7.2L2 12l7.6-2.8z" />
            </svg>
          </span>
          <.shimmer :if={@state == "working"}>{@status}</.shimmer>
          <.icon :if={@state == "edited"} name="check" />
          {if @state && @state != "working", do: @status}
        </span>
      </div>
      <div :if={@choice != [] || @number != []} class="lui-agent-tune-body">
        <fieldset :for={choice <- @choice}>
          <legend>{choice.label}</legend>
          <div class="lui-agent-tune-choice" style={"--n: #{length(choice.options)}"}>
            <label :for={{label, value} <- pairs(choice.options)}>
              <input
                type="radio"
                name={choice.name}
                value={value}
                checked={to_string(value) == to_string(choice[:value])}
                aria-label={choice[:inner_block] && label}
              />
              <span>{if choice[:inner_block], do: render_slot(choice, value), else: label}</span>
            </label>
            <span class="lui-agent-tune-thumb" aria-hidden="true"></span>
          </div>
        </fieldset>
        <div :if={@number != []} class="lui-agent-tune-numbers">
          <label :for={number <- @number} data-value={number.value} data-changed={changed?(number)}>
            <span class="lui-agent-tune-scrub">{number[:short] || number.label}</span>
            <input
              type="number"
              name={number.name}
              value={number.value}
              min={number[:min] || 0}
              max={number[:max] || 100}
              step={number[:step]}
              aria-label={number[:short] && number.label}
            />
            <span :if={number[:suffix]}>{number.suffix}</span>
          </label>
        </div>
      </div>
      <div :for={{select, i} <- Enum.with_index(@select)} class="lui-agent-tune-foot">
        <Select.select
          id={@id && "#{@id}-select-#{i}"}
          label={select.label}
          name={select.name}
          value={select[:value]}
          options={select.options}
          placeholder={select[:placeholder] || Shared.translate("Select…")}
          size="sm"
          class="lui-agent-menu"
        />
      </div>
    </form>
    """
  end

  defp pairs(options), do: Enum.map(options, &if(is_tuple(&1), do: &1, else: {&1, &1}))

  # "28" from a form is the 28.0 it was. A number nobody knows has not changed.
  defp changed?(number) do
    value = parse(number.value)
    value != nil and number[:default] != nil and value != parse(number.default)
  end

  defp parse(number) do
    case number |> to_string() |> Float.parse() do
      {float, _} -> float
      :error -> nil
    end
  end
end
