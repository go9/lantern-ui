defmodule LanternUI.Components.ChatList do
  @moduledoc """
  The chats of an app, for the `:second_sidebar` of `app_shell/1`: `chat_list/1` with a
  `chat_item/1` for each, and `chat_ring/1`, the mark that says how far one is. While that bar is
  a strip, each chat is its ring with the first letters of its name in it.

  For a column with chats and pages in one, without `app_shell/1`, use `sidebar_nav/1` of
  `LanternUI.Agent`.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Components.Button
  alias LanternUI.Components.Icon
  alias LanternUI.Components.Layout
  alias LanternUI.Components.Progress
  alias LanternUI.Shared
  alias Phoenix.LiveView.JS

  @doc """
  The list with its heading, and buttons to search and to start a chat.

      <.chat_list id="chats" on_search="find-chats" count={length(@chats)}>
        <:actions>
          <.dropdown id="chat-settings" placement="bottom-end">
            <:toggle>
              <.button size="icon-sm" variant="ghost" color="neutral" aria-label="Chat settings">
                <.icon name="adjustments-horizontal" />
              </.button>
            </:toggle>
            <.dropdown_link navigate="/apps">Connected apps</.dropdown_link>
          </.dropdown>
        </:actions>
        <:new label="New chat" navigate="/chats/new" />
        <:pinned><.nav_item label="Home" icon="squares-2x2" navigate="/" badge="6" /></:pinned>
        <.chat_item
          :for={chat <- @chats}
          id={"chat-" <> chat.id}
          label={chat.title}
          navigate={"/chats/" <> chat.id}
          active={chat.id == @chat_id}
          status={chat.status}
          done={chat.done}
          total={chat.total}
        />
        <:footer><.nav_link label="Log" icon="clock" navigate="/log" /></:footer>
      </.chat_list>

  Your LiveView does the search. It gets an empty `query` when the search is closed:

      def handle_event("find-chats", %{"query" => query}, socket), do: ...

  For chats of two kinds, put each in a `nav_group/1`. On a phone each group shows eight, with a
  button for the rest.
  """
  attr(:id, :string, default: nil, doc: "Element id. Generated when left out.")
  attr(:label, :string, default: nil, doc: "Heading, and name of the list. `Chats` without it.")

  attr(:on_search, :any,
    default: nil,
    doc: "Event or `JS` command that gets the `query`. Without it there is no search."
  )

  attr(:no_results_text, :string,
    default: nil,
    doc: "What shows when a search finds nothing. Without it: `No results`."
  )

  attr(:count, :integer,
    default: nil,
    doc: "How many chats there are, for the button on a phone that shows all."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")

  slot(:actions, doc: "Icon buttons between the search and `:new`, such as the settings.")

  slot :new, doc: "The button that starts a chat. The strip has it below the chats." do
    attr(:label, :string, required: true, doc: "Name of the button.")
    attr(:navigate, :string, doc: "Go to another LiveView.")
    attr(:patch, :string, doc: "Change the URL of this LiveView.")
    attr(:href, :string, doc: "Load a page.")
    attr(:on_click, :any, doc: "Event or `JS` command.")
    attr(:active, :boolean, doc: "People are writing a new chat now.")
  end

  slot(:pinned,
    doc: "A `nav_item/1` that stays above the chats, such as the start page. Not on a phone: there
    the menu around the list has it."
  )

  slot(:inner_block, required: true, doc: "`chat_item/1`s, maybe in `nav_group/1`s.")
  slot(:footer, doc: "`nav_link/1`s below the list.")

  def chat_list(assigns) do
    # The words are made in the template. As assigns they would count as changed each time, and
    # the buttons would get another generated id.
    assigns = Shared.put_id(assigns, assigns.id, "chats")

    ~H"""
    <div
      id={@id}
      class={Class.merge(["lui-chat-list", @class])}
      phx-mounted={JS.ignore_attributes(["data-searching", "data-all"])}
      {@rest}
    >
      <div class="lui-chat-list-head">
        <h2>{name(@label)}</h2>
        <Button.button
          :if={@on_search}
          id={"#{@id}-find"}
          size="icon-sm"
          variant="ghost"
          color="neutral"
          aria-label={search_label(@label)}
          title={search_label(@label)}
          aria-expanded="false"
          phx-mounted={JS.ignore_attributes("aria-expanded")}
          phx-click={open_search(@id)}
        >
          <Icon.icon name="magnifying-glass" />
        </Button.button>
        {render_slot(@actions)}
        <.new :for={new <- @new} new={new} title={new.label} />
        <%!-- No phx-debounce: it would hold back Escape too. --%>
        <form
          :if={@on_search}
          id={"#{@id}-search"}
          role="search"
          phx-change={@on_search}
          phx-submit={@on_search}
        >
          <Icon.icon name="magnifying-glass" />
          <input
            id={"#{@id}-query"}
            class="lui-chat-list-query"
            type="search"
            name="query"
            aria-label={search_label(@label)}
            placeholder={search_label(@label)}
            autocomplete="off"
            phx-keydown={JS.dispatch("click", to: "##{@id}-close")}
            phx-key="Escape"
          />
          <Button.button
            id={"#{@id}-close"}
            type="reset"
            size="icon-sm"
            variant="ghost"
            color="neutral"
            aria-label={Shared.translate("Close search")}
            phx-click={close_search(@id)}
          >
            <Icon.icon name="x-mark" />
          </Button.button>
        </form>
      </div>
      <div :if={@pinned != []} class="lui-chat-list-pinned">{render_slot(@pinned)}</div>
      <nav class="lui-chat-list-body" aria-label={name(@label)}>
        {render_slot(@inner_block)}
        <p :if={@on_search} class="lui-chat-list-none" role="status">
          {@no_results_text || Shared.translate("No results")}
          <button type="reset" form={"#{@id}-search"} phx-click={close_search(@id)}>
            {Shared.translate("Clear search")}
          </button>
        </p>
        <button type="button" class="lui-nav-item lui-chat-list-more" phx-click={show_all(@id)}>
          {Shared.translate("Show all %{what}",
            what: String.trim("#{@count} #{String.downcase(name(@label))}")
          )}
        </button>
        <.new :for={new <- @new} new={new} data-tooltip={new.label} />
      </nav>
      <div :if={@footer != []} class="lui-chat-list-foot">{render_slot(@footer)}</div>
    </div>
    """
  end

  defp name(label), do: label || Shared.translate("Chats")

  defp search_label(label),
    do: Shared.translate("Search %{list}", list: String.downcase(name(label)))

  attr(:new, :map, required: true)
  attr(:rest, :global)

  defp new(assigns) do
    ~H"""
    <Button.button
      size="icon-sm"
      variant="ghost"
      color="neutral"
      class="lui-chat-list-new"
      aria-label={@new.label}
      aria-current={@new[:active] && "page"}
      navigate={@new[:navigate]}
      patch={@new[:patch]}
      href={@new[:href]}
      phx-click={@new[:on_click]}
      {@rest}
    >
      <Icon.icon name="pencil-square" />
    </Button.button>
    """
  end

  defp open_search(id) do
    JS.set_attribute({"data-searching", ""}, to: "##{id}")
    |> JS.set_attribute({"aria-expanded", "true"}, to: "##{id}-find")
    |> JS.focus(to: "##{id}-query")
  end

  defp close_search(id) do
    JS.remove_attribute("data-searching", to: "##{id}")
    |> JS.set_attribute({"aria-expanded", "false"}, to: "##{id}-find")
    |> JS.focus(to: "##{id}-find")
  end

  # The button goes away, so the focus goes to the first chat that it brought.
  defp show_all(id) do
    ninth = "##{id} :nth-child(9 of .lui-chat-item, .lui-nav-row, .lui-nav-sub)"

    JS.set_attribute({"data-all", ""}, to: "##{id}")
    |> JS.focus(to: "#{ninth}.lui-chat-item, #{ninth} .lui-chat-item")
  end

  @doc """
  One chat. Its ring fills with the tasks that are done, and tells whether it needs a person.

      <.chat_item label="Website" navigate="/chats/1" status="waiting" done={11} total={28} active />

  The chats of its workers go in `:subnav`. Such a row needs an address. On the strip those that
  work or need a person show too:

      <.chat_item id="chat-2" label="Billing" navigate="/chats/2" status="working" done={7} total={27}>
        <:subnav>
          <.chat_item label="Invoices" navigate="/chats/3" status="working" />
        </:subnav>
      </.chat_item>

  A chat without tasks has an icon instead of the ring, and buttons of its own:

      <.chat_item id="chat-4" label="How does login work?" navigate="/chats/4">
        <:leading><.icon name="chat-bubble-left" /></:leading>
        <:action label="Delete" icon="trash" phx-click="delete-chat" phx-value-id="4" />
      </.chat_item>
  """
  attr(:id, :string, default: nil, doc: "Element id. Give one to a chat with `:subnav`.")
  attr(:label, :string, required: true, doc: "The name of the chat.")

  attr(:status, :string,
    default: "idle",
    values: ~w(idle working waiting),
    doc: "`working` turns the ring, `waiting` puts the mark in it: it needs a person."
  )

  attr(:done, :integer, default: nil, doc: "How many tasks are done.")
  attr(:total, :integer, default: nil, doc: "How many tasks there are. Over 999 shows percent.")

  attr(:description, :string,
    default: nil,
    doc: "Who it is, for screen readers and beside the strip, such as `your ChatGPT`."
  )

  attr(:active, :boolean, default: false, doc: "This chat is open now.")
  attr(:open, :boolean, default: false, doc: "Shows the `:subnav`, until a person toggles it.")
  attr(:navigate, :string, default: nil, doc: "Go to another LiveView.")
  attr(:patch, :string, default: nil, doc: "Change the URL of this LiveView.")
  attr(:href, :string, default: nil, doc: "Load a page.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes, for the link.")

  slot(:leading, doc: "Your own icon instead of the ring, for a chat without tasks.")
  slot(:subnav, doc: "The `chat_item/1`s below this one.")

  slot :action, doc: "Icon button at the end of the row, shown on hover and focus." do
    attr(:label, :string, required: true, doc: "Name of the button.")
    attr(:icon, :string, doc: "Icon name.")
    attr(:"phx-click", :any, doc: "Event or `JS` command.")
    attr(:"phx-value-id", :string, doc: "Sent with the click.")
    attr(:"phx-target", :any, doc: "LiveView target for the click.")
  end

  def chat_item(assigns) do
    ~H"""
    <Layout.nav_item
      id={@id}
      label={@label}
      description={words(assigns)}
      active={@active}
      open={@open}
      navigate={@navigate}
      patch={@patch}
      href={@href}
      class={["lui-chat-item", @class]}
      data-status={@status || "idle"}
      {@rest}
    >
      <:leading>
        <.chat_ring :if={@leading == []} status={@status} done={@done} total={@total}>
          {letters(@label)}
        </.chat_ring>
        <span :if={@leading != []} class="lui-chat-ring" data-plain>
          {render_slot(@leading)}<b>{letters(@label)}</b>
        </span>
      </:leading>
      <:trailing :if={@total}>{amount(@done || 0, @total)}</:trailing>
      <:action
        :for={action <- @action}
        label={action.label}
        icon={action[:icon]}
        phx-click={action[:"phx-click"]}
        phx-value-id={action[:"phx-value-id"]}
        phx-target={action[:"phx-target"]}
      />
      <:subnav :if={@subnav != []}>{render_slot(@subnav)}</:subnav>
    </Layout.nav_item>
    """
  end

  defp amount(done, total) when total > 999, do: "#{round(100 * done / total)}%"
  defp amount(done, total), do: "#{done}/#{total}"

  defp words(assigns) do
    [
      assigns.description,
      case assigns.status do
        "waiting" -> Shared.translate("needs you")
        "working" -> Shared.translate("working")
        _ -> nil
      end,
      assigns.total &&
        Shared.translate("%{done} of %{total} tasks done",
          done: assigns.done || 0,
          total: assigns.total
        )
    ]
    |> Enum.filter(& &1)
    |> case do
      [] -> nil
      words -> Enum.join(words, ", ")
    end
  end

  defp letters(label) do
    label
    |> String.replace(~r/[^\p{L}\p{N}\s]/u, "")
    |> String.split()
    |> Enum.take(2)
    |> case do
      [] -> "?"
      words -> words |> Enum.map_join(&String.first/1) |> String.upcase()
    end
  end

  @doc """
  The mark of a chat: a ring that fills with its tasks. A dot in it says that it needs a person,
  and it turns while the chat works.

      <.chat_ring status="waiting" done={11} total={28} />

  The large one has room for letters. There the color says who needs a person, and nothing turns:

      <.chat_ring size="lg" status="waiting" done={11} total={28}>BA</.chat_ring>

  Without a `label` a screen reader skips it, so put the state in words next to it. For any other
  amount use `progress/1`, and for the state of one task `status_glyph/1`.
  """
  attr(:status, :string,
    default: "idle",
    values: ~w(idle working waiting),
    doc: "What the chat is doing."
  )

  attr(:done, :integer, default: nil, doc: "How many tasks are done.")
  attr(:total, :integer, default: nil, doc: "How many tasks there are.")
  attr(:size, :string, default: "md", values: ~w(md lg), doc: "14 or 32px.")
  attr(:label, :string, default: nil, doc: "Name for screen readers, when no text says it.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")
  slot(:inner_block, doc: "One or two letters, shown in the large one.")

  def chat_ring(assigns) do
    # A chat that works on nothing countable has a third of the ring, so that one sees it turn.
    unknown? = assigns.status == "working" and is_nil(assigns.total)

    assigns =
      assign(assigns,
        value: if(unknown?, do: 30, else: assigns.done || 0),
        max: if(unknown?, do: 100, else: assigns.total || 1),
        color: %{"waiting" => "accent", "working" => "info"}[assigns.status] || "neutral"
      )

    ~H"""
    <span
      class={Class.merge(["lui-chat-ring", @class])}
      data-status={@status || "idle"}
      data-size={@size}
      {@rest}
    >
      <Progress.progress shape="ring" value={@value} max={@max} color={@color} label={@label} />
      <b :if={@inner_block != []} aria-hidden="true">{render_slot(@inner_block)}</b>
    </span>
    """
  end
end
