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

  In a form with a `phx-change` the list of the server wins: a tag that is not in it after the
  event goes away.
  """
  attr(:field, Phoenix.HTML.FormField,
    default: nil,
    doc: "Form field; derives id, name, value, and errors."
  )

  attr(:id, :any, default: nil, doc: "DOM id. The field's own, or generated, when left out.")
  attr(:name, :string, default: nil, doc: "Name in the form, without `[]`.")
  attr(:value, :list, default: nil, doc: "The list of strings.")
  attr(:label, :string, default: nil, doc: "Label above the field.")
  attr(:help_text, :string, default: nil, doc: "Line under the field, when there are no errors.")
  attr(:errors, :list, default: [], doc: "Error messages. The field's own, when left out.")

  attr(:variant, :string,
    default: "outline",
    values: ~w(outline text),
    doc: "`text` has no box until people point at it or go there."
  )

  attr(:disabled, :boolean, default: false, doc: "Dims it, and sends nothing.")
  attr(:class, :any, default: nil, doc: "Extra classes.")

  attr(:rest, :global,
    include: ~w(placeholder list maxlength autocomplete autofocus inputmode form),
    doc: "Attributes for the text field, such as `placeholder`, or `list` for suggestions."
  )

  def tags_input(%{field: %Phoenix.HTML.FormField{}} = assigns),
    do: assigns |> Shared.assign_field() |> tags_input()

  def tags_input(assigns) do
    tags = assigns.value |> List.wrap() |> Enum.reject(&(&1 in [nil, ""])) |> Enum.uniq()

    assigns =
      assigns
      |> assign(ref: assigns.id, tags: tags)
      |> Shared.assign_errors()
      |> Shared.put_id(assigns.id, "tags")

    ~H"""
    <div
      id={"#{@id}-tags"}
      class={Class.merge(["lui-field lui-tags", @class])}
      phx-hook="LanternTags"
      data-variant={@variant == "text" && "text"}
      data-value={Jason.encode!(@tags)}
      data-added={Shared.translate("%{tags} added")}
      data-removed={Shared.translate("%{tags} removed")}
      data-there={Shared.translate("%{tags} is already there")}
    >
      <Form.label :if={@label} for={@id}>{@label}</Form.label>
      <div class="lui-input-wrap" data-invalid={@invalid?} data-disabled={@disabled}>
        <input type="hidden" name={"#{@name}[]"} value="" disabled={@disabled} form={@rest[:form]} />
        <%!-- The hook owns the tags. It hears about the server's through data-value. --%>
        <ul id={"#{@id}-list"} aria-label={@label || Shared.translate("Tags")} phx-update="ignore">
          <.tag :for={tag <- @tags} tag={tag} name={@name} disabled={@disabled} form={@rest[:form]} />
        </ul>
        <template><.tag tag="%{tag}" name={@name} disabled={false} form={@rest[:form]} /></template>
        <input
          type="text"
          id={@id}
          class="lui-input"
          disabled={@disabled}
          aria-invalid={@invalid? && "true"}
          autocomplete="off"
          {Shared.described(@ref, @errors, nil, @help_text, @rest)}
          {@rest}
        />
      </div>
      <Shared.field_footer id={@ref} errors={@errors} help_text={@help_text} />
      <span id={"#{@id}-status"} class="lui-sr-only" role="status" phx-update="ignore"></span>
    </div>
    """
  end

  defp tag(assigns) do
    ~H"""
    <li class="lui-badge" data-variant="soft" data-color="neutral" data-size="lg">
      <span>{@tag}</span>
      <button
        type="button"
        tabindex="-1"
        aria-label={Shared.translate("Remove %{tag}", tag: @tag)}
        disabled={@disabled}
      >
        <Icon.icon name="x-mark" />
      </button>
      <input type="hidden" name={"#{@name}[]"} value={@tag} disabled={@disabled} form={@form} />
    </li>
    """
  end
end
