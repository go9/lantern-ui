defmodule LanternUI.Components.StatusGlyph do
  @moduledoc """
  Small drawings for the two things every list of work shows: how far an item is, with
  `status_glyph/1`, and how urgent it is, with `priority_glyph/1`.
  """
  use Phoenix.Component

  alias LanternUI.{Class, Deprecated}

  @doc """
  The status of a piece of work, as a circle that fills up.

      <.status_glyph status="in_progress" /> In progress
      <.status_glyph status="done" label="Done" size="sm" />

  Three are for work that runs by itself, such as a job or an agent. `working` turns, and it is
  the only one that moves. `waiting` stands still: it goes on when a person does something.
  `in_progress` is for work that people move along:

      <.status_glyph status={@job.status} /> {@job.words}

  In a long table a column of colors is loud. `muted` draws every status in grey, and the shape
  says which it is:

      <.status_glyph status="done" muted /> Done

  `claimed` is for what somebody only says and nobody checked: an open, dashed mark, never green.
  `skipped` is for what did not happen at all:

      <.status_glyph status="done" claimed /> The agent says that it is done
      <.status_glyph status="skipped" /> No tests ran

  Without a `label` a screen reader skips it, so put the status in words next to it.
  """
  attr(:status, :string,
    required: true,
    values: ~w(backlog todo in_progress working waiting done failed cancelled skipped),
    doc: "What to draw. Any other status is drawn as `todo`."
  )

  attr(:muted, :boolean, default: false, doc: "Grey, whatever the status is.")

  attr(:claimed, :boolean,
    default: false,
    doc: "`done` or `failed` is only somebody's word: open and dashed."
  )

  attr(:size, :string, default: "md", values: ~w(sm md lg), doc: "12, 14 or 16px.")
  attr(:label, :string, default: nil, doc: "Name for screen readers, when no text says it.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "Any HTML or `phx-*` attribute.")

  def status_glyph(assigns) do
    status = Deprecated.string(assigns.status, "status_glyph status")
    over? = status in ~w(done failed)
    claimed? = over? and !!assigns.claimed

    assigns =
      assign(%{assigns | status: status, claimed: claimed?}, :over?, over? and not claimed?)

    ~H"""
    <svg
      class={Class.merge(["lui-glyph lui-status-glyph", @class])}
      viewBox="0 0 14 14"
      fill="none"
      stroke="currentColor"
      stroke-width="1.5"
      stroke-linecap="round"
      stroke-linejoin="round"
      data-value={@status}
      data-muted={@muted}
      data-claimed={@claimed}
      data-size={@size}
      role={@label && "img"}
      aria-label={@label}
      aria-hidden={!@label && "true"}
      {@rest}
    >
      <%!-- One circle for every status, so that a new status closes and fills it. --%>
      <circle
        cx="7"
        cy="7"
        r="5.5"
        fill="currentColor"
        fill-opacity={if @over?, do: "1", else: "0"}
        stroke-dasharray={dashes(if @claimed, do: "claimed", else: @status)}
      />
      <circle :if={@status == "working"} cx="7" cy="7" r="5.5" stroke-opacity="0.25" />
      <circle :if={@status == "waiting"} cx="7" cy="7" r="2" fill="currentColor" stroke="none" />
      <path
        :if={@status == "in_progress"}
        d="M7 3.5a3.5 3.5 0 0 1 0 7z"
        fill="currentColor"
        stroke="none"
      />
      <path
        :if={@status == "done"}
        d="M4.4 7.2l1.8 1.8 3.5-3.7"
        stroke={@over? && "var(--lantern-surface, #fff)"}
      />
      <path :if={@status == "skipped"} d="M5 9l4-4" />
      <path
        :if={@status in ~w(failed cancelled)}
        d="M5 5l4 4M9 5l-4 4"
        stroke={@over? && "var(--lantern-surface, #fff)"}
      />
    </svg>
    """
  end

  # The circle is 34.6 around.
  defp dashes("backlog"), do: "1.6 2.2"
  defp dashes("claimed"), do: "2.4 1.44"
  defp dashes("working"), do: "9.6 25"
  defp dashes(_), do: "34.6 0"

  @doc """
  The priority of a piece of work, as bars that fill up.

      <.priority_glyph priority="high" /> High
      <.priority_glyph priority="urgent" label="Urgent" />

  Without a `label` a screen reader skips it, so put the priority in words next to it.
  """
  attr(:priority, :string,
    required: true,
    values: ~w(urgent high medium low none),
    doc: "What to draw. Any other priority is drawn as `none`."
  )

  attr(:size, :string, default: "md", values: ~w(sm md), doc: "`sm` is 12px, `md` is 14px.")
  attr(:label, :string, default: nil, doc: "Name for screen readers, when no text says it.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "Any HTML or `phx-*` attribute.")

  def priority_glyph(assigns) do
    priority = Deprecated.string(assigns.priority, "priority_glyph priority")
    bars = Enum.find_index(~w(low medium high), &(&1 == priority))
    assigns = assign(%{assigns | priority: priority}, :bars, bars)

    ~H"""
    <svg
      class={Class.merge(["lui-glyph lui-priority-glyph", @class])}
      viewBox="0 0 14 14"
      fill="currentColor"
      stroke-linecap="round"
      data-value={@priority}
      data-size={@size}
      role={@label && "img"}
      aria-label={@label}
      aria-hidden={!@label && "true"}
      {@rest}
    >
      <%= cond do %>
        <% @bars -> %>
          <rect
            :for={{height, index} <- [{4.5, 0}, {7.5, 1}, {11, 2}]}
            x={1.5 + index * 4.25}
            y={12.5 - height}
            width="2.5"
            height={height}
            rx="0.6"
            opacity={if index > @bars, do: "0.3"}
          />
        <% @priority == "urgent" -> %>
          <rect x="1" y="1" width="12" height="12" rx="2.5" />
          <path d="M7 3.6v4.2M7 10.2v.2" stroke="var(--lantern-surface, #fff)" stroke-width="1.6" />
        <% true -> %>
          <path d="M2 7h2.5M5.75 7h2.5M9.5 7H12" stroke="currentColor" stroke-width="1.5" />
      <% end %>
    </svg>
    """
  end
end
