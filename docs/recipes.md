# Recipes

Copy these before writing any list, rail, inbox, or overview page in a lantern app. Never hand-roll rows, glyphs, rings, or rails.

Each recipe is one when-to-use line plus one HEEx block built **only** from lantern components (lantern classes and `--lantern-*` tokens are fine; no raw Tailwind utilities, no arbitrary `text-[Npx]` values). The HEEx is the same source the test suite renders (`test/support/recipes/`).

Swap the fixture assigns (`@ticket`, `@paths`, …) for the host's LiveView assigns. String paths in the recipes compile without verified routes; prefer `~p` in the app.

A whole list, detail, settings or dashboard page is not here: `mix lantern.gen.page` writes it. Which page to start from, and what to use for what, is in [the lantern-page skill](https://github.com/go9/lantern-ui/blob/main/skills/lantern-page/references/pages.md).

Every page of an app but the sign-in page renders one `<.page_shell layout="strip">`, with the way back in `breadcrumbs` and the page's buttons in `actions`.

- The title of a page is in its header, once: `title` of `page_shell`. Nothing in the body repeats it.
- Tabs switch between views of one thing, and the address holds the open tab. Different things are different pages. What fits on one page has no tabs.

## Fill list pages

**When to use:** The page body is a single `data_table`. Pass `fill` (and give the parent a bounded flex height, e.g. `page_layout fill`) so the rows area scrolls inside the table and pagination stays at the bottom of the viewport. List, cards, and table views all honour this; without `fill` a long list grows and pushes the pager below the fold.

Without `fill`, column headers stick only inside the table wrap's horizontal scrollport (so they stay put while you pan columns), not at the viewport. With `fill`, the wrap is the vertical scroll region and headers pin there. Do not add a second grouped header row; multi-row matrix heads are a later API.

A list is flat: status is a column and a filter, never a heading above rows. Only rows that the reader pinned get a band, with `group` of `data_table`.

## Media grid

**When to use:** A visual collection where each item needs an image, optional selection, a short caption, and actions. Supply `on_select` for server-owned selection; the component keeps the checkbox and its event hook keyboard accessible.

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

## Counted stage filters

**When to use:** Counts are the filter for one flat list. Use `funnel_line` with
`:stage` values, labels, and counts; set `overflow` for secondary buckets that
should disappear at zero. Keep the selected empty bucket visible until the host
changes selection. Do not add a second filter menu or repeat the total. See the
[recipe and interactive demo](funnel-line.md) for the Suggestions example,
server event, and keyboard contract.

## Metric cards with trends

**When to use:** A compact dashboard summary with a small trend line. Sparklines are decorative unless `sparkline_label` gives an informative trend an accessible name. Tone accents use the theme's semantic tokens; metric and subtitle text keep foreground tokens for light and dark contrast.

```heex
<.stat_grid>
  <:stat
    :for={metric <- @metrics}
    id={metric.id}
    label={metric.label}
    value={metric.value}
    subtitle={metric.context}
    tone={metric.tone}
    sparkline_series={metric.history}
    sparkline_label={metric.trend_label}
  />
</.stat_grid>
```

## Date range filter

**When to use:** A dashboard date filter with standard presets and a custom range. The selected preset owns its calculated dates; custom mode keeps the caller's dates. Supply `today` (and `time_zone` when deriving it) when the page needs reproducible ranges. The popover traps focus while open.

```heex
<.date_range_popover
  id="activity-range"
  preset={@range["preset"]}
  start_date={@range["start_date"]}
  end_date={@range["end_date"]}
  today={@today}
  time_zone="Etc/UTC"
  phx-change="range_changed"
/>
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
        <span>{ticket.status |> Atom.to_string() |> String.replace("_", " ")}</span>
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
The existing `sync_glyph` set includes `queued`, `paused`, `stale`, `blocked`
(over allowance), and `off` (RAG off); pair each with visible text.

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
    <span>{entity.status |> Atom.to_string() |> String.replace("_", " ")}</span>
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

**When to use:** Inbox · reading pane · properties. List on the left, selected record in the middle, inspector on the right.

```heex
<.card_grid>
  <.card flush title={"Inbox · #{@inbox_count}"}>
    <:actions>
      <.button size="icon" variant="ghost" label="Filter" kbd="F">
        <.icon name="funnel" />
      </.button>
    </:actions>
    <.scroll_area label="Inbox" data-lantern-list-nav>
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
    </.scroll_area>
  </.card>
  <.card title={@selected.title} description={@selected.meta}>
    {@selected.body}
  </.card>
  <.card flush title="Properties">
    <.inspector aria-label="Suggestion">
      <.inspector_section title="Properties">
        <.description_list layout="dense">
          <:item label="Status">{@selected.status}</:item>
          <:item label="Source">{@selected.source}</:item>
        </.description_list>
      </.inspector_section>
    </.inspector>
  </.card>
</.card_grid>
```

## Project overview

**When to use:** A project hub: a `page_shell` names the project, a progress card leads the content, then a stats strip and flat children. Do not invent a custom overview grid.

```heex
<.page_shell
  id="project-shell"
  layout="strip"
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
    <.scroll_area label="Threads" data-lantern-list-nav style="max-height: 24rem;">
      <.list_row
        :for={thread <- @threads}
        identifier={thread.identifier}
        title={thread.title}
        subtitle={thread.preview}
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
    </.scroll_area>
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
    layout="strip"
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
  layout="strip"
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
<.page_shell id="danger-shell" layout="strip" title="Danger zone" breadcrumbs={@shell_crumbs}>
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
      <:action><.button variant="solid" color="danger">Delete workspace</.button></:action>
    </.alert_dialog>
    <.card_grid min="16rem">
      <.card title="Empty">
        <.empty_state icon="document" title="No tickets yet">
          Create the first one to get the list going.
          <:action><.button size="sm" variant="solid">New ticket</.button></:action>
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

**When to use:** Nested environments, sources, or column choosers. Controlled `current_id` is the node the app is showing; `expanded_ids` are the open parents. Keyboard focus can move independently until Enter/Space selects. No drag-and-drop, no multi-select, no grouped list bands.

```heex
<.tree :let={t}
  id="envs"
  label="Environments"
  current_id={@current_id}
  expanded_ids={@expanded_ids}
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

Use this one cell for every item column so thumbnails, titles and subtitles line
up in every table. The thumbnail slot is fixed: rows without a source, and rows
whose image fails to load, show the same neutral placeholder. Title and
subtitle stack beside the thumbnail; the title clamps at two lines, the
subtitle at one. Give each
thumbnail a stable ID. Image rows open a larger preview on hover or keyboard focus.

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

Per-row menus go in `:row_action` as `row_menu/1` (named "Row actions", 40px
target). Mark low-value columns `hide_below="sm" | "md" | "lg"` so they drop
when the table is narrower than that; anything still too wide scrolls with a
faded edge.

## Provenance beside an existing editor

Use `provenance_badge` in the environment entity Source column or profile
assignment row, with `source` naming the actual parent. Render a caller-owned
Revert button only in the override's `:revert` slot; keep editing in the existing
field. For Suggestions' Triaged evidence use the server's `current`, `historical`
or `unknown` state, preserving historical hits. Missing state stays Unknown.
See [the API and runnable demo](provenance-badge.md).

```heex
<.provenance_badge state="inherited" source="Production" />
<.provenance_badge state="historical" />
<.provenance_badge />
```

## Resizable list/detail or main/cockpit

`split_pane` composes content; it does not fetch records or open a conversation.
Use it for Suggestions operator list/detail and for the docked main/cockpit on
project pages (including Work/Factory). The latter hosts `message_scroller`,
while Project Ask keeps its own Q/A page. Existing `side_panel` remains the
collapsible, non-resizable inspector.

```heex
<.split_pane id="suggestions" label="Suggestions list width"
  storage_key={"#{@user.id}:#{@project.id}:suggestions"}
  mobile_pane={if @selected, do: "secondary", else: "primary"}>
  <:primary>{render_slot(@reports)}</:primary>
  <:secondary>{render_slot(@detail)}</:secondary>
</.split_pane>
```

`size` (35), `min` (20), and `max` (80) are primary-column percentages. For a
main/cockpit split, use e.g. 70/50/85 and put cockpit in `:secondary`. Persisted
percentages adapt when the viewport changes; exact cockpit pixel limits and
its drawer/full-screen/collapse policy belong to the consuming dock layout.
`storage_key` opts into localStorage under `lui-split-pane:`; use trusted user
and project ids and a different suffix per layout. Missing/malformed/blocked
storage uses `size`. A new key on a LiveView patch resets to that scope's width.

Below 48rem only `mobile_pane` (`primary` or `secondary`) is visible, including
to assistive technology. Put selection/Back buttons in your content, update the
attr server-side, and focus the detail heading or returning row with LiveView
JS when navigation calls for it. The component adds no navigation controls.
The separator supports Left/Right, Shift for larger steps, Home/End, RTL and
pointer drag. It has an accessible `label`, controls the derived primary id,
and announces the current percentage. Resizing is immediate with no animation.
The hook owns width and `aria-valuenow`; the server owns mobile selection and
bounds. `size` is an initial default, not a controlled resize value.

Run the QA host and visit `/split_pane` for the interactive demo.

## Compact stage summary

Use `stage_strip` beside a report link in Suggestions. Pass stages in journey
order: Triaged, Drafted, Decided, In work, Shipped, Told. The app derives states
from triage, decisions, the ticket and delivery events; a failed delivery must
remain failed until a successful retry. Do not infer delivery from votes.

```heex
<.stage_strip stages={[
  %{label: "Triaged", state: :done},
  %{label: "Drafted", state: :skipped},
  %{label: "Decided", state: :waiting},
  %{label: "In work", state: :pending},
  %{label: "Shipped", state: :pending},
  %{label: "Told", state: :pending}
]} />
```

The strip announces every label and state as one image. It has no tab stop or
interaction, and no animation under any motion preference. Put keyboard actions
on the report link and trace controls. Use `timeline` for the detailed trace;
`progress` measures an amount and `waterfall` compares durations. See the runnable
`/stage_strip` QA demo (`test/qa/server.exs`) for a report row and all six states.

## Dependency topology

Use `topology_svg` for a project's apps, databases and buckets and the env vars that
wire them. The app owns the graph: build `nodes` for the chosen environment lens
(`state: :absent` for a component that is not on it, `:degraded`/`:failed` for health)
and re-render when the lens select changes. Put the selected node's detail in an
`inspector` (or `split_pane`) next to it, driven by the same `selected` id and
`on_select` event; Open/Add actions live in that panel, not in the graph.

```heex
<.topology_svg
  id="topology"
  label={"#{@project.name} resources on #{@env.name}"}
  on_select="pick_node"
  selected={@picked}
  nodes={@nodes}
  edges={@edges}
/>
```

Nodes are buttons, edges are decorative with a screen-reader list, and the graph pans by
native scroll in a focusable region (no drag hook). Absent nodes stay selectable so the
panel can offer Add. Use `empty_state` for a project with no components, and
`matrix_table` for the environment × component grid. See the `/topology_svg` QA demo.

## Inline citations

**When to use:** Evidence in Ask prose or attached draft context. Use a full source
name for `label`, a compact label in the slot, and omit `number` for attached
context. Handle `preview` in the host LiveView and derive `active` from its
selected source. Keep preview content, source navigation and provenance in the
host. See [citation chip](cite-chip.md) and the `/cite_chip` QA demo.

```heex
<.cite_chip number={1} label="Open citation: lib/search.ex, lines 12–18"
  phx-click="preview" phx-value-source="search">
  search.ex:12–18
</.cite_chip>
<.cite_chip label="Open citation: ticket 212" phx-click="preview" phx-value-source="212">
  #212
</.cite_chip>
<.cite_chip label="Open citation: memory 167" phx-click="preview" phx-value-source="167">
  memory
</.cite_chip>
```

## Host identity in resource lists and creation

Use `<.host_badge host="Fly" />` in the Host column of Apps and Databases,
or once under a resource title beside its separate health glyph. Availability
belongs to the app; pass any host display name without encoding provider policy
in the library.

```heex
<.host_badge host="Fly" />
<.host_badge host="Neon" coming_soon />
```

In a shared Add dialog, put the badge beside a **native disabled radio** for an
unavailable host. The badge is text, never a link, radio, or tab stop; it does
not disable an enclosing control. Keep unavailable hosts out of real resource
rows until the app supports them. Do not add fake provider navigation, resource
health, or preview data to this identity label.

See [the host badge demo and contract](host-badge.md) and the runnable QA page at
`/host_badge` (`MIX_ENV=test mix run --no-halt test/qa/server.exs`).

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

## Cockpit dock (right conversation panel)

`cockpit_dock` is a `side_panel` with a header, a conversation list and one open
thread; it fetches nothing. Collapse/restore is `side_panel_toggle` (stored
choice); `open` and `view` (`list` | `thread`) stay host-owned. Both views stay
mounted, so a composer draft survives a trip to the list. Put the Back button
and focus handling in your content. Put it in `split_pane` `:secondary` for a
resizable main/cockpit, or use it alone at the app shell edge.

```heex
<.cockpit_dock id="cockpit" label="Cockpit" open={@cockpit_open} view={@cockpit_view}>
  <:header><h2>Cockpit</h2></:header>
  <:list>
    <.list_row :for={c <- @conversations} title={c.title} phx-click="open" phx-value-id={c.id} />
  </:list>
  <:thread>
    <.button phx-click="back">Back</.button>
    <.message_scroller id="cockpit-messages">…</.message_scroller>
  </:thread>
</.cockpit_dock>
```

## Environment × component matrix

Use `matrix_table` for a project hub that shows what exists in each
environment: one row per environment (indent forks with `depth`), one column per
app or database, each cell a state with words (`present`, `degraded`, `failed`,
`in_rule`, `absent`). A missing component is a `+` button with a full name
("Add worker to dev/maya"); present cells link to the resource. Collapse
previews into a trailing `table_placeholder_row` ("3 previews"), not a column.
Do not add column groups, a column chooser, or secrets/profile/pool rows to the
hub grid; each of those has its own page.

See [matrix table](matrix-table.md) and the `/matrix_table` QA demo.
