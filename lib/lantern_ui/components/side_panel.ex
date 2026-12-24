defmodule LanternUI.Components.SidePanel do
  @moduledoc """
  A panel beside the content, for the properties of what is on the page. `side_panel_section/1`
  divides it.

  It stays in the page. For a panel over the page, use `sheet/1`; to let people set the width,
  use `split_pane/1`.
  """
  use Phoenix.Component

  alias LanternUI.Class

  @doc """
  The panel. The server owns `open`; a button that is `pressed` while it is open makes a toggle.

      <.button
        size="icon"
        variant="outline"
        label="Properties"
        pressed={@panel_open}
        aria-controls="ticket-panel"
        phx-click="toggle_panel"
      >
        <.icon name="view-columns" />
      </.button>

      <div style="display: flex; flex-wrap: wrap;">
        <main style="flex: 1 1 20rem;">…</main>
        <.side_panel id="ticket-panel" open={@panel_open} aria-label="Properties">
          <.side_panel_section title="Properties">
            <.description_list layout="dense">
              <:item label="Status">In progress</:item>
            </.description_list>
          </.side_panel_section>
        </.side_panel>
      </div>

  It is an `<aside>`, so give it an `aria-label`. On a narrow screen it takes the whole width and
  goes under the content, when the row around it can wrap. After a `data_table/1` with `fill` it
  takes the place of the table there, so give it a button that closes it.
  """
  attr(:id, :string, required: true, doc: "Id, also for `aria-controls` of the button.")
  attr(:open, :boolean, default: true, doc: "Set to `false` to hide the panel.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "`aria-label` first of all, and any HTML or `phx-*` attribute.")
  slot(:inner_block, required: true, doc: "The `side_panel_section/1`s, or your own content.")

  def side_panel(assigns) do
    ~H"""
    <aside id={@id} class={Class.merge(["lui-side-panel", @class])} hidden={!@open} {@rest}>
      {render_slot(@inner_block)}
    </aside>
    """
  end

  @doc """
  One part of the panel, with a line under it.

      <.side_panel_section title="People">
        <.description_list layout="dense">
          <:item label="Owner">Ada Lovelace</:item>
        </.description_list>
      </.side_panel_section>
  """
  attr(:title, :string, default: nil, doc: "Heading, an `h2`.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "Any HTML or `phx-*` attribute.")
  slot(:inner_block, required: true, doc: "The content, often a dense `description_list`.")

  def side_panel_section(assigns) do
    ~H"""
    <section class={Class.merge(["lui-side-panel-section", @class])} {@rest}>
      <h2 :if={@title} class="lui-side-panel-title">{@title}</h2>
      {render_slot(@inner_block)}
    </section>
    """
  end
end
