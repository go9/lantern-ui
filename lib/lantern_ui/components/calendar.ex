defmodule LanternUI.Components.Calendar do
  @moduledoc """
  `calendar/1` shows one month of days to pick from. For a date in a form use `date_picker/1`.
  """

  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Shared

  @week_days ~w(Su Mo Tu We Th Fr Sa)

  @doc """
  A month of days. The browser turns the pages; the server hears which day was picked.

      <.calendar selected={@day} on_change="pick_day" />
      <.calendar min={~D[2026-12-07]} max={~D[2026-12-20]} week_start={1} on_change="pick_day" />

  `on_change` names the event, and `phx-target` its component:

      def handle_event("pick_day", %{"value" => day}, socket),
        do: {:noreply, assign(socket, day: Date.from_iso8601!(day))}

  Browser code can listen for `lantern:change`, with the day in `detail.value`.

  The arrow keys move by a day or a week, Home and End to the ends of the week, Page Up and Page
  Down by a month, and with Shift by a year. Enter picks the day.
  """
  attr(:id, :string, default: nil, doc: "Id of the calendar, sent with `on_change`.")

  attr(:selected, :any,
    default: nil,
    doc: "The picked day, a `Date` or text such as `2026-12-24`."
  )

  attr(:month, :any,
    default: nil,
    doc: "Any day of the month to show. Without it: the month of `selected`, or this month."
  )

  attr(:min, :any, default: nil, doc: "First day that can be picked.")
  attr(:max, :any, default: nil, doc: "Last day that can be picked.")

  attr(:week_start, :integer,
    default: 0,
    values: 0..6,
    doc: "First day of the week: 0 is Sunday, 1 is Monday."
  )

  attr(:on_change, :string,
    default: nil,
    doc: "Event sent to the server when a day is picked, with its `id` and `value`."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")

  def calendar(assigns) do
    [selected, month, min, max] =
      for key <- [:selected, :month, :min, :max], do: to_date(assigns[key])

    week_start = assigns.week_start || 0

    # The day that Tab goes to. Its month is the one on show.
    day =
      if selected &&
           (month == nil || Date.beginning_of_month(month) == Date.beginning_of_month(selected)),
         do: selected,
         else: month || Date.utc_today()

    day = if min && Date.before?(day, min), do: min, else: day
    day = if max && Date.after?(day, max), do: max, else: day

    # The browser draws the days again from the `data-*` of the root, so a patch does not have to
    # send them: `Map.put` leaves them out of change tracking.
    assigns =
      assigns
      |> Shared.put_id(assigns.id, "calendar")
      |> assign(selected: selected, month: month, min: min, max: max, week_start: week_start)
      |> Map.put(:days, days(day, week_start, selected, min, max))
      |> Map.put(:title, Calendar.strftime(day, "%B %Y"))
      |> Map.put(
        :week_days,
        Enum.drop(@week_days, week_start) ++ Enum.take(@week_days, week_start)
      )

    ~H"""
    <div
      id={@id}
      class={Class.merge(["lui-cal", @class])}
      phx-hook="LanternCalendar"
      data-value={@selected}
      data-month={@month}
      data-min={@min}
      data-max={@max}
      data-week-start={@week_start}
      data-on-change={@on_change}
      {@rest}
    >
      <div class="lui-cal-head">
        <button type="button" class="lui-cal-nav" data-part="prev" aria-label="Previous month" />
        <span class="lui-cal-title" aria-live="polite">{@title}</span>
        <button type="button" class="lui-cal-nav" data-part="next" aria-label="Next month" />
      </div>
      <div role="grid" class="lui-cal-grid" aria-label={@title}>
        <div role="row" class="lui-cal-row">
          <span :for={name <- @week_days} role="columnheader" class="lui-cal-wd">{name}</span>
        </div>
        <div :for={week <- @days} role="row" class="lui-cal-row">
          <button
            :for={day <- week}
            type="button"
            role="gridcell"
            class="lui-cal-day"
            data-date={day.date}
            data-outside={day.outside?}
            aria-selected={day.selected? && "true"}
            aria-label={Calendar.strftime(day.date, "%A, %B %-d, %Y")}
            disabled={day.disabled?}
            tabindex={if day.tab?, do: 0, else: -1}
          >{day.date.day}</button>
        </div>
      </div>
    </div>
    """
  end

  # Six weeks, so that the calendar keeps its height from month to month.
  defp days(shown, week_start, selected, min, max) do
    first = Date.beginning_of_month(shown)
    start = Date.add(first, -Integer.mod(Date.day_of_week(first, :sunday) - 1 - week_start, 7))

    for week <- 0..5 do
      for day <- 0..6, date = Date.add(start, week * 7 + day) do
        %{
          date: date,
          outside?: date.month != shown.month,
          selected?: date == selected,
          disabled?: (min && Date.before?(date, min)) || (max && Date.after?(date, max)),
          tab?: date == shown
        }
      end
    end
  end

  defp to_date(%Date{} = date), do: date
  defp to_date(text) when is_binary(text) and text != "", do: Date.from_iso8601!(text)
  defp to_date(_), do: nil
end
