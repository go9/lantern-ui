defmodule LanternUI.Components.ToggleGroup do
  @moduledoc """
  Buttons in a form that people turn on and off, as many as they like.

  They are checkboxes, so they work without JavaScript. For exactly one choice, use `tabs_list`
  with `variant="segmented"`, or `radio`. For buttons that act at once, such as Bold in an editor,
  use `button_group` with `pressed` on each button.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Components.Form
  alias LanternUI.Shared

  @doc """
  A form `field` that holds a list:

      <.toggle_group field={@form[:days]} label="Open on">
        <:toggle value="mon">Mon</:toggle>
        <:toggle value="tue">Tue</:toggle>
        <:toggle value="sun" disabled>Sun</:toggle>
      </.toggle_group>

  Or `name` and `value`, without a form field:

      <.toggle_group name="channels" value={@channels} label="Notify by">
        <:toggle value="email"><.icon name="inbox" /> Email</:toggle>
        <:toggle value="print"><.icon name="printer" /> Print</:toggle>
      </.toggle_group>

  The server gets a list with an empty string in front, so nothing on is sent too. An Ecto
  `{:array, :string}` leaves the empty one out.
  """
  attr(:field, Phoenix.HTML.FormField,
    default: nil,
    doc: "Form field; derives id, name, value, and errors."
  )

  attr(:id, :any, default: nil, doc: "DOM id. The field's own, or `name`, when left out.")
  attr(:name, :string, default: nil, doc: "Name in the form, without `[]`.")
  attr(:value, :list, default: nil, doc: "The values that are on.")
  attr(:label, :string, default: nil, doc: "Label above the buttons, and name of the group.")
  attr(:help_text, :string, default: nil, doc: "Line under them, when there are no errors.")
  attr(:errors, :list, default: [], doc: "Error messages. The field's own, when left out.")
  attr(:size, :string, default: "md", values: ~w(sm md lg), doc: "As for `button`.")
  attr(:disabled, :boolean, default: false, doc: "Dims all of them, and sends nothing.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML attributes, `aria-label` when there is no `label`.")

  slot :toggle, required: true, doc: "One button. What you put inside it is its text." do
    attr(:value, :any, required: true, doc: "Sent when it is on.")
    attr(:disabled, :boolean, doc: "Dims this one.")
  end

  def toggle_group(%{field: %Phoenix.HTML.FormField{}} = assigns),
    do: assigns |> Shared.assign_field() |> toggle_group()

  def toggle_group(assigns) do
    errors = assigns.errors || []
    id = assigns.id || assigns.name

    assigns =
      assign(assigns,
        id: id,
        on: assigns.value |> List.wrap() |> Enum.map(&to_string/1),
        errors: errors,
        describedby:
          cond do
            errors != [] -> "#{id}-error"
            assigns.help_text -> "#{id}-help"
            true -> nil
          end
      )

    ~H"""
    <div
      id={@id}
      class={Class.merge(["lui-field", @class])}
      role="group"
      aria-labelledby={@label && "#{@id}-label"}
      aria-describedby={@describedby}
      {@rest}
    >
      <span :if={@label} id={"#{@id}-label"} class="lui-label">{@label}</span>
      <input type="hidden" name={"#{@name}[]"} value="" disabled={@disabled} />
      <div class="lui-toggles">
        <label
          :for={toggle <- @toggle}
          class="lui-btn"
          data-variant="outline"
          data-size={@size}
          data-disabled={!!(@disabled || toggle[:disabled])}
        >
          <input
            type="checkbox"
            class="lui-sr-only"
            id={"#{@id}-#{toggle.value}"}
            name={"#{@name}[]"}
            value={to_string(toggle.value)}
            checked={to_string(toggle.value) in @on}
            disabled={@disabled || toggle[:disabled]}
          />
          {render_slot(toggle)}
        </label>
      </div>
      <p :if={@help_text && @errors == []} id={"#{@id}-help"} class="lui-help">{@help_text}</p>
      <Form.error :if={@errors != []} id={"#{@id}-error"}>{Enum.join(@errors, ", ")}</Form.error>
    </div>
    """
  end
end
