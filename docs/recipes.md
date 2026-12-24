# Recipes

Copy these before writing any list, rail, inbox, or overview page in a lantern app. Never hand-roll rows, glyphs, rings, or rails.

Each recipe is one when-to-use line plus one HEEx block built **only** from lantern components (lantern classes and `--lantern-*` tokens are fine; no raw Tailwind utilities, no arbitrary `text-[Npx]` values). The HEEx is the same source the test suite renders (`test/support/recipes/`).

Swap the fixture assigns (`@ticket`, `@paths`, …) for the host's LiveView assigns. String paths in the recipes compile without verified routes; prefer `~p` in the app.

A whole list, detail, settings or dashboard page is not here: `mix lantern.gen.page` writes it. Which page to start from, and what to use for what, is in [the lantern-page skill](https://github.com/go9/lantern-ui/blob/main/skills/lantern-page/references/pages.md).

Every page of an app but the sign-in page renders one `<.page_shell>`, with the way back in `breadcrumbs` and the page's buttons in `actions`.

- The title of a page is in its header, once: `title` of `page_shell`. Nothing in the body repeats it.
- Tabs switch between views of one thing, and the address holds the open tab. Different things are different pages. What fits on one page has no tabs.

## Fill list pages

**When to use:** The page body is a single `data_table`. Pass `fill` (and give the parent a bounded flex height, e.g. `page_layout fill`) so the rows area scrolls inside the table and pagination stays at the bottom of the viewport. List, cards, and table views all honour this; without `fill` a long list grows and pushes the pager below the fold.

Without `fill`, column headers stick only inside the table wrap's horizontal scrollport (so they stay put while you pan columns), not at the viewport. With `fill`, the wrap is the vertical scroll region and headers pin there. Do not add a second grouped header row; multi-row matrix heads are a later API.

A list is flat: status is a column and a filter, never a heading above rows. Only rows that the reader pinned get a band, with `group` of `data_table`.

## Media grid

**When to use:** A visual collection where each item needs an image, optional selection, a short caption, and actions. `on_select` gets `%{"id" => id, "selected" => selected?}`, and the server keeps what is selected.

```heex
<.media_tile_grid min="180px">
  <.media_tile
    :for={item <- @items}
    id={item.id}
    image_src={item.image_url}
    image_alt={item.name}
    selectable
    selected={item.id in @selected_ids}
    on_select="toggle_item"
  >
    <:caption>
      <strong>{item.name}</strong>
      <span>{item.description}</span>
    </:caption>
  </.media_tile>
</.media_tile_grid>
```

## Metric cards with trends

**When to use:** A compact dashboard summary with a small trend line. Sparklines are decorative unless `sparkline_label` gives an informative trend an accessible name. Tone accents use the theme's semantic tokens; metric and subtitle text keep foreground tokens for light and dark contrast.

```heex
<.stat_grid>
  <:stat
    :for={metric <- @metrics}
    id={metric.id}
    label={metric.label}
    value={metric.value}
    description={metric.context}
    tone={metric.tone}
    sparkline_series={metric.history}
    sparkline_label={metric.trend_label}
  />
</.stat_grid>
```

## Keyboard shortcut hint

**When to use:** A small keycap beside an action label or a shortcut hint in help text. Pass symbolic glyph keys through `keys` so assistive technology receives names such as “Command” and “Shift.”

```heex
<.button variant="outline">
  Save
  <.kbd keys={[:command, "S"]} />
</.button>
```

## Linear-style list row

**When to use:** A dense issue row — priority glyph, id, status glyph, title, tags, progress ring, date — in a flat list.

```heex
<.list_row
  identifier={@ticket.identifier}
  title={@ticket.title}
  parent={@ticket.parent}
  navigate={@ticket.href}
>
  <:leading>
    <.priority_glyph priority={@ticket.priority} />
    <.status_glyph status={@ticket.status} />
  </:leading>
  <:meta>
    <.badge size="sm">{@ticket.tag}</.badge>
    <.progress shape="ring" value={@ticket.completed} max={@ticket.scope} size="sm" />
  </:meta>
  <:trailing>{@ticket.date}</:trailing>
</.list_row>
```

## Ticket list

**When to use:** A ticket index as one flat `data_table`: a status column on each row (glyph + name), rows ordered by status then recency, a status filter with counts, and search. The title and the actions are in `page_shell`. Row click opens the record.

```heex
<.data_table
  id="tickets"
  rows={@tickets}
  meta={@meta}
  path="/tickets"
  fill
  views={["list"]}
  search_field={:title}
  data-lantern-list-nav
>
  <:filter
    field={:status}
    label="Status"
    options={[{"In progress (1)", "in_progress"}, {"To do (1)", "todo"}]}
    prompt="All statuses"
  />
  <:list_item :let={ticket}>
    <.list_row
      identifier={ticket.identifier}
      title={ticket.title}
      parent={ticket.parent}
      navigate={ticket.href}
      selected={ticket.selected}
      data-lantern-list-item
    >
      <:leading>
        <.status_glyph status={ticket.status} />
        <span>{ticket.status |> String.replace("_", " ")}</span>
      </:leading>
      <:meta>
        <.badge size="sm">{ticket.tag}</.badge>
      </:meta>
      <:trailing>{ticket.date}</:trailing>
    </.list_row>
  </:list_item>
</.data_table>
```

## Pinned rows above the others

Only for rows that the reader pinned: they stay above the others in a band. Every other
list is flat. Filter and sort
inside each group on the server, using the same `order_by` and
`order_directions` params for both layouts. Empty groups are omitted; labels
appear only when at least two groups contain rows. Pagination and selection
operate on the combined rows.

```heex
<.data_table id="projects" group={[{"Pinned", @pinned}, {"All projects", @others}]}
  meta={@meta} path="/projects" active_view={@view}>
  <:col :let={row} field={:name} label="Project" sortable>{row.name}</:col>
  <:col :let={row} field={:tickets} label="Tickets" sortable>{row.tickets}</:col>
  <:card :let={row}>{row.name}</:card>
  <:row_action :let={row}>
    <.button id={"pin-#{row.id}"} size="icon-sm" variant="ghost" reveal
      pressed={row.pinned?} label={if row.pinned?, do: "Unpin", else: "Pin"}
      phx-click="pin" phx-value-id={row.id}>
      <.icon name="bookmark" />
    </.button>
  </:row_action>
</.data_table>
```

Sortable column labels supply the non-table Sort select. The direction control
and table headers share one URL builder; sorting keeps the view and filters
and resets the page. Table bands are named rowgroups; card bands are named
lists. `list` layout keeps rows flat. `reveal` works on table/list/card hover
and focus-within, stays visible while pressed, and is always visible on touch.

Live demo: run the QA host and open `/table_bands`. Browser coverage:
`BASE=http://127.0.0.1:4027 node test/qa/table_bands.mjs`.

## Flat table with placeholder row

**When to use:** A dense record table: URL sort and filters, a status/kind column on every row, counted filter chips, an optional cards slot for the narrow layout, and a subdued full-width add/intent row. The add row is a real button (Tab / Enter / Space); do not fake a disabled record. `fill` vs document scroll as in Fill list pages. Row navigate opens the record; extra per-row controls go in `:row_action`, not a second click on the row. Multi-row matrix heads are not this recipe.

```heex
<.data_table
  id="entities"
  rows={@entities}
  meta={@meta}
  path="/entities"
  fill
  row_navigate={& &1.href}
  search_field={:name}
>
  <:filter
    field={:kind}
    label="Kind"
    options={[{"Secret (1)", "secret"}, {"Config (1)", "config"}]}
    prompt="All kinds"
  />
  <:col :let={entity} label="Name" field={:name} sortable>{entity.name}</:col>
  <:col :let={entity} label="Kind">{entity.kind}</:col>
  <:col :let={entity} label="Status">
    <.status_glyph status={entity.status} />
    <span>{entity.status |> String.replace("_", " ")}</span>
  </:col>
  <:card :let={entity}>
    <.list_row identifier={entity.name} title={entity.name} navigate={entity.href}>
      <:leading><.status_glyph status={entity.status} /></:leading>
      <:meta>
        <.badge size="sm">{entity.kind}</.badge>
      </:meta>
    </.list_row>
  </:card>
  <:placeholder label="Add entity" event="add_entity" />
</.data_table>
```

## Three-column inbox

**When to use:** Inbox · reading pane · properties. List on the left, selected record in the middle, side panel on the right.

```heex
<.card_grid>
  <.card flush title={"Inbox · #{@inbox_count}"}>
    <:actions>
      <.button size="icon" variant="ghost" label="Filter" kbd="F">
        <.icon name="funnel" />
      </.button>
    </:actions>
    <div data-lantern-list-nav>
      <.list_row
        :for={item <- @inbox_items}
        identifier={item.identifier}
        title={item.title}
        navigate={item.href}
        selected={item.selected}
        data-lantern-list-item
      >
        <:leading><.status_glyph status={item.status} /></:leading>
        <:meta>
          <.badge size="sm">{item.kind}</.badge>
        </:meta>
      </.list_row>
    </div>
  </.card>
  <.card title={@selected.title} description={@selected.meta}>
    {@selected.body}
  </.card>
  <.card flush title="Properties">
    <.side_panel id="suggestion-panel" aria-label="Suggestion">
      <.side_panel_section title="Properties">
        <.description_list layout="dense">
          <:item label="Status">{@selected.status}</:item>
          <:item label="Source">{@selected.source}</:item>
        </.description_list>
      </.side_panel_section>
    </.side_panel>
  </.card>
</.card_grid>
```

## Project overview

**When to use:** A project hub: a `page_shell` names the project, a progress card leads the content, then a stats strip and flat children. Do not invent a custom overview grid.

```heex
<.page_shell
  id="project-shell"
  title={@project.name}
  breadcrumbs={[%{label: "Projects", navigate: "/projects"}]}
>
  <.stack gap="lg">
    <.card title="Progress" description={@project.summary}>
      <.progress
        shape="ring"
        value={@project.completed}
        max={@project.scope}
        label="Progress"
      >
        {@project.completed} / {@project.scope}
      </.progress>
    </.card>
    <.stat_grid>
      <:stat label="Apps" value={@stats.apps} />
      <:stat label="Databases" value={@stats.databases} />
      <:stat label="Environments" value={@stats.environments} />
    </.stat_grid>
    <.card flush title="Tickets">
      <.list_row
        :for={child <- @children}
        identifier={child.identifier}
        title={child.title}
        navigate={child.href}
      >
        <:leading><.status_glyph status={child.status} /></:leading>
        <:trailing>{child.date}</:trailing>
      </.list_row>
    </.card>
  </.stack>
</.page_shell>
```

## Icon toolbar with kbd hints

**When to use:** Icon-only actions with an accessible label and a keyboard hint in the tooltip. Used on the inbox thread chrome.

```heex
<.card>
  <:actions>
    <.button size="icon" label="Promote to ticket" kbd="P" variant="solid">
      <.icon name="arrow-up-tray" />
    </.button>
    <.button size="icon" label="Snooze" kbd="H" variant="ghost">
      <.icon name="clock" />
    </.button>
    <.button size="icon" label="Mark resolved" kbd="E" variant="ghost">
      <.icon name="check" />
    </.button>
    <.button size="icon" label="More" variant="ghost">
      <.icon name="ellipsis-horizontal" />
    </.button>
  </:actions>
  Inbox thread
</.card>
```

## Capacity strip

**When to use:** N slots · busy · waiting · cost as lantern stats and badges. Do not hand-roll a metric row.

```heex
<.stat_grid>
  <:stat label="Slots" value={@capacity.slots} />
  <:stat label="Busy" value={@capacity.busy} />
  <:stat label="Waiting" value={@capacity.waiting} />
  <:stat label="Cost" value={@capacity.cost} />
</.stat_grid>
<.badge color="warning" size="sm">{@capacity.waiting} waiting</.badge>
<.badge color="success" size="sm">{@capacity.busy} busy</.badge>
```

## Conversation thread

**When to use:** An inbox thread: conversation list, follow-aware transcript, a request to approve in the stream, and a composer that keeps a pending or rejected draft. Do not add a chat framework. `follow={true}` starts at the latest message; scrolling away pauses follow and makes Jump to latest keyboard reachable; appending while the reader is in history must not steal the viewport. Keep `@draft` on send failure (the textarea value is the assign). Give action buttons stable ids so a patch cannot drop focus. Autosize and Enter-to-send are out of scope — use the existing textarea and an explicit Send.

```heex
<.card_grid>
  <.card flush title="Inbox">
    <div data-lantern-list-nav style="max-height: 24rem; overflow-y: auto;">
      <.list_row
        :for={thread <- @threads}
        identifier={thread.identifier}
        title={thread.title}
        description={thread.preview}
        navigate={thread.href}
        selected={thread.selected}
        data-lantern-list-item
      >
        <:leading><.avatar size="sm" initials={thread.initials} /></:leading>
        <:meta>
          <.badge :if={thread.unread} size="sm" color="info">{thread.unread}</.badge>
        </:meta>
        <:trailing>{thread.date}</:trailing>
      </.list_row>
    </div>
  </.card>
  <.card title={@thread.title} description={@thread.meta}>
    <.message_scroller
      id="thread"
      label="Conversation"
      follow={true}
      busy={@streaming}
      on_seen="seen"
      style="height: 24rem;"
    >
      <.message_scroller_item
        :for={message <- @messages}
        id={"message-#{message.id}"}
        message_id={message.id}
        scroll_anchor={message.role == :assistant}
      >
        <.message
          align={if message.role == :user, do: "end", else: "start"}
          color={if message.role == :user, do: "primary", else: "neutral"}
        >
          <:avatar><.avatar size="sm" initials={message.initials} /></:avatar>
          <:header>{message.author}</:header>
          {message.content}
          <:footer>{message.at}</:footer>
        </.message>
      </.message_scroller_item>
      <.message_scroller_item
        :if={@action}
        id={"action-#{@action.id}"}
        message_id={"action-#{@action.id}"}
      >
        <.message>
          <:header>{@action.title}</:header>
          <p>{@action.summary}</p>
          {@action.body}
          <:footer>
            <.button
              id={"action-#{@action.id}-approve"}
              variant="solid"
              phx-click="approve"
              phx-value-id={@action.id}
            >
              Approve
            </.button>
            <.button
              id={"action-#{@action.id}-reject"}
              variant="outline"
              color="danger"
              phx-click="reject"
              phx-value-id={@action.id}
            >
              Reject
            </.button>
          </:footer>
        </.message>
      </.message_scroller_item>
    </.message_scroller>
    <:footer>
      <.stack gap="sm">
        <.alert :if={@send_error} color="danger" title="Message not sent">{@send_error}</.alert>
        <form id="reply-form" phx-change="draft" phx-submit="send">
          <.stack gap="sm">
            <.textarea
              id="composer"
              name="draft"
              value={@draft}
              label="Message"
              rows={3}
              placeholder="Write a reply"
            />
            <.button type="submit" variant="solid" disabled={@streaming}>Send</.button>
          </.stack>
        </form>
      </.stack>
    </:footer>
  </.card>
</.card_grid>
```

## Run trace

**When to use:** A live run or Ask trace: timeline events with disclosure payloads inside a follow-aware scroller. Mark each event as a scroller item (`data-part="item"`, `data-message-id`, optional `data-scroll-anchor`) so append/follow/jump-to-latest reuse Chat Kit. Keep collecting events when the reader has scrolled away — pausing follow is not pausing ingest. Live / paused / done is a text badge (never color or motion alone); the spinner is extra and already static under `prefers-reduced-motion`. Native `details` keep their open state across patches after mount. Events are one flat list; add a filter or a phase column if you need more.

```heex
<.card title={@run.title} description={@run.summary}>
  <:actions>
    <.badge :if={@run.state == :live} color="info" size="sm">Live</.badge>
    <.badge :if={@run.state == :paused} color="warning" size="sm">Paused</.badge>
    <.badge :if={@run.state == :done} color="success" size="sm">Done</.badge>
    <.loading :if={@run.state == :live} size="sm" label="Run is live" />
    <.button :if={@run.state == :live} size="sm" phx-click="pause_run">Pause run</.button>
    <.button :if={@run.state == :paused} size="sm" variant="solid" phx-click="resume_run">
      Resume run
    </.button>
  </:actions>
  <.message_scroller
    id="run-trace"
    label="Run trace"
    follow={@follow}
    busy={@run.state == :live}
    style="height: 24rem;"
  >
    <.timeline>
      <.timeline_item
        :for={event <- @events}
        id={"event-#{event.id}"}
        title={event.title}
        label={event.label}
        at={event.at}
        status={event.status}
        open={event.open}
        data-part="item"
        data-message-id={event.id}
        data-scroll-anchor={event.anchor || nil}
      >
        <:detail :if={event.detail}>
          <.log_view id={"event-#{event.id}-payload"} label="Payload">
            <.log_line
              at={event.at}
              channel={event.channel}
              severity={event.severity}
              text={event.detail}
            />
          </.log_view>
        </:detail>
      </.timeline_item>
    </.timeline>
  </.message_scroller>
</.card>
```

## App shell

**When to use:** Once per app, in `Layouts.app`, around every page. `:sidebar_header` holds a workspace switcher; on the icon rail it should fold to an avatar (`.lui-app[data-collapsed]`). `compact` makes the top bar slim. The path to the page goes in `breadcrumbs` of `page_shell`, not in the `:breadcrumb` slot of the shell. In your app write `<.app_shell>`; the full name is here because of the test that renders it.

```heex
<LanternUI.Components.Layout.app_shell id="demo-app" compact>
  <:brand>
    <.icon name="sparkles" />
    <span class="lui-brand-name">Acme</span>
  </:brand>
  <:header>
    <.badge size="sm" variant="soft">Production</.badge>
  </:header>
  <:actions>
    <.avatar size="sm" initials="AL" />
  </:actions>
  <:sidebar_header>
    <.avatar size="sm" initials="AW" />
    <span class="lui-brand-name">Acme workspace</span>
  </:sidebar_header>
  <:sidebar>
    <.nav_group label="Workspace">
      <.nav_item label="Dashboard" icon="chart-bar" navigate="/" active />
      <.nav_item label="Tickets" icon="document" navigate="/tickets" badge={12} />
      <.nav_item label="Inbox" icon="inbox" navigate="/inbox" badge={3} />
    </.nav_group>
    <.nav_group label="Manage">
      <.nav_item label="Projects" icon="folder" navigate="/projects" />
      <.nav_item label="Settings" icon="adjustments-horizontal" navigate="/settings" />
    </.nav_group>
  </:sidebar>
  <:sidebar_footer>
    <.nav_link label="Documentation" icon="globe-alt" href="/docs" />
  </:sidebar_footer>
  <.page_shell
    id="tickets-shell"
    title="Tickets"
    breadcrumbs={@shell_crumbs}
    actions={[
      %{id: "new", label: "New ticket", icon: "plus", priority: 10, navigate: "/tickets/new"}
    ]}
  >
    <.card title="Getting started" description="Three steps to a finished page.">
      <p style="margin: 0;">
        Pick a block from the recipe index, swap the fixture assigns for the host LiveView assigns, and ship.
      </p>
      <:footer>Blocks render in the default theme and the shadcn preset.</:footer>
    </.card>
  </.page_shell>
</LanternUI.Components.Layout.app_shell>
```

## Chart in a card

A chart draws what the LiveView gives it, so a period, a type or a choice of series is an assign like any other.
`on_select` tells the LiveView which `x` the reader chose, for a panel that shows more about it.

```heex
<.chart_card title="Orders" value={@total}>
  <:actions>
    <.button :for={days <- [7, 30]} size="sm" pressed={@days == days} phx-click="days" phx-value-days={days}>
      {days} days
    </.button>
  </:actions>
  <.time_series_chart
    id="orders"
    type="bar"
    aria_label="Orders per day"
    series={[%{id: "orders", label: "Orders", points: @points}]}
    reference_lines={[%{label: "Average", value: @average}]}
    on_select="open_day"
  />
</.chart_card>
```

```elixir
def handle_event("open_day", %{"chart_id" => "orders", "x" => day}, socket) do
  with {:ok, day} <- Date.from_iso8601(day) do
    {:noreply, assign(socket, orders: Orders.on(day))}
  else
    _ -> {:noreply, socket}
  end
end
```

## Form page

**When to use:** The page creates or edits one record. Each error stands under its field, and nowhere else. `form_actions` has the way out, then the one solid button.

```heex
<.page_shell
  id="ticket-new-shell"
  title="New ticket"
  breadcrumbs={[%{label: "Tickets", navigate: "/tickets"}]}
>
  <.page_container width="narrow">
    <.form
      for={@form}
      id="ticket-form"
      class="lui-form-stack"
      phx-change="validate"
      phx-submit="save"
    >
      <.form_group>
        <.input field={@form[:title]} label="Title" />
        <.textarea field={@form[:body]} label="Description" help_text="Markdown works here." />
        <.select
          field={@form[:status]}
          label="Status"
          options={[{"To do", "todo"}, {"In progress", "in_progress"}]}
          prompt="Pick a status"
        />
      </.form_group>
      <.form_actions>
        <.button variant="ghost" navigate="/tickets">Cancel</.button>
        <.button variant="solid" type="submit">Create ticket</.button>
      </.form_actions>
    </.form>
  </.page_container>
</.page_shell>
```

## Editor page

**When to use:** One long text, such as a template, a prompt or a policy, with its settings and its older versions. The text grows with what is in it and the page scrolls. One solid Save saves the text and the settings together: beside the text it is always in sight, on a phone it is below it. It rests until something changed.

An older version opens in the address (`?version=3`) and only to read. The form stays in the page, hidden, so nothing people typed is lost, also over a reconnect. `draft` keeps the text in the browser when they leave without saving. Show the last few versions, with a link to the others when there are many.

```heex
<.page_shell
  id="template-page"
  title={@template.name}
  breadcrumbs={[%{label: "Templates", navigate: "/templates"}]}
>
  <.form for={@template_form} id="template-form" phx-change="validate" phx-submit="save">
    <.detail_layout>
      <.alert
        :if={@version}
        id={"version-#{@version.number}"}
        color="info"
        phx-mounted={JS.focus(to: "#back-to-your-text")}
      >
        You are reading version {@version.number}.
        <:actions>
          <.button
            id="back-to-your-text"
            size="sm"
            phx-click={JS.focus(to: "#versions [aria-current]") |> JS.patch("/templates/welcome")}
          >
            Back to your text
          </.button>
          <.button
            size="sm"
            phx-click={JS.focus(to: "#versions [aria-current]") |> JS.push("restore")}
            phx-value-number={@version.number}
            data-confirm={@changed? && "This replaces what you have not saved. Go on?"}
          >
            Use this text
          </.button>
        </:actions>
      </.alert>
      <.textarea
        :if={@version}
        id="version-text"
        label="Text"
        value={@version.text}
        readonly
        rows={16}
        max_rows={1000}
      />
      <div hidden={@version != nil}>
        <.textarea
          field={@template_form[:text]}
          label="Text"
          rows={16}
          max_rows={1000}
          draft="template-welcome"
        />
      </div>
      <:rail>
        <.page_section id="settings" title="Settings">
          <.form_group>
            <.input field={@template_form[:subject]} label="Subject" />
            <.select
              field={@template_form[:audience]}
              label="Send to"
              options={["New customers", "Everyone"]}
            />
          </.form_group>
          <.button variant="solid" disabled={!@changed? or @version != nil}>Save</.button>
        </.page_section>
        <.page_section id="versions" title="Versions">
          <.list_rows label="Versions">
            <.list_row
              :for={version <- @versions}
              title={"Version #{version.number}"}
              patch={"/templates/welcome?version=#{version.number}"}
              selected={version == (@version || hd(@versions))}
            >
              <:trailing><.relative_time datetime={version.saved_at} format="short" /></:trailing>
            </.list_row>
          </.list_rows>
        </.page_section>
      </:rail>
    </.detail_layout>
  </.form>
</.page_shell>
```

```elixir
def handle_params(params, _uri, socket) do
  # The newest first. An unknown number opens the text itself.
  version = Enum.find(socket.assigns.versions, &(to_string(&1.number) == params["version"]))
  {:noreply, assign(socket, :version, version)}
end

def handle_event("validate", %{"template" => params}, socket),
  do: {:noreply, assign_form(socket, params)}

def handle_event("restore", %{"number" => number}, socket) do
  version = Enum.find(socket.assigns.versions, &(to_string(&1.number) == number))

  {:noreply,
   socket
   |> assign_form(Map.put(socket.assigns.template_form.params, "text", version.text))
   |> LanternUI.clear_draft("template_text")
   |> push_patch(to: "/templates/welcome")}
end

# `changed?` compares with what is saved, so Save rests again when people undo what they typed.
defp assign_form(socket, params) do
  saved = socket.assigns.saved
  assign(socket, template_form: to_form(params, as: :template), changed?: Map.take(params, Map.keys(saved)) != saved)
end
```

`save` stores the text and a new version, calls `assign_form/2` with the new `@saved`, and `LanternUI.clear_draft("template_text")`.

## Request log

**When to use:** Many calls, events or deliveries that people skim, with the open one beside the list: API requests, webhooks, jobs. When a record has more to show than fits beside a table, give it a page of its own and use `row_navigate`.

The open call is in the address (`?request=…`), beside the search and the filters, so a link shows the same and the back button closes it. Where there is no room for both, the panel takes the place of the table. `on_close` brings the focus into the panel, lets Escape close it, and brings the focus back to the row. `8rem` is what your header and the edges of the page take.

```heex
<.page_shell id="requests-page" title="Requests">
  <div style="display: flex; gap: 1rem; height: calc(100dvh - 8rem); container-type: inline-size;">
    <.data_table
      id="requests"
      rows={@requests}
      meta={@meta}
      path="/requests"
      fill
      flush
      density="compact"
      search_field={:path}
      row_patch={@open}
      current_id={@request && @request.id}
      data-lantern-list-nav
    >
      <:tab label="All" />
      <:tab label="Failed" count={@failed} filters={[%{field: "failed", value: "true"}]} />
      <:col :let={request} label="Request" truncate>{request.method} {request.path}</:col>
      <:col :let={request} label="Status">
        <.badge color={if request.status < 400, do: "success", else: "danger"}>
          {request.status}
        </.badge>
      </:col>
      <:col :let={request} label="Duration" numeric hide_below="sm">{request.duration} ms</:col>
      <:col :let={request} label="Time" numeric>
        <.relative_time datetime={request.at} format="time" />
      </:col>
      <:empty>
        <.empty_state kind="no_match" title="No requests match">
          <:actions><.button patch="/requests">Clear filters</.button></:actions>
        </.empty_state>
      </:empty>
    </.data_table>
    <.side_panel
      id="request"
      open={@params["request"] != nil}
      on_close={JS.patch(@list_path)}
      aria-label="Request"
      style="width: 26rem;"
    >
      <.side_panel_section :if={@params["request"]}>
        <.page_section title={
          if @request,
            do: "#{@request.method} #{@request.path}",
            else: "This request is not in the log any more"
        }>
          <:actions>
            <.button
              size="icon-sm"
              variant="ghost"
              label="Close"
              patch={@list_path}
            >
              <.icon name="x-mark" />
            </.button>
          </:actions>
          <.description_list :if={@request} layout="dense">
            <:item label="Status">{@request.status}</:item>
            <:item label="Time"><.relative_time datetime={@request.at} format="full" /></:item>
            <:item label="Duration">{@request.duration} ms</:item>
            <:item label="Request ID">{@request.id}</:item>
            <:item label="Key">{@request.key}</:item>
          </.description_list>
        </.page_section>
      </.side_panel_section>
      <.log_view :if={@request} id={"response-#{@request.id}"} label="Response" wrap copy>
        <.log_line :for={line <- @request.response} text={line} />
        <:empty>No content</:empty>
      </.log_view>
    </.side_panel>
  </div>
</.page_shell>
```

```elixir
def handle_params(params, _uri, socket) do
  {requests, meta} = Requests.list(params)
  # Without the open request, so opening another one does not send every row again.
  list = Map.delete(params, "request")

  {:noreply,
   assign(socket,
     params: params,
     requests: requests,
     meta: meta,
     failed: Requests.count_failed(),
     # `nil` for an id that is not in the log any more; the panel says so.
     request: params["request"] && Requests.get(params["request"]),
     list_path: "/requests?#{Plug.Conn.Query.encode(list)}",
     open: &"/requests?#{Plug.Conn.Query.encode(Map.put(list, "request", &1.id))}"
   )}
end
```

## Sign-in page

**When to use:** The page signs someone in — a centered card, one primary action, SSO second, and a muted invite line. No app shell, no sidebar.

```heex
<div style="max-width: 400px; margin: 3rem auto 0;">
  <.card title="Welcome back" description="Sign in to your workspace.">
    <.stack gap="md">
      <div style="display: flex; align-items: center; gap: 0.5rem;">
        <.icon name="sparkles" />
        <span class="lui-brand-name">Acme</span>
      </div>
      <.input
        id="login-email"
        name="email"
        type="email"
        label="Email"
        placeholder="ada@acme.test"
        autocomplete="email"
      />
      <.input
        id="login-password"
        name="password"
        type="password"
        label="Password"
        placeholder="••••••••"
        autocomplete="current-password"
        errors={["is incorrect — try again or reset it"]}
      />
      <.button variant="solid" style="width: 100%;">Sign in</.button>
      <.separator text="or continue with" />
      <.button variant="outline" style="width: 100%;">Continue with SSO</.button>
    </.stack>
    <:footer>No account yet? Ask your workspace admin for an invite.</:footer>
  </.card>
</div>
```

## Destructive action, and the empty, loading and error states

**When to use:** The page ends something — the danger card carries the trigger, an `alert_dialog` states the consequence, and the same page shows the empty, loading, and error states so none of them ships unstyled.

```heex
<.page_shell id="danger-shell" title="Danger zone" breadcrumbs={@shell_crumbs}>
  <.stack gap="lg" style="max-width: 1120px; margin: 0 auto;">
    <.card
      title="Delete workspace"
      description="Removes every ticket, inbox item, and invite. This cannot be undone."
    >
      <.button variant="solid" color="danger">Delete workspace…</.button>
    </.card>
    <.alert_dialog id="delete-workspace" open>
      <:title>Delete this workspace?</:title>
      <:description>
        Every ticket, inbox item, and invite goes with it. Type the workspace name to confirm.
      </:description>
      <:cancel><.button variant="outline">Cancel</.button></:cancel>
      <:actions><.button variant="solid" color="danger">Delete workspace</.button></:actions>
    </.alert_dialog>
    <.card_grid min="16rem">
      <.card title="Empty">
        <.empty_state icon="document" title="No tickets yet">
          Create the first one to get the list going.
          <:actions><.button size="sm" variant="solid">New ticket</.button></:actions>
        </.empty_state>
      </.card>
      <.card title="Loading">
        <.stack gap="sm">
          <.loading label="Loading tickets…" />
          <.skeleton style="height: 0.875rem;" />
          <.skeleton style="height: 0.875rem; width: 62%;" />
        </.stack>
      </.card>
      <.card title="Error">
        <.stack gap="sm">
          <.alert color="danger" title="Tickets didn't load">
            The request timed out. Check your connection and try again.
          </.alert>
          <div><.button size="sm" variant="outline">Retry</.button></div>
        </.stack>
      </.card>
    </.card_grid>
  </.stack>
</.page_shell>
```
## Environment tree

**When to use:** Nested environments, sources, or column choosers. Controlled `current_id` is the node the app is showing; `open_ids` are the open parents. Keyboard focus can move independently until Enter/Space selects. No drag-and-drop, no multi-select, no grouped list bands.

```heex
<.tree :let={t}
  id="envs"
  label="Environments"
  current_id={@current_id}
  open_ids={@expanded_ids}
  on_select="tree_select"
  on_toggle="tree_toggle"
>
  <.tree_item tree={t} id="prod" label="production">
    <.tree_item tree={t} id="prod-api" label="api" />
    <.tree_item tree={t} id="prod-web" label="web" />
  </.tree_item>
  <.tree_item tree={t} id="staging" label="staging" />
</.tree>
```

## Row thumbnails

**When to use:** Every table column that shows an item with its image. A row without one keeps the same space, so all names line up.

```heex
<:col :let={row} label="Item">
  <span class="lui-thumbnail-cell">
    <.thumbnail id={"item-#{row.id}-image"} src={row.image_url} alt={row.name} size="sm" />
    <span class="lui-thumbnail-cell-text">
      <.link navigate={row.path} title={row.name}>{row.name}</.link>
      <span :if={row.set_name} class="lui-thumbnail-cell-sub">{row.set_name}</span>
    </span>
  </span>
</:col>
```

## Resizable list and detail

**When to use:** People compare a list with the record next to it and want to choose the widths. `side_panel` is the panel they can close but not resize.

```heex
<.split_pane id="suggestions" label="Suggestions list width"
  storage_key={"#{@user.id}:#{@project.id}:suggestions"}
  mobile_pane={if @selected, do: "secondary", else: "primary"}>
  <:primary>{render_slot(@reports)}</:primary>
  <:secondary>{render_slot(@detail)}</:secondary>
</.split_pane>
```

Below 48rem only the pane named in `mobile_pane` shows, so put a way back to the list in the detail.

## Dependency topology

Use `flow_canvas` for a project's apps, databases and buckets and what joins them. Columns
follow the edges, so any graph draws, also one with a cycle. Build `nodes` for the chosen
environment and render again when it changes. The `:node` slot shows the state in words, not
only in color. Put the detail of the selected box in a panel next to the canvas.

```heex
<.flow_canvas
  id="services"
  label={"#{@project.name} on #{@env.name}"}
  nodes={@nodes}
  edges={@edges}
  selected={@picked}
  on_select="pick"
>
  <:node :let={node}>
    {node.label} <.badge :if={node.state != :ok} color="warning">{node.state}</.badge>
  </:node>
</.flow_canvas>
```

With `on_connect` people draw the lines themselves: give a box an `output` and list in
`accepts` what it takes. Use `empty_state` for a project without components.

## Reviewing a text change

Use `diff_viewer` wherever a person approves or adopts a changed text: a
workflow contract (server vs draft), an AGENTS.md or skill revision, a profile
revision, or a `.env` import. Pass the two texts; it diffs by line and collapses
long unchanged runs (`context`, default 3).

```heex
<.diff_viewer id="contract-diff" old={@server} new={@draft} old_label="Server" new_label="Draft" />
<.button phx-click="adopt">Adopt draft</.button>
```

Use `mode={:split}` when the two sides are compared line for line (contract
reconcile); the default unified view fits narrow columns and sheets. Adopt,
restore and approve actions belong to the caller, beside the viewer. The
component shows exactly the text it is given, so for a secrets import diff key
names only and never pass values. Changed lines are marked with `+` / `−` and
screen-reader text, and the region is keyboard-scrollable. See the `/diff_viewer`
QA demo (`test/qa/server.exs`).
