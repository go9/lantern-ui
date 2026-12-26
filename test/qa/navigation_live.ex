defmodule LanternUI.QA.NavigationLive do
  @moduledoc false
  use Phoenix.LiveView
  use LanternUI

  def mount(_params, _session, socket),
    do: {:ok, assign(socket, folded: false, count: 3, got: [], date?: true)}

  def handle_params(params, _uri, socket),
    do:
      {:noreply,
       assign(socket, params: params, case: params["case"], folded: params["folded"] == "1")}

  def handle_event("fold", _, socket), do: {:noreply, update(socket, :folded, &(!&1))}

  def handle_event("date", _, socket), do: {:noreply, update(socket, :date?, &(!&1))}

  def handle_event("change", params, socket),
    do: {:noreply, update(socket, :got, &[params["user"] | &1])}

  def handle_event(_, _, socket), do: {:noreply, socket}

  defp long, do: "The key that the deploy script uses at night"

  # A name without a mark, and a header with nothing in it, or only the space around an `:if`.
  def render(%{case: "header-empty"} = assigns) do
    ~H"""
    <.app_shell id="qa-empty">
      <:brand>Northwind Ltd</:brand>
      <:header :if={!@params["blank"]}></:header>
      <:header :if={@params["blank"]}>
        <span :if={@folded}>Production</span>
      </:header>
      <:actions>
        <.button size="sm">New</.button>
        <.button size="icon-sm" variant="ghost" label="Inbox"><.icon name="inbox" /></.button>
        <.button size="icon-sm" variant="ghost" label="Account"><.icon name="user" /></.button>
      </:actions>
      <:sidebar><.nav_item label="First" icon="folder" navigate="/navigation" /></:sidebar>
      Page
    </.app_shell>
    """
  end

  def render(%{case: "header-" <> brand} = assigns) do
    assigns = assign(assigns, brand: brand)

    ~H"""
    <.app_shell id="qa-header">
      <:brand :if={@brand == "icon"}>
        <.icon name="sparkles" /> <span>Acme International</span>
      </:brand>
      <:brand :if={@brand == "short"}><.icon name="sparkles" /> <span>Acme</span></:brand>
      <:brand :if={@brand == "link"}>
        <a href="/" style="display: flex; align-items: center; gap: 8px">
          <svg viewBox="0 0 20 20" width="20" height="20"><circle cx="10" cy="10" r="10" /></svg>
          Lantern
        </a>
      </:brand>
      <:brand :if={@brand == "text"}>Acme International Holdings</:brand>
      <:brand :if={@brand == "span"}><span>Acme</span></:brand>
      <:header>
        <.dropdown label="Production workspace">Staging</.dropdown>
      </:header>
      <:actions>
        <.button size="sm">New ticket</.button>
        <.dropdown>
          <:toggle>
            <button type="button" aria-label="Account" style="all: unset">
              <.avatar size="sm" initials="AL" />
            </button>
          </:toggle>
          Sign out
        </.dropdown>
      </:actions>
      <:sidebar><.nav_item label="First" icon="folder" navigate="/navigation" /></:sidebar>
      Page
    </.app_shell>
    """
  end

  # Plain buttons, one more action and a badge that sticks out of its button.
  def render(%{case: "crowd"} = assigns) do
    ~H"""
    <.app_shell id="qa-crowd">
      <:brand><.icon name="sparkles" /> <span>Acme</span></:brand>
      <:header><button type="button">Production workspace</button></:header>
      <:actions>
        <button type="button">Invite people</button>
        <.button size="sm">New ticket</.button>
        <.dropdown>
          <:toggle>
            <button type="button" aria-label="Inbox" style="all: unset; position: relative">
              <.icon name="inbox" />
              <i
                id="dot"
                style="position: absolute; top: -6px; right: -6px; width: 12px; height: 12px; background: red"
              ></i>
            </button>
          </:toggle>
          Empty
        </.dropdown>
        <.dropdown>
          <:toggle>
            <button type="button" aria-label="Account" style="all: unset">
              <.avatar size="sm" initials="AL" />
            </button>
          </:toggle>
          Sign out
        </.dropdown>
      </:actions>
      <:sidebar><.nav_item label="First" icon="folder" navigate="/navigation" /></:sidebar>
      Page
    </.app_shell>
    """
  end

  def render(%{case: "compact"} = assigns) do
    ~H"""
    <.app_shell id="qa-compact" compact>
      <:brand><.icon name="sparkles" /> <span>Acme</span></:brand>
      <:header>
        <.breadcrumb items={for i <- 1..4, do: %{label: "A step with a long name #{i}", path: "/"}} />
      </:header>
      <:actions><.button size="sm">New ticket</.button></:actions>
      <:sidebar><.nav_item label="First" icon="folder" navigate="/navigation" /></:sidebar>
      Page
    </.app_shell>
    """
  end

  # A field fades out while a hidden input takes over its id, and comes back.
  def render(%{case: "dates"} = assigns) do
    ~H"""
    <form id="deadline">
      <input type="checkbox" id="none" aria-label="No deadline" phx-click="date" />
      <div :if={@date?} id="field" phx-remove={hide()}>
        <.date_picker id="due" name="due" value="2027-01-24" label="Due" />
      </div>
      <input :if={!@date?} type="hidden" id="due" name="due" value="2027-01-24" />
    </form>
    """
  end

  # `fill`, `flush`, `pick` (two rows are selected) and `current` (the fourth is the open one) in the
  # address switch those on.
  def render(%{case: "table"} = assigns) do
    assigns =
      assign(assigns,
        rows:
          for(i <- 1..30, do: %{id: i, name: "Project number #{i}", tickets: i, owner: "Ada"}),
        meta: %{
          params: %{},
          flop: %{order_by: [:name], order_directions: [:asc]},
          total_count: 30
        },
        fill: is_map_key(assigns.params, "fill"),
        flush: is_map_key(assigns.params, "flush"),
        picked: if(is_map_key(assigns.params, "pick"), do: [1, 2], else: [])
      )

    ~H"""
    <div style={@fill && "display: flex; flex-direction: column; height: 100dvh"}>
      <.data_table
        id="projects"
        rows={@rows}
        meta={@meta}
        path="/navigation"
        fill={@fill}
        flush={@flush}
        selected_ids={@picked}
        current_id={@params["current"] && 4}
        pagination={false}
      >
        <:col :let={row} field={:name} label="Name of the project" sortable>{row.name}</:col>
        <:col :let={row} field={:tickets} label="Tickets that are open" sortable>{row.tickets}</:col>
        <:col :let={row} field={:owner} label="Owner of the project" sortable>{row.owner}</:col>
        <:col :let={row} field={:state} label="State of the project" sortable>Open {row.id}</:col>
        <:col :let={row} :for={_ <- 1..9} label="Notes">{row.id}</:col>
        <:bulk_action label="Archive" event="archive" />
      </.data_table>
    </div>
    """
  end

  def render(%{case: "split"} = assigns) do
    ~H"""
    <div id="alone" style="height: 300px"><.pane id="p1" /></div>
    <div id="column" style="height: 300px; display: flex; flex-direction: column">
      <h2 style="margin: 0 0 16px">Tickets</h2>
      <.pane id="p2" />
    </div>
    <div id="block" style="height: 300px">
      <h2 style="margin: 0 0 16px">Tickets</h2>
      <.pane id="p3" />
    </div>
    """
  end

  def render(%{case: "settings"} = assigns) do
    ~H"""
    <.settings_page
      title={"Workspace" <> String.duplicate("x", 80)}
      description={String.duplicate("y", 80)}
    >
      <.settings_section title={String.duplicate("z", 80)} description={String.duplicate("d", 80)}>
        <.table>
          <.table_body>
            <.table_row :for={name <- ["Priya Shah", "Tom Green"]}>
              <:cell>{name}</:cell>
              <:cell>{String.downcase(String.replace(name, " ", "."))}@example.com</:cell>
              <:cell>Administrator</:cell>
              <:cell><.button size="sm">Remove</.button></:cell>
            </.table_row>
          </.table_body>
        </.table>
      </.settings_section>
      <.danger_zone title={String.duplicate("g", 80)}>
        <.danger_zone_item title={String.duplicate("t", 80)} description={String.duplicate("e", 80)}>
          <:actions><.button>Delete</.button></:actions>
        </.danger_zone_item>
      </.danger_zone>
    </.settings_page>
    """
  end

  # Rows in a phone and in a side column.
  def render(%{case: "rows"} = assigns) do
    ~H"""
    <div :for={width <- ["358px", "20rem", "280px"]} style={"width: #{width}"}>
      <.list_rows label={width}>
        <.list_row :for={title <- ["Key", long()]} title={title}>
          <:leading><.icon name="folder" /></:leading>
          <:trailing>23 files · 100%</:trailing>
          <:actions>
            <.button size="icon-sm" variant="ghost" label="Open"><.icon name="arrow-right" /></.button>
          </:actions>
        </.list_row>
        <.list_row title={long()}>
          <:trailing>3 h</:trailing>
          <:content>Text</:content>
        </.list_row>
        <.list_row :for={title <- ["Key", long()]} title={title} data-buttons>
          <:actions><.button size="sm">Edit</.button><.button size="sm">Delete</.button></:actions>
        </.list_row>
      </.list_rows>
    </div>
    """
  end

  # Each part with and without `flush`, on a page with a color of its own.
  def render(%{case: "flush"} = assigns) do
    ~H"""
    <div :for={flush <- [false, true]} id={"flush-#{flush}"}>
      <.list_rows flush={flush} columns={2} label="Apps">
        <.list_row :for={title <- ["One", long()]} title={title} phx-click="open">
          <:leading>
            <.avatar flush={flush} size="sm"><svg width="100%" height="100%" /></.avatar>
          </:leading>
          <:trailing>23 files</:trailing>
        </.list_row>
        <.list_row title="Three">
          <:content>Text</:content>
        </.list_row>
        <.show_more label="2 more">
          <.list_row :for={title <- ["Four", "Five"]} title={title} />
        </.show_more>
        <:footer><.button variant="ghost">Load more</.button></:footer>
      </.list_rows>
      <.table :for={sticky <- [false, true]} flush={flush} sticky={sticky}>
        <.table_head>
          <:col>Name</:col><:col>Plan</:col>
        </.table_head>
        <.table_body>
          <.table_row :for={name <- ["Ada", "Tom"]}>
            <:cell>{name}</:cell>
            <:cell>Pro</:cell>
          </.table_row>
        </.table_body>
      </.table>
    </div>
    """
  end

  # A list with a frame in one without, and a wide logo.
  def render(%{case: "nested"} = assigns) do
    ~H"""
    <.list_rows flush columns={2} label="Outer">
      <.list_row title="Opens" id="opens">
        <:content>
          <.list_rows label="Inner"><.list_row title="A" /><.list_row title="B" /></.list_rows>
        </:content>
      </.list_row>
      <.list_row title="Beside" id="beside" phx-click="open" />
    </.list_rows>
    <.avatar flush><img src="/qa-thumbnail.svg" alt="" /></.avatar>
    """
  end

  # As an app has them: a heading, and lists under it.
  def render(%{case: "lined"} = assigns) do
    ~H"""
    <main style="padding: 24px; background: var(--lantern-surface)">
      <.page_section size="lg" title="Integrations" description="What your agents can reach.">
        <:leading>
          <.avatar flush size="lg"><.icon name="cloud" /></.avatar>
        </:leading>
      </.page_section>
      <br />
      <.page_section :for={columns <- [1, 2]} title="Connected">
        <.list_rows flush columns={columns} size="lg" label="Connected" id={"c#{columns}"}>
          <.list_row
            :for={i <- 1..4}
            title={"Row #{i}"}
            description="Reads tables and views"
            selected={i == 4}
            navigate="/navigation"
          >
            <:leading>
              <.avatar flush size="sm">
                <.icon :if={i < 3} name="cloud" />{if i > 2, do: "R"}
              </.avatar>
            </:leading>
            <:trailing>Today</:trailing>
          </.list_row>
          <.show_more label="Show all 7" less_label="Show fewer">
            <.list_row :for={i <- 5..7} title={"Row #{i}"} description="More" navigate="/navigation" />
          </.show_more>
        </.list_rows>
      </.page_section>
    </main>
    """
  end

  def render(%{case: "steps"} = assigns) do
    ~H"""
    <.page_section size="lg" title={String.duplicate("t", 80)} description={long()}>
      <:leading><.avatar flush size="lg" initials="A" /></:leading>
      <:actions><.button>Open</.button></:actions>
    </.page_section>
    <.steps label="Connect">
      <:step title={String.duplicate("w", 80)} description={long()} state="done">
        <.button>Open</.button>
      </:step>
      <:step title="Paste it" state="current">
        <.input id="token" name="token" value="" aria-label="Token" />
      </:step>
      <:step title="Use it" />
    </.steps>
    """
  end

  def render(%{case: "forms"} = assigns) do
    ~H"""
    <.settings_form
      :for={field <- ~w(email password)}
      id={field}
      for={to_form(%{}, as: :user)}
      title={field}
      phx-change="change"
    >
      <input type="text" name={"user[#{field}]"} value={Enum.find_value(@got, & &1[field])} />
    </.settings_form>
    <pre id="got">{Jason.encode!(@got)}</pre>
    """
  end

  def render(assigns) do
    ~H"""
    <.app_shell id="qa-fold" collapsed={@folded}>
      <:brand>Acme</:brand>
      <:sidebar><.nav_item label="First" icon="folder" navigate="/navigation" /></:sidebar>
      <button id="fold" phx-click="fold">fold</button>
    </.app_shell>
    """
  end

  defp hide,
    do: Phoenix.LiveView.JS.hide(transition: {"fade", "opacity-100", "opacity-0"}, time: 300)

  defp pane(assigns) do
    ~H"""
    <.split_pane id={@id} label="Width">
      <:primary>List</:primary>
      <:secondary>Detail</:secondary>
    </.split_pane>
    """
  end
end
