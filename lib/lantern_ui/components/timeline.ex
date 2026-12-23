defmodule LanternUI.Components.Timeline do
  @moduledoc """
  `timeline/1` is a list of events in order, joined by a rail. `timeline_item/1` is one event.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Components.Icon
  alias LanternUI.Deprecated
  alias LanternUI.Shared
  alias Phoenix.LiveView.JS

  defp word(:details), do: "Details"

  @doc """
  The ordered list. Each item is a `timeline_item/1`.

      <.timeline>
        <.timeline_item status="done" label="Done" at="14:02" title="Build" />
        <.timeline_item status="active" label="Now" title="Release" />
      </.timeline>

  Set `label_position="leading"` to put every `at` in a column before the rail, for a list
  people scan by time. `--lui-timeline-label-w` sets the width of that column.
  """
  attr(:label_position, :string,
    default: "inline",
    values: ~w(inline leading),
    doc: "Where every `at` goes: at the end of its event, or in a column before the rail."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes for the list.")
  slot(:inner_block, required: true, doc: "The `timeline_item/1` events, oldest first or last.")

  def timeline(assigns) do
    assigns =
      assign(
        assigns,
        :position,
        Deprecated.string(assigns.label_position, "timeline label_position")
      )

    ~H"""
    <ol
      class={Class.merge(["lui-timeline", @class])}
      data-label-position={@position == "leading" && "leading"}
      {@rest}
    >
      {render_slot(@inner_block)}
    </ol>
    """
  end

  @doc """
  One event. `status` colors the marker and `label` says the same in words, so give both.
  `at` is text you have already formatted.

      <.timeline>
        <.timeline_item id="deploy-7" status="danger" label="Failed" at="10:32" title="Deploy of api">
          The health check did not answer.
          <:detail>connection refused on port 4000</:detail>
        </.timeline_item>
        <.timeline_item title="Tom closed the ticket" at="16:05">
          <:marker><.avatar initials="TB" size="xs" /></:marker>
        </.timeline_item>
      </.timeline>

  `detail` is folded under the title. What people opened stays open while the server changes
  the event or adds others. For that, give events with a `detail` an `id`, or the loop a `:key`.
  """
  attr(:id, :string, default: nil, doc: "DOM id. Generated for an event with `detail`.")
  attr(:title, :string, default: nil, doc: "What happened. It ends in … when too long.")
  attr(:label, :string, default: nil, doc: "The state in words, such as \"Failed\".")
  attr(:at, :string, default: nil, doc: "When, already formatted.")

  attr(:status, :string,
    default: "neutral",
    values: ~w(neutral done active pending danger),
    doc: "Color of the marker."
  )

  attr(:icon, :string, default: nil, doc: "Icon name shown instead of the dot.")
  attr(:open, :boolean, default: false, doc: "Show the `detail` at first.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes for the event.")
  slot(:inner_block, doc: "Text or controls under the title.")
  slot(:detail, doc: "Folded under the title until opened.")
  slot(:marker, doc: "Replaces the dot, for instance with an avatar.")

  def timeline_item(assigns) do
    # A map update, not assign/3: an old atom value must not count as a change.
    assigns = %{
      assigns
      | status: Deprecated.string(assigns.status, "timeline_item status") || "neutral"
    }

    assigns = Shared.put_item_id(assigns, "event", [:title])

    ~H"""
    <li
      id={@id}
      class={Class.merge(["lui-timeline-item", @class])}
      data-status={@status}
      {@rest}
    >
      <div class="lui-timeline-marker" aria-hidden="true">
        <span class="lui-timeline-dot" data-slot={@marker != [] && "marker"}>
          <%= cond do %>
            <% @marker != [] -> %>
              {render_slot(@marker)}
            <% @icon -> %>
              <Icon.icon name={@icon} />
            <% true -> %>
          <% end %>
        </span>
        <span class="lui-timeline-connector"></span>
      </div>
      <div class="lui-timeline-content">
        <details
          :if={@detail != []}
          class="lui-timeline-details"
          open={@open}
          phx-mounted={JS.ignore_attributes(["open"])}
        >
          <summary class="lui-timeline-summary">
            <%!-- A summary with no words is a control with no name. --%>
            <span :if={!@title && !@label} class="lui-timeline-label">{word(:details)}</span>
            <span :if={@title} class="lui-timeline-title">{@title}</span>
            <span :if={@label} class="lui-timeline-label">{@label}</span>
          </summary>
          <div class="lui-timeline-detail">{render_slot(@detail)}</div>
        </details>
        <span :if={@detail == [] && @title} class="lui-timeline-title">{@title}</span>
        <span :if={@detail == [] && @label} class="lui-timeline-label">{@label}</span>
        <div :if={@inner_block != []} class="lui-timeline-body">{render_slot(@inner_block)}</div>
      </div>
      <span :if={@at} class="lui-timeline-at">{@at}</span>
    </li>
    """
  end
end
