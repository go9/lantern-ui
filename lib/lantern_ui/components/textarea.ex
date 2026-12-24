defmodule LanternUI.Components.Textarea do
  @moduledoc """
  Multi-line text, with the same label, help and errors as `input/1`.
  `<.input type="textarea">` renders it too.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Components.Form
  alias LanternUI.Shared

  @sizes ~w(xs sm md lg xl)

  @doc """
  A form `field`, or `name` and `value`. `rows` sets the first height; people can drag it.
  With `max_rows` it also grows with the text up to that many rows, then scrolls.
  Browsers without CSS `field-sizing` keep the `rows` height.

      <.textarea field={@form[:bio]} label="Bio" help_text="A short intro." rows={5} />
      <.textarea name="notes" value={@notes} aria-label="Notes" />
      <.textarea name="reply" aria-label="Reply" rows={2} max_rows={8} />

  With a `draft` the browser keeps a text that was not sent, over a reload or a crash. The name
  says what it is about. `LanternUI.clear_field(socket, "reply")` empties the field and forgets
  the draft, once you have saved it:

      <.textarea id="reply" name="reply" label="Reply" draft={"reply-\#{@order.id}"} />

  A text that stays in its field after it is saved needs a name with its version in it, such as
  `"page-7-v3"`. Then an old draft never comes back over a newer text.
  """
  attr(:id, :any, default: nil, doc: "Element id; derived from field when omitted.")
  attr(:name, :any, default: nil, doc: "Form input name; derived from field when omitted.")
  attr(:value, :any, default: nil, doc: "Current text content of the textarea.")
  attr(:label, :string, default: nil, doc: "Primary label above the control.")
  attr(:sublabel, :string, default: nil, doc: "Secondary label line under the primary label.")
  attr(:description, :string, default: nil, doc: "Helper text under the label stack.")

  attr(:help_text, :string,
    default: nil,
    doc: "Trailing help line under the field when no errors."
  )

  attr(:errors, :list, default: [], doc: "Validation messages; derived from field when used.")
  attr(:rows, :integer, default: 4, doc: "Visible row count for the textarea.")
  attr(:max_rows, :integer, default: nil, doc: "Grow with the text up to this many rows.")
  attr(:size, :string, default: "md", values: @sizes, doc: "Control density / type scale.")
  attr(:mono, :boolean, default: false, doc: "Fixed-width text in the field, for code.")

  attr(:draft, :string,
    default: nil,
    doc: "Name under which the browser keeps the text. Not for secrets."
  )

  attr(:class, :any, default: nil, doc: "Extra classes merged onto the root element.")

  attr(:field, Phoenix.HTML.FormField,
    default: nil,
    doc: "Form field; derives id, name, value, and errors."
  )

  attr(:disabled, :boolean, default: false, doc: "Render disabled and non-interactive.")

  attr(:rest, :global,
    include: ~w(placeholder autocomplete autofocus readonly required minlength maxlength
                form wrap spellcheck cols),
    doc: "Arbitrary HTML/`phx-*` attributes passed through."
  )

  def textarea(%{field: %Phoenix.HTML.FormField{}} = assigns),
    do: assigns |> Shared.assign_field() |> textarea()

  def textarea(assigns) do
    assigns = Shared.assign_errors(assigns)

    ~H"""
    <div class={Class.merge(["lui-field", @class])} data-size={@size || "md"} data-mono={@mono}>
      <Form.label :if={@label} for={@id} sublabel={@sublabel}>{@label}</Form.label>
      <p :if={@description} id={@id && "#{@id}-description"} class="lui-description">
        {@description}
      </p>

      <textarea
        id={@id}
        name={@name}
        rows={@rows || 4}
        disabled={@disabled}
        class="lui-textarea"
        data-lantern-draft={@draft}
        data-invalid={@invalid? || nil}
        aria-label={!@id && @label}
        aria-invalid={@invalid? && "true"}
        data-grow={@max_rows && true}
        {Shared.described(@id, @errors, @description, @help_text, @rest)}
        {grow_rest(@rest, @rows, @max_rows)}
      >{Phoenix.HTML.Form.normalize_value("textarea", @value)}</textarea>

      <Shared.field_footer id={@id} errors={@errors} help_text={@help_text} />
    </div>
    """
  end

  defp grow_rest(rest, _rows, nil), do: rest

  defp grow_rest(rest, rows, max),
    do: Map.put(rest, :style, "min-height:#{rows || 4}lh;max-height:#{max}lh;#{rest[:style]}")
end
