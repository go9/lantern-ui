defmodule LanternUI.Components.CopyButton do
  @moduledoc """
  `copy_button/1` puts a text on the clipboard. `copy_field/1` shows the text beside the button:
  a command, an address or a secret.

  Both work when the browser refuses its clipboard, for example on a page without HTTPS.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Components.Button
  alias LanternUI.Components.Icon
  alias LanternUI.Shared

  @doc """
  Copies `value`, and says "Copied" for two seconds, also to a screen reader.

      <.copy_button value={@order.number} label="Copy order number" />

  With text inside it is a button with that text:

      <.copy_button value={@invite_url} variant="outline">Copy invite link</.copy_button>
  """
  attr(:value, :string, required: true, doc: "The text to copy. With `nil` the button is off.")

  attr(:label, :string,
    default: nil,
    doc: "Name and tooltip of the button without text. Without it: `Copy`."
  )

  attr(:variant, :string,
    default: "ghost",
    values: ~w(solid soft surface outline dashed ghost),
    doc: "How loud it is, as for `button`."
  )

  attr(:size, :string, default: "md", values: ~w(xs sm md lg xl), doc: "Height, as for `button`.")
  attr(:id, :string, default: nil, doc: "DOM id. Generated when left out.")
  attr(:class, :any, default: nil, doc: "Extra classes on the element around the button.")
  attr(:rest, :global, doc: "HTML attributes for the element around the button.")
  slot(:inner_block, doc: "Text of the button.")

  def copy_button(assigns) do
    assigns = Shared.put_id(assigns, assigns.id, "copy")

    ~H"""
    <span
      id={@id}
      class={Class.merge(["lui-copy", @class])}
      phx-hook="LanternCopy"
      data-value={@value}
      data-copied-text={Shared.translate("Copied")}
      data-failed-text={Shared.translate("Could not copy")}
      {@rest}
    >
      <Button.button
        type="button"
        variant={@variant}
        size={if @inner_block == [], do: "icon-#{@size || "md"}", else: @size}
        label={if @inner_block == [], do: @label || Shared.translate("Copy")}
        disabled={is_nil(@value)}
      >
        <span class="lui-copy-swap">
          <Icon.icon name="square-2-stack" /><Icon.icon name="check" />
        </span>
        <span :if={@inner_block != []} class="lui-copy-swap">
          <span>{render_slot(@inner_block)}</span><span>{Shared.translate("Copied")}</span>
        </span>
      </Button.button>
      <span class="lui-sr-only" role="status"></span>
    </span>
    """
  end

  @doc """
  Shows a text with a button to copy it.

      <.copy_field label="Invite link" value={@invite_url} />
      <.copy_field prompt="$" value="mix deps.get" />

  A `secret` stays hidden until people ask for it, and hides again after 30 seconds. They can
  copy it without showing it:

      <.copy_field :if={@new_key} label="API key" value={@new_key} secret />

  The secret is in the page from the moment you render it. So render it once, right after
  making it, and take it out of the assigns when people are done.
  """
  attr(:value, :string, required: true, doc: "The text to show and copy.")
  attr(:label, :string, default: nil, doc: "What it is. Shows above it and names the buttons.")
  attr(:prompt, :string, default: nil, doc: "Sign before a command, such as `$`. Not copied.")
  attr(:secret, :boolean, default: false, doc: "Hide it until people press the eye.")
  attr(:id, :string, default: nil, doc: "DOM id. Generated when left out.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML attributes.")

  def copy_field(assigns) do
    assigns = Shared.put_id(assigns, assigns.id, "copy-field")

    ~H"""
    <div
      id={@id}
      class={Class.merge(["lui-field", @class])}
      role={@label && "group"}
      aria-label={@label}
      phx-hook={@secret && "LanternSecret"}
      {@rest}
    >
      <span :if={@label} class="lui-label" aria-hidden="true">{@label}</span>
      <div class="lui-copy-field">
        <span :if={@prompt} class="lui-copy-prompt" aria-hidden="true">{@prompt}</span>
        <code :if={!@secret}>{@value}</code>
        <code :if={@secret} phx-no-format><span data-part="secret"></span><span data-part="hidden"><span aria-hidden="true">••••••••••••</span><span class="lui-sr-only">{Shared.translate("Hidden")}</span></span></code>
        <Button.button
          :if={@secret}
          type="button"
          size="icon-sm"
          variant="ghost"
          label={named(Shared.translate("Show"), @label)}
          pressed={false}
          disabled={is_nil(@value)}
          data-part="show"
        >
          <Icon.icon name="eye" /><Icon.icon name="eye-slash" />
        </Button.button>
        <.copy_button value={@value} label={named(Shared.translate("Copy"), @label)} size="sm" />
      </div>
    </div>
    """
  end

  defp named(verb, nil), do: verb
  defp named(verb, label), do: "#{verb} #{label}"
end
