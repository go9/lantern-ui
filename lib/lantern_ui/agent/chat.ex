defmodule LanternUI.Agent.Chat do
  @moduledoc """
  `chat/1` is a small panel with a conversation and a place to write, `chat_message/1` is one
  message in it.
  """
  use Phoenix.Component

  import LanternUI.Components.Message, only: [message: 1]

  import LanternUI.Components.MessageScroller,
    only: [message_scroller: 1, message_scroller_item: 1]

  alias LanternUI.Class
  alias LanternUI.Shared

  @doc """
  A card with a fixed height. The conversation scrolls, and follows new messages while the
  person is at its end. It is as wide as its place. Give it another height with `class`.

      <.chat label="Sales assistant" streaming={@answering}>
        <:tab active={@topic == "sales"} on_click={JS.push("topic", value: %{to: "sales"})}>Sales</:tab>
        <:tab active={@topic == "stock"} on_click={JS.push("topic", value: %{to: "stock"})}>Stock</:tab>
        <:actions>
          <.button size="icon-sm" variant="ghost" aria-label="New chat" phx-click="new">
            <.icon name="plus" />
          </.button>
        </:actions>
        <.chat_message :for={m <- @messages} id={m.id} from={m.from} title={m.agent}>
          {m.text}
        </.chat_message>
        <:composer>
          <.prompt_bar id="prompt" size="sm" on_send="send" />
        </:composer>
      </.chat>
  """
  attr(:id, :string, default: nil, doc: "Element id. One is generated without it.")

  attr(:label, :string,
    default: nil,
    doc: "What this chat is. It is the title when there are no tabs. `Chat` without it."
  )

  attr(:streaming, :boolean,
    default: false,
    doc: "An answer is coming in. Screen readers read it when it is complete."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")

  slot :tab, doc: "What the chat is about. Its content is the text." do
    attr(:active, :boolean, doc: "The one that is shown now.")
    attr(:on_click, :any, doc: "Event or `JS` command.")
  end

  slot(:actions, doc: "Small icon buttons at the end of the header.")
  slot(:inner_block, required: true, doc: "The messages: `chat_message/1`.")
  slot(:composer, doc: "Where people write: a `prompt_bar/1`.")

  def chat(assigns) do
    assigns =
      assigns
      |> Shared.put_id(assigns.id, "chat")
      |> assign(:label, assigns.label || Shared.translate("Chat"))

    ~H"""
    <section
      id={@id}
      class={Class.merge(["lui-agent-card lui-agent-chat", @class])}
      aria-label={@label}
      {@rest}
    >
      <div :if={@tab != [] or @actions != []} class="lui-agent-chat-head">
        <div>
          <span :if={@tab == []} aria-hidden="true">{@label}</span>
          <button
            :for={tab <- @tab}
            type="button"
            aria-pressed={to_string(tab[:active] == true)}
            phx-click={tab[:on_click]}
          >
            {render_slot(tab)}
          </button>
        </div>
        <div>{render_slot(@actions)}</div>
      </div>
      <.message_scroller
        id={"#{@id}-messages"}
        label={Shared.translate("Messages")}
        busy={@streaming == true}
      >
        {render_slot(@inner_block)}
      </.message_scroller>
      <div :if={@composer != []} class="lui-agent-chat-foot">{render_slot(@composer)}</div>
    </section>
    """
  end

  @doc """
  What a person wrote, in a bubble at the end of the line, or what an agent did, with who, on
  what and for how long above it.

      <.chat label="Sales assistant">
        <.chat_message from="user">Compare this summer to the last one</.chat_message>
        <.chat_message title="Sales history" detail="Shop data" time="4s">
          Pulled three summers of sales.
        </.chat_message>
        <.chat_message title="Comparison" detail="Trends" pending>Looking for peaks.</.chat_message>
      </.chat>
  """
  attr(:id, :string, default: nil, doc: "Element id. Set it on messages that may move or go.")
  attr(:from, :string, default: "agent", values: ~w(agent user), doc: "Who wrote it.")
  attr(:title, :string, default: nil, doc: "Which agent, or what it did.")
  attr(:detail, :string, default: nil, doc: "More about it, in grey.")
  attr(:time, :string, default: nil, doc: "How long it took: `4s`.")

  attr(:pending, :boolean,
    default: false,
    doc: "Not final yet: soft, until you say it is done."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")
  slot(:inner_block, required: true, doc: "The text.")

  def chat_message(assigns) do
    ~H"""
    <.message_scroller_item
      id={@id}
      class={["lui-agent-chat-message", @class]}
      data-pending={@pending}
      {@rest}
    >
      <.message align={if @from == "user", do: "end", else: "start"}>
        <:header :if={@title || @detail || @time}>
          <b>{@title}</b>
          <span>{@detail}</span> {@time && Shared.translate("for %{time}", time: @time)}
        </:header>
        <span :if={@from == "user"} class="lui-sr-only">{Shared.translate("You:")}</span>
        {render_slot(@inner_block)}
      </.message>
    </.message_scroller_item>
    """
  end
end
