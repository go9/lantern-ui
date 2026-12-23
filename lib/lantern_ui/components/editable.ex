defmodule LanternUI.Components.Editable do
  @moduledoc """
  `editable/1` is a short text that people change where it stands, such as the title of a page.

  A press turns it into a field of the same size. Enter, or leaving the field, saves; Escape puts
  the old text back. For several fields at once, use a form.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Components.Form
  alias LanternUI.Shared
  alias Phoenix.LiveView.JS

  @doc """
  `on_save` gets the text as `value`, with the `phx-value-*` that you add:

      <.editable tag="h1" value={@task.title} label="Title" on_save="rename" error={@title_error} />

  The page saves it and changes `value`:

      def handle_event("rename", %{"value" => title}, socket) do
        case Tasks.rename(socket.assigns.task, title) do
          {:ok, task} -> {:noreply, assign(socket, task: task, title_error: nil)}
          {:error, message} -> {:noreply, assign(socket, title_error: message)}
        end
      end

  `was` is the text that the field opened with. Compare it when several people edit the same
  thing, so that nobody overwrites a change that they did not see.

  `LanternUI.open_dialog("title")`, with the id, opens the field from elsewhere, such as from
  a `shortcut`.

  With an `error` the field stays open. A text that did not change is not sent.

  To show something else than what people type, put it inside:

      <.editable type="number" min="0" value={@budget} label="Budget" on_save="set_budget">
        ${@budget} a month
      </.editable>
  """
  attr(:value, :any, default: nil, doc: "The text, and what the field starts with.")

  attr(:on_save, :string,
    required: true,
    doc: "Event with the new text as `value` and the old one as `was`."
  )

  attr(:label, :string, required: true, doc: "What it is, for screen readers.")
  attr(:error, :string, default: nil, doc: "Why it was not saved. Shows under the field.")

  attr(:tag, :string,
    default: "span",
    doc: "Element around the text, such as `h1`. It takes the size of `class`."
  )

  attr(:type, :string, default: "text", doc: "Type of the input, such as `number`.")
  attr(:placeholder, :string, default: nil, doc: "Shown when there is no text, such as \"Add\".")
  attr(:disabled, :boolean, default: false, doc: "Only the text, which nobody can change.")
  attr(:id, :string, default: nil, doc: "DOM id. Generated when left out.")
  attr(:class, :any, default: nil, doc: "Extra classes, such as a text size.")

  attr(:rest, :global,
    include: ~w(min max step minlength maxlength required pattern inputmode autocomplete list),
    doc: "Attributes for the input. `phx-value-*` and `phx-target` go with `on_save`."
  )

  slot(:inner_block, doc: "What to show instead of `value`.")

  def editable(assigns) do
    assigns =
      assigns
      |> Shared.put_id(assigns.id, "editable")
      |> assign(:empty?, assigns.inner_block == [] and assigns.value in [nil, ""])

    ~H"""
    <div
      id={@id}
      class={Class.merge(["lui-editable", @class])}
      phx-hook={!@disabled && "LanternEditable"}
      data-event={@on_save}
      data-error={!!@error}
    >
      <.dynamic_tag
        tag_name={@tag || "span"}
        class="lui-editable-text"
        data-part="text"
        phx-mounted={JS.ignore_attributes("hidden")}
      >
        <%= cond do %>
          <% @disabled -> %>
            {render_slot(@inner_block) || @value}
          <% true -> %>
            <button
              type="button"
              data-part="edit"
              data-empty={@empty?}
              title={Shared.translate("Edit")}
            >
              <span :if={@empty?} class="lui-sr-only">{@label}</span>{render_slot(@inner_block) ||
                if(@empty?, do: @placeholder || Shared.translate("Add"), else: @value)}
            </button>
        <% end %>
      </.dynamic_tag>
      <input
        :if={!@disabled}
        id={"#{@id}-input"}
        type={@type || "text"}
        value={@value}
        hidden
        phx-mounted={JS.ignore_attributes("hidden")}
        class="lui-editable-input"
        aria-label={@label}
        aria-invalid={@error && "true"}
        aria-describedby={@error && "#{@id}-error"}
        placeholder={@placeholder}
        autocomplete="off"
        {@rest}
      />
      <Form.error :if={@error} id={"#{@id}-error"} role="alert">{@error}</Form.error>
    </div>
    """
  end
end
