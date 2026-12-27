defmodule LanternUI.Components.Radio do
  @moduledoc """
  One choice out of a few, as a list, as cards or as pictures. Called as `<.radio>`.

  When nothing is chosen the form sends `""`, so a required field shows its error on submit.
  A stored value that is not one of the options is sent as it is until the person picks one.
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

      <.radio name="kind" value={@kind} variant="segmented" label="Kind">
        <:radio value="photo" label="Photo" />
        <:radio value="video" label="Video" />
      </.radio>

  With `pictures`, what is inside an option is its picture, above the label. The label says what the
  picture shows, so an image has an empty `alt`:

      <.radio field={@form[:layout]} variant="pictures" label="Layout">
        <:radio value="list" label="List"><img src="/images/list.svg" alt="" /></:radio>
        <:radio value="grid" label="Grid"><img src="/images/grid.svg" alt="" /></:radio>
      </.radio>
  """
  attr(:id, :any, default: nil, doc: "Element id; derived from field when omitted.")
  attr(:name, :string, default: nil, doc: "Shared radio name; derived from field when omitted.")
  attr(:value, :any, default: nil, doc: "Currently selected option value.")
  attr(:label, :string, default: nil, doc: "Group label above the options.")
  attr(:sublabel, :string, default: nil, doc: "Secondary line under the group label.")
  attr(:description, :string, default: nil, doc: "Helper text under the group label.")
  attr(:errors, :list, default: [], doc: "Validation messages; derived from field when used.")

  attr(:variant, :string,
    default: "list",
    values: ~w(list cards segmented pictures),
    doc:
      "`cards` are panels. `segmented` joins two to four short words in one control. `pictures` " <>
        "are tiles, each with its label below."
  )

  attr(:class, :any, default: nil, doc: "Extra classes merged onto the root element.")

  attr(:field, Phoenix.HTML.FormField,
    default: nil,
    doc: "Form field; derives id, name, value, and errors."
  )

  attr(:disabled, :boolean, default: false, doc: "Render disabled and non-interactive.")

  attr(:rest, :global, doc: "Arbitrary HTML/`phx-*` attributes passed through.")

  slot :radio,
    required: true,
    doc: "One option. What you put inside it shows after the label, or is its picture." do
    attr(:value, :any, required: true, doc: "Option value submitted when selected.")
    attr(:label, :string, doc: "Primary label for this option.")
    attr(:sublabel, :string, doc: "Secondary label for this option.")
    attr(:description, :string, doc: "Helper text under this option's labels.")
    attr(:disabled, :boolean, doc: "Disable this option only.")
  end

  def radio(%{field: %Phoenix.HTML.FormField{}} = assigns),
    do: assigns |> Shared.assign_field() |> radio()

  def radio(assigns) do
    value = to_string(assigns.value)

    assigns =
      assigns
      |> Shared.assign_errors()
      |> assign(:value, value)
      # Posted while no option is picked. A stored value that is not offered any more is kept.
      |> assign(
        :unlisted,
        if(Enum.all?(assigns.radio, &(to_string(&1[:value]) != value)), do: value)
      )

    ~H"""
    <fieldset
      id={@id}
      class={Class.merge(["lui-radio-group", @class])}
      data-variant={@variant || "list"}
      data-disabled={@disabled || nil}
      data-invalid={@invalid? || nil}
      {Shared.described(@id, @errors, @description, nil, @rest)}
      {@rest}
    >
      <legend :if={@label} class="lui-label">
        {@label}
        <span :if={@sublabel} class="lui-sublabel">{@sublabel}</span>
      </legend>
      <p :if={@description} id={@id && "#{@id}-description"} class="lui-description">
        {@description}
      </p>
      <input :if={@name} type="hidden" name={@name} value={@unlisted || ""} disabled={@disabled} />

      <div class="lui-radio-options">
        <label
          :for={{opt, index} <- Enum.with_index(@radio)}
          class="lui-radio"
          data-disabled={@disabled || opt[:disabled] || nil}
        >
          <input
            type="radio"
            id={@id && "#{@id}-#{index}"}
            name={@name}
            value={to_string(opt[:value])}
            checked={to_string(opt[:value]) == @value}
            disabled={@disabled || opt[:disabled]}
            class="lui-radio-input"
            aria-invalid={@invalid? && "true"}
          />
          <span class="lui-radio-dot" aria-hidden="true"></span>
          <span :if={opt[:label]} class="lui-radio-texts">
            <span class="lui-radio-label">
              {opt[:label]}
              <span :if={opt[:sublabel]} class="lui-sublabel">{opt[:sublabel]}</span>
            </span>
            <span :if={opt[:description]} class="lui-description">{opt[:description]}</span>
          </span>
          {opt[:inner_block] && render_slot(opt)}
        </label>
      </div>

      <Shared.field_footer id={@id} errors={@errors} help_text={nil} />
    </fieldset>
    """
  end
end
