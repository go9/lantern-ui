defmodule LanternUI.Components.FieldRows do
  @moduledoc """
  `field_rows/1` is a list of fields that people make longer and shorter: links, e-mail
  addresses, the lines of an order.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Components.Button
  alias LanternUI.Components.Icon
  alias LanternUI.Shared
  alias Phoenix.HTML.FormField
  alias Phoenix.LiveView.JS

  @doc """
  With the `field` of a nested list, the form does the work. Each row is a form of its own:

      <.form for={@form} id="shop" phx-change="validate" phx-submit="save">
        <.field_rows field={@form[:links]} label="Links" add="Add a link" max={5}>
          <:row :let={link}>
            <.input field={link[:title]} aria-label="Title" size="sm" />
            <.input field={link[:url]} aria-label="Address" size="sm" />
          </:row>
        </.field_rows>
      </.form>

  Adding and removing are changes of the form. Ecto knows them by `links_sort` and `links_drop`:

      cast_embed(changeset, :links, sort_param: :links_sort, drop_param: :links_drop)

  Without a `field` you hold the `rows`, and get an event for each button. `on_remove` has the
  place of the row as `index`:

      <.field_rows rows={@emails} label="Alerts go to" on_add="add" on_remove="remove">
        <:row :let={email}><.input name="emails[]" value={email} aria-label="E-mail" /></:row>
      </.field_rows>
  """
  attr(:field, FormField, default: nil, doc: "Form field that holds the list.")
  attr(:rows, :list, default: [], doc: "The rows, without a `field`.")
  attr(:label, :string, required: true, doc: "What the rows are.")
  attr(:add, :string, default: nil, doc: "Text of the button that adds one. Without it: `Add`.")

  attr(:on_add, :any,
    default: nil,
    doc: "Event or `JS` command that adds a row to `rows`. Without it no button."
  )

  attr(:on_remove, :string,
    default: nil,
    doc: "Event that removes one, with its `index`. Without it no buttons."
  )

  attr(:max, :integer, default: nil, doc: "With this many rows, nobody can add one.")
  attr(:disabled, :boolean, default: false, doc: "No buttons. Turn the fields off yourself.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, include: ~w(phx-target), doc: "HTML and `phx-*` attributes.")

  slot(:row, required: true, doc: "The fields of a row, with `:let` for its form or its value.")
  slot(:empty, doc: "What to say when there are none.")

  def field_rows(assigns) do
    assigns = assign(assigns, :rows, assigns.rows || [])
    %{field: field} = assigns

    count =
      if field,
        do:
          length(field.form.impl.to_form(field.form.source, field.form, field.field, default: [])),
        else: length(assigns.rows)

    assigns =
      assign(assigns,
        count: count,
        full?: assigns.max != nil and count >= assigns.max,
        param: field && "#{field.form.name}[#{field.field}"
      )

    ~H"""
    <div class={Class.merge(["lui-field-rows", @class])} role="group" aria-label={@label} {@rest}>
      <span class="lui-label">{@label}</span>
      <%= if @field do %>
        <.inputs_for :let={row} field={@field} default={[]}>
          <div class="lui-field-row">
            <input type="hidden" name={"#{@param}_sort][]"} value={row.index} />
            {render_slot(@row, row)}
            <Button.button
              :if={!@disabled}
              type="button"
              size="icon-sm"
              variant="ghost"
              aria-label={Shared.translate("Remove %{n}", n: row.index + 1)}
              name={"#{@param}_drop][]"}
              value={row.index}
              phx-click={JS.dispatch("change")}
            >
              <Icon.icon name="trash" />
            </Button.button>
          </div>
        </.inputs_for>
        <input type="hidden" name={"#{@param}_drop][]"} />
      <% else %>
        <div :for={{row, index} <- Enum.with_index(@rows)} class="lui-field-row">
          {render_slot(@row, row)}
          <Button.button
            :if={!@disabled && @on_remove}
            type="button"
            size="icon-sm"
            variant="ghost"
            aria-label={Shared.translate("Remove %{n}", n: index + 1)}
            phx-click={@on_remove}
            phx-value-index={index}
            phx-target={@rest[:"phx-target"]}
          >
            <Icon.icon name="trash" />
          </Button.button>
        </div>
      <% end %>
      <p :if={@count == 0 && @empty != []} class="lui-description">{render_slot(@empty)}</p>
      <%!-- Last, so that a new row is the last one in `links_sort`. The style sheet puts it above. --%>
      <Button.button
        :if={!@disabled && !@full? && (@field || @on_add)}
        type="button"
        class="lui-field-rows-add"
        size="xs"
        variant="ghost"
        name={@param && "#{@param}_sort][]"}
        value={@param && "new"}
        phx-click={if @param, do: JS.dispatch("change"), else: @on_add}
        phx-target={@rest[:"phx-target"]}
      >
        <Icon.icon name="plus" /> {@add || Shared.translate("Add")}
      </Button.button>
    </div>
    """
  end
end
