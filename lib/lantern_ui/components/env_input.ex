defmodule LanternUI.Components.EnvInput do
  @moduledoc """
  `env_input/1` is a field for many `NAME=value` lines at once, such as a pasted `.env` file.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Components.Form
  alias LanternUI.Components.Textarea
  alias LanternUI.Shared

  @doc """
  Under the field stand the names that it found, and the lines that it could not read.

      <.form for={@form} id="variables" phx-submit="save">
        <.env_input id="env" name="env" label="Variables" known={["PORT"]} />
        <.button>Save</.button>
      </.form>

  The browser reads the lines, and the values leave it only when people submit the form. Your
  event gets them as a map, `%{"env" => %{"PORT" => "4000"}}`, without `env` when there are none.
  `LanternUI.clear_field(socket, "env")` empties the field once you have saved them.

  People also paste a whole file into the field for one name. `paste_from` is the id of that
  field: the lines go here instead, and `on_paste` can switch to this field:

      <.input id="one" name="name" label="Name" />
      <div id="many" hidden>
        <.env_input id="env" name="env" label="Variables" paste_from="one"
          on_paste={Phoenix.LiveView.JS.show(to: "#many")} />
      </div>

  It reads comments, `export`, and values in quotes, also over several lines.
  """
  attr(:id, :string, required: true, doc: "DOM id of the field.")
  attr(:name, :string, required: true, doc: "Form name of the map.")
  attr(:label, :string, default: nil, doc: "Label above the field.")
  attr(:help_text, :string, default: nil, doc: "Help under the field when there are no errors.")
  attr(:errors, :list, default: [], doc: "Validation messages.")
  attr(:known, :list, default: [], doc: "Names that are there already. They say \"replaces\".")
  attr(:rows, :integer, default: 6, doc: "Height of the field in lines.")
  attr(:paste_from, :string, default: nil, doc: "Id of a field whose pasted lines come here.")
  attr(:on_paste, Phoenix.LiveView.JS, default: nil, doc: "Command for when that happens.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, include: ~w(placeholder), doc: "HTML attributes for the field.")

  def env_input(assigns) do
    ~H"""
    <div
      id={"#{@id}-env"}
      class={Class.merge(["lui-field lui-env", @class])}
      phx-hook="LanternEnvInput"
      data-name={@name}
      data-known={Jason.encode!(@known || [])}
      data-paste-from={@paste_from}
      data-on-paste={@on_paste}
      data-found={Shared.translate("Found: %{count}")}
      data-skipped={Shared.translate("Not NAME=value, left out: line %{lines}")}
      data-replaces={Shared.translate("replaces")}
    >
      <Form.label :if={@label} for={@id}>{@label}</Form.label>
      <Textarea.textarea
        id={@id}
        form=""
        rows={@rows || 6}
        mono
        autocomplete="off"
        spellcheck="false"
        help_text={@help_text}
        errors={@errors}
        {@rest}
      />
      <div id={"#{@id}-found"} phx-update="ignore">
        <p role="status" class="lui-help"></p>
        <ul aria-label={Shared.translate("Names")} hidden></ul>
        <div></div>
      </div>
    </div>
    """
  end
end
