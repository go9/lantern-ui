defmodule LanternUI.Agent.Search do
  @moduledoc """
  `search/1` is a field with its results under it, for a command or a chat. For a window that
  opens with a shortcut use Lantern's `command/1`.
  """
  use Phoenix.Component

  import LanternUI.Components.Icon

  alias LanternUI.Agent.Parts
  alias LanternUI.Class
  alias LanternUI.Shared
  alias Phoenix.LiveView.JS

  @doc """
  It filters the results in the browser while the person types.

      <.search placeholder="Search chats" on_select="open_chat">
        <:result :for={chat <- @chats} id={"chat-" <> chat.id} value={chat.id}>{chat.title}</:result>
      </.search>

  In the LiveView:

      def handle_event("open_chat", %{"value" => id}, socket), do: ...

  With `on_search` you do that, for instance in the database. Results can be links:

      <.search on_search="find" label="Find a ticket">
        <:result :for={ticket <- @found} navigate={"/tickets/" <> ticket.id}>{ticket.title}</:result>
      </.search>

  In the LiveView:

      def handle_event("find", %{"query" => query}, socket), do: ...

  It is not a form, so it can stand in one, such as the `:tools` of a `prompt_bar`.

  In a `popover` it is the list behind a button: of things to add, or of places to go to with
  `navigate`. `group` puts headings between them:

      <.popover id="add">
        <.button>Add</.button>
        <:content>
          <.search on_select="add" multiple limit={50} placeholder="Search skills">
            <:result :for={skill <- @skills} value={skill.id} group={skill.owner}>
              {skill.name}
            </:result>
          </.search>
        </:content>
      </.popover>
  """
  attr(:id, :string, default: nil, doc: "Element id. One is generated without it.")
  attr(:label, :string, default: nil, doc: "Name for screen readers. The placeholder without it.")

  attr(:placeholder, :string,
    default: nil,
    doc: "Shown in the empty field. `Search…` without it."
  )

  attr(:on_select, :any,
    default: nil,
    doc: "Event or `JS` command. It gets the `value` of the chosen result."
  )

  attr(:on_search, :any,
    default: nil,
    doc: "Event or `JS` command that gets the `query`. You filter, and all results show."
  )

  attr(:multiple, :boolean,
    default: false,
    doc: "People pick several, one after the other. In a `popover` it stays open for the next."
  )

  attr(:limit, :integer,
    default: 5,
    doc: "How many show before anything is typed. Without effect with `on_search`."
  )

  attr(:no_results_text, :string,
    default: nil,
    doc: "Shown when nothing matches. Without it: `No results`."
  )

  attr(:description, :string,
    default: nil,
    doc: "What to do then, on a second line. `Adjust your search to try again` without it."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML attributes. `phx-target` is where `on_search` goes.")

  slot :result, doc: "One result. Its content is what people search in." do
    attr(:id, :string,
      doc: "Element id. With one, only new results are sent when they come in front."
    )

    attr(:value, :any, doc: "What `on_select` gets.")

    attr(:group, :string,
      doc: "Heading over this and the next results with the same one. Set `limit` as well."
    )

    attr(:navigate, :string, doc: "Go to another LiveView.")
    attr(:patch, :string, doc: "Change the URL of this LiveView.")
    attr(:href, :string, doc: "Load a page.")
  end

  def search(assigns) do
    placeholder = assigns.placeholder || Shared.translate("Search…")

    assigns =
      assigns
      |> Shared.put_id(assigns.id, "search")
      |> assign(placeholder: placeholder, label: assigns.label || placeholder)
      |> assign(no_results_text: assigns.no_results_text || Shared.translate("No results"))
      |> assign(
        description: assigns.description || Shared.translate("Adjust your search to try again")
      )
      |> assign(limit: assigns.limit || 5)
      |> assign(
        :groups,
        assigns.result
        |> Enum.with_index()
        |> Enum.chunk_by(fn {result, _} -> result[:group] end)
        |> Enum.map(fn [{result, _} | _] = rows -> {result[:group], rows} end)
      )

    ~H"""
    <div
      id={@id}
      class={Class.merge(["lui-agent-card lui-agent-search", @class])}
      role="search"
      aria-label={@label}
      phx-hook="LanternAgentSearch"
      data-on-search={if is_binary(@on_search), do: JS.push(@on_search), else: @on_search}
      data-limit={!@on_search && @limit}
      data-multiple={@multiple}
      {@rest}
    >
      <div class="lui-agent-search-field">
        <.icon name="magnifying-glass" />
        <%!-- No patch changes what is typed here. With an empty `form` it is in no form around it. --%>
        <div id={"#{@id}-field"} phx-update="ignore">
          <input
            type="text"
            form=""
            role="combobox"
            aria-expanded="true"
            aria-controls={"#{@id}-list"}
            aria-autocomplete="list"
            aria-label={@label}
            placeholder={@placeholder}
            autocomplete="off"
          />
        </div>
        <button type="button" data-part="clear" aria-label={Shared.translate("Clear search")} hidden>
          <.icon name="x-mark" />
        </button>
      </div>
      <%!-- Chrome makes what scrolls a tab stop of its own, unless it is told otherwise. --%>
      <div
        id={"#{@id}-list"}
        class="lui-agent-glide"
        role="listbox"
        aria-label={@label}
        tabindex="-1"
      >
        <span class="lui-agent-glide-mark" aria-hidden="true"></span>
        <div
          :for={{group, rows} <- @groups}
          class="lui-agent-search-group"
          role={if group, do: "group", else: "presentation"}
          aria-label={group}
        >
          <div :if={group} class="lui-agent-search-label" aria-hidden="true">{group}</div>
          <.row
            :for={{result, i} <- rows}
            :key={result[:id] || i}
            id={result[:id] || "#{@id}-#{i}"}
            result={result}
            hidden={!@on_search && i >= @limit}
            on_select={@on_select}
          />
        </div>
      </div>
      <div class="lui-agent-search-empty" data-part="empty" hidden={@result != []}>
        <span aria-hidden="true"><.icon name="magnifying-glass" /></span>
        <b>{@no_results_text}</b>
        <span>{@description}</span>
      </div>
      <span id={"#{@id}-status"} class="lui-sr-only" role="status" phx-update="ignore"></span>
    </div>
    """
  end

  attr(:id, :string, required: true)
  attr(:result, :map, required: true)
  attr(:hidden, :boolean, required: true)
  attr(:on_select, :any, required: true)

  defp row(assigns) do
    assigns = assign(assigns, :to, Parts.link_to(assigns.result) |> Keyword.drop([:target, :rel]))

    ~H"""
    <.link
      :if={@to != []}
      id={@id}
      role="option"
      aria-selected="false"
      hidden={@hidden}
      tabindex="-1"
      data-glide-row
      {@to}
    ><span>{render_slot(@result)}</span></.link>
    <div
      :if={@to == []}
      id={@id}
      role="option"
      aria-selected="false"
      hidden={@hidden}
      data-glide-row
      phx-click={@on_select}
      phx-value-value={@result[:value]}
    >
      <span>{render_slot(@result)}</span>
    </div>
    """
  end
end
