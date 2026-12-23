defmodule LanternUI.Components.RelativeTime do
  @moduledoc """
  `relative_time/1` shows how long ago something was, or how soon it is, and with `format` the
  date and time themselves in the time zone of the reader.

  It is a `<time>` element that stays right while the page is open.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Shared

  @units [
    {31_536_000, "yr"},
    {2_592_000, "mo"},
    {86_400, "day"},
    {3600, "hr"},
    {60, "min"}
  ]

  @doc """
  Shows "3 min ago", "in 2 hr" or "now".

      <.relative_time datetime={@order.inserted_at} />

  The full date is in the tooltip, and a screen reader says it after the short text. The browser
  turns both into the time zone of the reader and the language of the page (`<html lang>`).
  Without JavaScript they stay in English and UTC.

  `format` shows the date, the time or both, in the reader's own zone and language:

      <.relative_time datetime={@invoice.paid_at} format="date" />
      <.relative_time datetime={@event.at} format="datetime" />

  Nothing shows for `nil`, so give it a word:

      <.relative_time datetime={@user.last_seen_at} empty="Never" />
  """
  attr(:datetime, :any,
    required: true,
    doc: "A `DateTime`, or a `NaiveDateTime` in UTC as Ecto gives you."
  )

  attr(:format, :string,
    default: "relative",
    values: ~w(relative datetime date time full),
    doc:
      "`relative` \"3 min ago\", `datetime` \"Dec 23, 3:41 AM\", `date` \"Dec 23, 2026\", " <>
        "`time` \"3:41:07 AM\", `full` \"Dec 23, 2026, 3:41:07 AM\"."
  )

  attr(:empty, :string, default: nil, doc: "What to show for `nil`, such as a dash.")
  attr(:id, :string, default: nil, doc: "DOM id. Generated when left out.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML attributes.")

  def relative_time(%{datetime: nil, empty: nil} = assigns), do: ~H""

  def relative_time(%{datetime: nil} = assigns),
    do: ~H|<span class={Class.merge(["lui-relative-time", @class])} {@rest}>{@empty}</span>|

  def relative_time(assigns) do
    datetime = assigns.datetime |> utc() |> DateTime.truncate(:second)

    assigns =
      assigns
      |> Shared.put_id(assigns.id, "time")
      |> assign(:iso, DateTime.to_iso8601(datetime))
      |> assign(:format, assigns.format || "relative")
      |> then(&assign(&1, :text, text(&1.format, datetime)))
      |> assign(:full, Calendar.strftime(datetime, "%B %-d, %Y at %-I:%M %p UTC"))

    ~H"""
    <time
      id={@id}
      class={Class.merge(["lui-relative-time", @class])}
      datetime={@iso}
      title={@full}
      phx-hook="LanternRelativeTime"
      data-format={@format}
      phx-no-format
      {@rest}
    >{@text}<span :if={@format == "relative"} class="lui-sr-only">, {@full}</span></time>
    """
  end

  defp utc(%NaiveDateTime{} = naive), do: DateTime.from_naive!(naive, "Etc/UTC")
  defp utc(%DateTime{} = datetime), do: DateTime.shift_zone!(datetime, "Etc/UTC")

  # As the hook writes them for an American in UTC.
  defp text("relative", datetime),
    do: datetime |> DateTime.diff(DateTime.utc_now(), :millisecond) |> div(1000) |> relative()

  defp text("date", datetime), do: Calendar.strftime(datetime, "%b %-d, %Y")
  defp text("time", datetime), do: Calendar.strftime(datetime, "%-I:%M:%S %p")
  defp text("full", datetime), do: Calendar.strftime(datetime, "%b %-d, %Y, %-I:%M:%S %p")

  defp text("datetime", datetime) do
    year = if datetime.year != DateTime.utc_now().year, do: ", %Y"
    Calendar.strftime(datetime, "%b %-d#{year}, %-I:%M %p")
  end

  # The same words as `Intl.RelativeTimeFormat` in the hook.
  defp relative(seconds) do
    case Enum.find(@units, fn {size, _} -> abs(seconds) >= size end) do
      nil -> "now"
      {size, unit} -> seconds |> abs() |> div(size) |> count(unit) |> direction(seconds)
    end
  end

  defp count(n, "day") when n > 1, do: "#{n} days"
  defp count(n, unit), do: "#{n} #{unit}"

  defp direction(text, seconds) when seconds < 0, do: text <> " ago"
  defp direction(text, _seconds), do: "in " <> text
end
