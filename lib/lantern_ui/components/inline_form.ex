defmodule LanternUI.Components.InlineForm do
  @moduledoc """
  `inline_form/1` is a small form or a question that opens in the page, where people pressed, in
  place of a window.

  It is for up to three fields. More get a page of their own. For a window use `modal/1` and
  `alert_dialog/1`.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Components.Button
  alias LanternUI.Components.Form
  alias LanternUI.Shared

  @doc """
  The page shows it with `:if`. It takes the focus when it opens, Escape is the same as Cancel, and
  the focus goes back to what opened it:

      <.button phx-click="invite">Invite</.button>

      <.inline_form
        :if={@inviting}
        id="invite"
        submit_label="Send invitation"
        on_submit="send_invitation"
        on_cancel="cancel"
      >
        <.input name="email" type="email" value="" label="Email" help_text="$20 a month from the day they join." />
      </.inline_form>

  Without fields it is a question. Say in the title what happens, and on the button what it does:

      <.inline_form
        :if={@archiving}
        id="archive"
        title="Archive Website?"
        description="Its apps stop. Restore brings everything back."
        submit_label="Archive"
        on_submit="archive"
        on_cancel="cancel"
      />

  For what cannot come back, ask for its name. The button unlocks when the name is right:

      <.inline_form
        :if={@deleting}
        id="delete"
        title="Delete Website?"
        description="Its 12 tickets are deleted too. This cannot be undone."
        confirm={@project.name}
        error={@delete_error}
        submit_label="Delete"
        color="danger"
        on_submit="delete"
        on_cancel="cancel"
      />

  Check the name on the server too: `%{"confirm" => name}`.

  Under a row of a table it goes in `:detail` of `table_row/1` or `setting_row/1`, or in
  `:row_detail` of `data_table/1`.
  """
  attr(:id, :string, required: true, doc: "Id of the form.")
  attr(:title, :string, default: nil, doc: "What the form does, or the question.")
  attr(:description, :string, default: nil, doc: "What happens, after the title.")

  attr(:confirm, :string,
    default: nil,
    doc: "What people must type before the button unlocks. It is sent as `\"confirm\"`."
  )

  attr(:error, :string, default: nil, doc: "Why it did not work.")
  attr(:submit_label, :string, default: nil, doc: "Text of the main button. Without it: `Save`.")
  attr(:cancel_label, :string, default: nil, doc: "Text of the other one. Without it: `Cancel`.")

  attr(:color, :string,
    default: "primary",
    values: ~w(primary danger),
    doc: "Color of the main button."
  )

  attr(:on_submit, :any, required: true, doc: "Event or `JS` command that gets the fields.")
  attr(:on_cancel, :any, required: true, doc: "Event or `JS` command that closes it.")
  attr(:class, :any, default: nil, doc: "Extra classes.")

  attr(:rest, :global,
    doc: "Form attributes, such as `phx-change`. `phx-target` is for both events."
  )

  slot(:inner_block, doc: "Up to three fields.")

  def inline_form(assigns) do
    assigns = assign(assigns, :fields?, assigns.inner_block != [] or !!assigns.confirm)

    ~H"""
    <.form
      for={%{}}
      id={@id}
      class={Class.merge(["lui-inline-form", @class])}
      data-fields={@fields?}
      data-answer={@confirm}
      phx-hook="LanternInlineForm"
      phx-submit={@on_submit}
      aria-labelledby={@title && "#{@id}-title"}
      aria-describedby={@description && "#{@id}-description"}
      {@rest}
    >
      <p :if={@title || @description} class="lui-inline-form-text">
        <strong :if={@title} id={"#{@id}-title"}>{@title}</strong>
        <span :if={@description} id={"#{@id}-description"}>{@description}</span>
      </p>
      {render_slot(@inner_block)}
      <Form.input
        :if={@confirm}
        id={"#{@id}-confirm"}
        name="confirm"
        value=""
        label={Shared.translate("Type “%{name}” to confirm", name: @confirm)}
        errors={List.wrap(@error)}
        autocomplete="off"
        autocapitalize="off"
        spellcheck="false"
      />
      <div class="lui-inline-form-actions">
        <Button.button
          type="submit"
          variant="solid"
          color={@color || "primary"}
          disabled={!!@confirm}
          data-part="submit"
        >
          {@submit_label || Shared.translate("Save")}
        </Button.button>
        <Button.button
          type="button"
          variant="ghost"
          phx-click={@on_cancel}
          phx-target={@rest[:"phx-target"]}
          data-part="cancel"
        >
          {@cancel_label || Shared.translate("Cancel")}
        </Button.button>
      </div>
      <Form.error :if={@error && !@confirm} role="alert">{@error}</Form.error>
    </.form>
    """
  end
end
