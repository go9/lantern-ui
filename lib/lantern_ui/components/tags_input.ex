defmodule LanternUI.Components.TagsInput do
  @moduledoc """
  A field for a list of short texts, such as labels or email addresses.

  Enter or a comma adds what people typed, and Backspace in an empty field takes the last one
  away. Pasted text is split at commas, tabs and line breaks. To pick from a fixed list, use
  `select` with `multiple`.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Components.Form
  alias LanternUI.Components.Icon
  alias LanternUI.Shared

  @doc """
  A form `field` that holds a list of strings:

      <.tags_input field={@form[:labels]} label="Labels" placeholder="Add a label" />

  Or `name` and `value`, without a form field:

      <.tags_input name="emails" value={@emails} label="Invite" help_text="Separate with commas." />

  The server gets a list with an empty string in front, so an empty field is sent too. An Ecto
  `{:array, :string}` leaves the empty one out. The same text counts once.
  """
  attr(:field, Phoenix.HTML.FormField,
    default: nil,
    doc: "Form field; derives id, name, value, and errors."
  )

  attr(:id, :any, default: nil, doc: "DOM id. The field's own, or `name`, when left out.")
  attr(:name, :string, default: nil, doc: "Name in the form, without `[]`.")
  attr(:value, :list, default: nil, doc: "The list of strings.")
  attr(:label, :string, default: nil, doc: "Label above the field.")
  attr(:help_text, :string, default: nil, doc: "Line under the field, when there are no errors.")
  attr(:errors, :list, default: [], doc: "Error messages. The field's own, when left out.")
  attr(:disabled, :boolean, default: false, doc: "Dims it, and sends nothing.")
  attr(:class, :any, default: nil, doc: "Extra classes.")

  attr(:rest, :global,
    include: ~w(placeholder list maxlength autocomplete autofocus inputmode form),
    doc: "Attributes for the text field, such as `placeholder`, or `list` for suggestions."
  )

  def tags_input(%{field: %Phoenix.HTML.FormField{}} = assigns),
    do: assigns |> Shared.assign_field() |> tags_input()

  def tags_input(assigns) do
    errors = assigns.errors || []

    assigns =
      assign(assigns,
        id: assigns.id || assigns.name,
        tags: assigns.value |> List.wrap() |> Enum.reject(&(&1 in [nil, ""])) |> Enum.uniq(),
        errors: errors,
        describedby:
          cond do
            errors != [] -> "#{assigns.id || assigns.name}-error"
            assigns.help_text -> "#{assigns.id || assigns.name}-help"
            true -> nil
          end
      )

    ~H"""
    <div
      id={"#{@id}-tags"}
      class={Class.merge(["lui-field lui-tags", @class])}
      phx-hook="LanternTags"
      data-value={Jason.encode!(@tags)}
    >
      <Form.label :if={@label} for={@id}>{@label}</Form.label>
      <div class="lui-input-wrap" data-invalid={@errors != []} data-disabled={@disabled}>
        <input type="hidden" name={"#{@name}[]"} value="" disabled={@disabled} form={@rest[:form]} />
        <%!-- The hook owns the tags. It hears about the server's through data-value. --%>
        <ul id={"#{@id}-list"} aria-label={@label || "Tags"} phx-update="ignore">
          <.tag :for={tag <- @tags} tag={tag} name={@name} disabled={@disabled} form={@rest[:form]} />
        </ul>
        <template><.tag tag="" name={@name} disabled={false} form={@rest[:form]} /></template>
        <input
          type="text"
          id={@id}
          class="lui-input"
          disabled={@disabled}
          aria-invalid={@errors != [] && "true"}
          aria-describedby={@describedby}
          autocomplete="off"
          {@rest}
        />
      </div>
      <p :if={@help_text && @errors == []} id={"#{@id}-help"} class="lui-help">{@help_text}</p>
      <Form.error :if={@errors != []} id={"#{@id}-error"}>{Enum.join(@errors, ", ")}</Form.error>
      <span id={"#{@id}-status"} class="lui-sr-only" role="status" phx-update="ignore"></span>
    </div>
    """
  end

  defp tag(assigns) do
    ~H"""
    <li class="lui-badge" data-variant="soft" data-color="neutral" data-size="lg">
      <span>{@tag}</span>
      <button type="button" tabindex="-1" aria-label={"Remove #{@tag}"} disabled={@disabled}>
        <Icon.icon name="x-mark" />
      </button>
      <input type="hidden" name={"#{@name}[]"} value={@tag} disabled={@disabled} form={@form} />
    </li>
    """
  end
end
