# Dense-app primitives

Small building blocks for list, inbox and overview pages. Styled by default with `--lantern-*` tokens. Register
the hooks bundle for `tabs_list`.

## List row

```heex
<.list_row
  identifier="#241"
  title="Visible progress ring"
  parent="Dense primitives"
  navigate={~p"/tickets/241"}
>
  <:leading><.status_glyph status="in_progress" /></:leading>
  <:meta><.badge size="sm">ui</.badge></:meta>
  <:trailing>Sep 3</:trailing>
</.list_row>
```

Grouped tables and group headers are banned. A page that listed rows under
tinted collapsible group headers becomes one flat list: a status column on
each row, rows ordered by status then recency, and quick-filter chips or a
tabs-free filter — see [Recipes](recipes.md).

## Icon button

```heex
<.button size="icon" label="Toggle panel" kbd="]">
  <.icon name="view-columns" />
</.button>
```

`label` is the accessible name. On `icon-*` sizes the control is wrapped in
`tooltip/1`; `kbd` is the optional hint in that tip.

## Segmented control

```heex
<.tabs_list id="scope" variant="segmented" size="sm" active_tab={@scope} aria-label="View">
  <:tab name="all" patch={~p"/tickets"}>All</:tab>
  <:tab name="active" patch={~p"/tickets?scope=active"}>Active</:tab>
  <:tab name="backlog" patch={~p"/tickets?scope=backlog"}>Backlog</:tab>
</.tabs_list>
```

Give the list an `id` so `LanternTabs` handles arrow-key activation. Pass
`role="radiogroup"` when there is no tab panel.

## Status and priority

```heex
<.status_glyph status="in_progress" /> In progress
<.priority_glyph priority="high" /> High
```

Statuses are `backlog`, `todo`, `in_progress`, `done` and `cancelled`; priorities are `urgent`,
`high`, `medium`, `low` and `none`. For a state of your own, put a `badge` with the word.

## Progress ring

```heex
<.progress shape="ring" value={7} max={19} label="Completion">7 / 19</.progress>
```

`completed`/`scope` is an alias of `value`/`max`. The track uses
`--lantern-border-strong` and the value stroke is thicker, so 7/19 is visible.

## Side panel

```heex
<.button
  size="icon"
  variant="outline"
  label="Properties"
  pressed={@panel_open}
  aria-controls="tickets-panel"
  phx-click="toggle_panel"
>
  <.icon name="view-columns" />
</.button>

<.side_panel id="tickets-panel" open={@panel_open} aria-label="Properties">
  <.side_panel_section title="Properties">
    <.description_list layout="dense">
      <:item label="Repo">my_app</:item>
      <:item label="Status">{@status}</:item>
    </.description_list>
  </.side_panel_section>
</.side_panel>
```

Copyable page compositions that use these primitives live in [Recipes](recipes.md).
