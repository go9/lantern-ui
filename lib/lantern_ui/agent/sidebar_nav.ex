defmodule LanternUI.Agent.SidebarNav do
  @moduledoc """
  `sidebar_nav/1` is the column beside a chat app: where you are, where you can go, and the
  chats so far. For the frame around a whole app use Lantern's `app_shell/1`.
  """
  use Phoenix.Component

  import LanternUI.Components.Dropdown, only: [dropdown: 1]
  import LanternUI.Components.Icon

  alias LanternUI.Agent.Parts
  alias LanternUI.Class
  alias LanternUI.Shared
  alias Phoenix.LiveView.JS

  @doc """
  It fills the height it gets. People can fold it to its icons, and the browser remembers that.

      <.sidebar_nav id="sidebar">
        <:logo><.icon name="sparkles" /></:logo>
        <:workspace name="Acme">
          <.dropdown_link navigate="/settings">Workspace settings</.dropdown_link>
        </:workspace>
        <:item label="New chat" navigate="/chats/new"><.icon name="pencil-square" /></:item>
        <:item label="Inbox" navigate="/inbox" count="3" active><.icon name="inbox" /></:item>
        <:chat
          :for={chat <- @chats}
          id={"chat-" <> chat.id}
          label={chat.title}
          patch={"/chats/" <> chat.id}
        />
        <:footer><.button phx-click="upgrade">Upgrade</.button></:footer>
      </.sidebar_nav>

  The search filters the rows in the browser. With `on_search` you do that. With a `:list` of
  your own, each row that has `data-glide-row` is filtered and gets the gliding highlight:

      <.sidebar_nav id="tickets" list_label="Tickets" on_search="find">
        <:list_action>
          <.button size="icon-sm" variant="ghost" aria-label="Filter"><.icon name="funnel" /></.button>
        </:list_action>
        <:list>
          <.link :for={t <- @tickets} navigate={"/tickets/" <> t.id} data-glide-row>{t.title}</.link>
        </:list>
      </.sidebar_nav>

  In the LiveView:

      def handle_event("find", %{"query" => query}, socket), do: ...
  """
  attr(:id, :string,
    default: nil,
    doc: "Element id. With your own, its folded state is remembered."
  )

  attr(:label, :string, default: nil, doc: "Name for screen readers. `Workspace` without it.")
  attr(:list_label, :string, default: nil, doc: "Heading of the list. `Chats` without it.")
  attr(:search, :boolean, default: true, doc: "Let people search in the list.")

  attr(:on_search, :any,
    default: nil,
    doc: "Event or `JS` command that gets the `query`. You filter, and all rows show."
  )

  attr(:collapsible, :boolean, default: true, doc: "People can fold it to its icons.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")

  slot(:logo, doc: "An icon or image before the name of the workspace.")

  slot :workspace, doc: "Its content is the menu under the name: Lantern's `dropdown_*`." do
    attr(:name, :string, doc: "Without a name, the content itself is shown.")
  end

  slot :item, doc: "One place to go. Its content is the icon." do
    attr(:label, :string, required: true, doc: "Its text.")
    attr(:active, :boolean, doc: "People are here now.")
    attr(:count, :any, doc: "A number at the end: `3`, `3/10`.")
    attr(:on_click, :any, doc: "Event or `JS` command.")
    attr(:navigate, :string, doc: "Go to another LiveView.")
    attr(:patch, :string, doc: "Change the URL of this LiveView.")
    attr(:href, :string, doc: "Load a page.")
  end

  slot :chat, doc: "One row of the list. Content, if any, is a mark before the text." do
    attr(:id, :string,
      doc: "Element id of the row. With one, the focus stays on it when others come in front."
    )

    attr(:label, :string, required: true, doc: "Its text.")
    attr(:active, :boolean, doc: "The one that is open now.")
    attr(:count, :any, doc: "A number at the end.")
    attr(:on_click, :any, doc: "Event or `JS` command.")
    attr(:navigate, :string, doc: "Go to another LiveView.")
    attr(:patch, :string, doc: "Change the URL of this LiveView.")
    attr(:href, :string, doc: "Load a page.")
  end

  slot(:list, doc: "Your own list instead of `:chat`.")
  slot(:list_action, doc: "Small icon buttons beside the search.")
  slot(:footer, doc: "At the bottom: one button, or the person who is signed in.")

  def sidebar_nav(assigns) do
    list_label = assigns.list_label || Shared.translate("Chats")
    search = Shared.translate("Search %{list}", list: String.downcase(list_label))

    assigns =
      assigns
      |> assign(:remember, assigns.id)
      |> Shared.put_id(assigns.id, "sidebar")
      |> assign(list_label: list_label, search_label: search)

    ~H"""
    <nav
      id={@id}
      class={Class.merge(["lui-agent-sidebar", @class])}
      aria-label={@label || Shared.translate("Workspace")}
      phx-hook="LanternAgentSidebar"
      phx-mounted={JS.ignore_attributes(["data-collapsed", "data-searching"])}
      data-remember={@remember}
      data-filter={!@on_search}
      {@rest}
    >
      <div class="lui-agent-sidebar-body">
        <div
          :if={@workspace != [] or @logo != [] or @collapsible}
          class="lui-agent-sidebar-head"
        >
          <div :for={workspace <- @workspace} class="lui-agent-sidebar-copy">
            <%= if workspace[:name] do %>
              <.dropdown id={"#{@id}-workspace"} class="lui-agent-sidebar-menu">
                <:toggle>
                  <button type="button" class="lui-agent-sidebar-workspace">
                    {render_slot(@logo)}
                    <span>{workspace.name}</span>
                    <.icon name="chevron-down" />
                  </button>
                </:toggle>
                {render_slot(workspace)}
              </.dropdown>
            <% else %>
              {render_slot(workspace)}
            <% end %>
          </div>
          <button
            :for={
              {part, label} <-
                if(@collapsible,
                  do: [{"collapse", "Collapse sidebar"}, {"expand", "Expand sidebar"}],
                  else: []
                )
            }
            type="button"
            data-part={part}
            aria-label={Shared.translate(label)}
          >
            <svg class="lui-icon" viewBox="0 0 24 24" aria-hidden="true">
              <path d="M5.5 4h13A2.5 2.5 0 0 1 21 6.5v11a2.5 2.5 0 0 1-2.5 2.5h-13A2.5 2.5 0 0 1 3 17.5v-11A2.5 2.5 0 0 1 5.5 4zM8.5 4v16M16 9.5 13.5 12l2.5 2.5" />
            </svg>
          </button>
        </div>
        <Parts.glide :if={@item != []} id={"#{@id}-items"}>
          <ul>
            <.row :for={item <- @item} row={item} item={@item} />
          </ul>
        </Parts.glide>
        <div
          :if={@chat != [] or @list != []}
          class="lui-agent-sidebar-list lui-agent-sidebar-copy"
        >
          <div class="lui-agent-sidebar-label">
            <button
              type="button"
              data-part="fold"
              aria-expanded="true"
              aria-controls={"#{@id}-fold"}
              phx-click={Parts.toggle("#{@id}-fold")}
            >
              <.icon name="chevron-down" /><span>{@list_label}</span>
            </button>
            {render_slot(@list_action)}
            <button
              :if={@search}
              type="button"
              data-part="search"
              aria-label={@search_label}
            >
              <.icon name="magnifying-glass" />
            </button>
            <%!-- No patch changes what is typed here. --%>
            <form
              :if={@search}
              id={"#{@id}-search"}
              role="search"
              phx-change={@on_search}
              phx-submit={@on_search}
            >
              <.icon name="magnifying-glass" />
              <div id={"#{@id}-query"} phx-update="ignore">
                <input
                  type="text"
                  name="query"
                  aria-label={@search_label}
                  placeholder={@search_label}
                  autocomplete="off"
                  phx-debounce="200"
                />
              </div>
              <button type="button" data-part="close" aria-label={Shared.translate("Close search")}>
                <.icon name="x-mark" />
              </button>
            </form>
          </div>
          <Parts.reveal id={"#{@id}-fold"} open={true}>
            <Parts.glide id={"#{@id}-rows"}>
              <ul :if={@list == []}>
                <.row
                  :for={{chat, i} <- Enum.with_index(@chat)}
                  :key={chat[:id] || i}
                  row={chat}
                  chat={@chat}
                />
              </ul>
              {render_slot(@list)}
            </Parts.glide>
            <p
              id={"#{@id}-empty"}
              role="status"
              phx-update="ignore"
              data-text={Shared.translate("No results")}
            >
            </p>
          </Parts.reveal>
        </div>
        <div :if={@footer != []} class="lui-agent-sidebar-foot lui-agent-sidebar-copy">
          {render_slot(@footer)}
        </div>
      </div>
    </nav>
    """
  end

  attr(:row, :map, required: true)
  # Not drawn: LiveView looks up by the slot's own name whether what is inside it changed.
  attr(:item, :list, default: nil)
  attr(:chat, :list, default: nil)

  defp row(assigns) do
    assigns = assign(assigns, :to, Parts.link_to(assigns.row) |> Keyword.drop([:target, :rel]))

    ~H"""
    <li id={@row[:id]}>
      <%= if @to != [] do %>
        <.link
          {@to}
          title={@row.label}
          aria-current={@row[:active] && "page"}
          data-active={@row[:active]}
          data-glide-row
        ><.row_text row={@row} item={@item} chat={@chat} /></.link>
      <% else %>
        <button
          type="button"
          phx-click={@row[:on_click]}
          title={@row.label}
          aria-current={@row[:active] && "true"}
          data-active={@row[:active]}
          data-glide-row
        ><.row_text row={@row} item={@item} chat={@chat} /></button>
      <% end %>
    </li>
    """
  end

  attr(:row, :map, required: true)
  attr(:item, :list, required: true)
  attr(:chat, :list, required: true)

  defp row_text(assigns) do
    ~H"""
    {@row.inner_block && render_slot(@row)}<span>{@row.label}</span><small :if={@row[:count]}>{@row.count}</small>
    """
  end
end
