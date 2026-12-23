defmodule LanternUI.Components.Message do
  @moduledoc """
  One chat message: the bubble, with an optional avatar, name, quote and footer.

  `align="end"` puts a message on the right, `color="primary"` fills its bubble.
  Color and side are only visual, so name the author in `:header`. Put messages
  in `message_scroller/1` for a transcript that follows new ones.
  """

  use Phoenix.Component
  alias LanternUI.{Class, Deprecated}

  @doc """
  Renders a chat message.

      <.message align="end" color="primary">
        <:avatar><.avatar initials="AL" /></:avatar>
        <:header>You</:header>
        <:quote>Does the export work now?</:quote>
        Yes, all rows.
        <:footer>Just now</:footer>
      </.message>
  """
  attr(:align, :string,
    values: ~w(start end),
    default: "start",
    doc: "Which side the message sits on. `end` is usually your own."
  )

  attr(:color, :string,
    values: ~w(neutral primary),
    default: "neutral",
    doc: "Bubble fill."
  )

  attr(:tone, :string,
    default: nil,
    doc: "Deprecated: use `color`. `surface` is `neutral`."
  )

  attr(:class, :any, default: nil, doc: "Extra classes on the message row.")
  attr(:rest, :global, doc: "Other HTML attributes on the message row.")
  slot(:avatar, doc: "Picture beside the bubble, at the bottom.")
  slot(:header, doc: "Line above the bubble, usually the author's name.")
  slot(:footer, doc: "Line below the bubble, usually the time.")
  slot(:quote, doc: "Quoted passage at the top of the bubble.")
  slot(:inner_block, doc: "Message body: text or components.")

  def message(assigns) do
    assigns = assign(assigns, :color, color(assigns.tone) || assigns.color || "neutral")

    ~H"""
    <div
      class={Class.merge(["lui-message", @class])}
      data-part="message"
      data-align={@align || "start"}
      {@rest}
    >
      <div :if={@avatar != []} class="lui-message-avatar">{render_slot(@avatar)}</div>
      <div class="lui-message-body">
        <div :if={@header != []} class="lui-message-header">{render_slot(@header)}</div>
        <div class="lui-message-bubble" data-color={@color}>
          <blockquote :if={@quote != []} class="lui-message-quote">{render_slot(@quote)}</blockquote>
          {render_slot(@inner_block)}
        </div>
        <div :if={@footer != []} class="lui-message-footer">{render_slot(@footer)}</div>
      </div>
    </div>
    """
  end

  defp color(nil), do: nil

  defp color(tone) do
    color = if tone == "surface", do: "neutral", else: tone
    Deprecated.once({:message, :tone}, ~s(message tone is deprecated; write color="#{color}"))
    color
  end
end
