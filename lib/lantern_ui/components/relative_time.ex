defmodule LanternUI.Components.RelativeTime do
  @moduledoc """
  `relative_time/1` shows how long ago something was, or how soon it is.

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

  Nothing shows for `nil`, so put your own word there:

      <.relative_time datetime={@user.last_seen_at} /> {!@user.last_seen_at && "Never"}
  """
  attr(:datetime, :any,
    required: true,
    doc: "A `DateTime`, or a `NaiveDateTime` in UTC as Ecto gives you."
  )

  attr(:id, :string, default: nil, doc: "DOM id. Generated when left out.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML attributes.")

  def relative_time(%{datetime: nil} = assigns), do: ~H""

  def relative_time(assigns) do
    datetime = assigns.datetime |> utc() |> DateTime.truncate(:second)

    assigns =
      assigns
      |> Shared.put_id(assigns.id, "time")
      |> assign(:iso, DateTime.to_iso8601(datetime))
      |> assign(
        :text,
        datetime |> DateTime.diff(DateTime.utc_now(), :millisecond) |> div(1000) |> relative()
      )
      |> assign(:full, Calendar.strftime(datetime, "%B %-d, %Y at %-I:%M %p UTC"))

    ~H"""
    <time
      id={@id}
      class={Class.merge(["lui-relative-time", @class])}
      datetime={@iso}
      title={@full}
      phx-hook="LanternRelativeTime"
      phx-no-format
      {@rest}
    >{@text}<span class="lui-sr-only">, {@full}</span></time>
    """
  end

  defp utc(%NaiveDateTime{} = naive), do: DateTime.from_naive!(naive, "Etc/UTC")
  defp utc(%DateTime{} = datetime), do: DateTime.shift_zone!(datetime, "Etc/UTC")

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
