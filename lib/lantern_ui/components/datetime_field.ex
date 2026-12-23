defmodule LanternUI.Components.DatetimeField do
  @moduledoc """
  `datetime_field/1` edits a date, a time or both, one part at a time. `date_picker/1` adds a
  label, errors and a calendar to it.
  """

  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Dates
  alias LanternUI.Shared

  @placeholders %{month: "mm", day: "dd", year: "yyyy", millisecond: "---"}
  @precisions ~w(minute second millisecond)

  @doc """
  A field with one box for each part of a date or time.

      <.datetime_field name="start" value={@start} aria-label="First day" />
      <.datetime_field name="ran_at" mode="time" precision="second" value={~T[08:45:30]} />
      <.datetime_field name="due" format="dd.mm.yyyy" aria-label="Due" />

  People type the digits and the next part gets the focus, or paste a date. Up and down change a
  part, Home and End go to its ends, left and right move between parts. The whole field is one
  tab stop.

  The form gets one value, always with a 24-hour clock, and `""` while a part is missing:

    * `date`: `2026-12-24`
    * `time`: `08:45:00.000`
    * `datetime`: `2026-12-24T08:45:00.000`

  Every finished change fires `phx-change`, on the form or on the field itself:

      <.datetime_field name="at" mode="datetime" phx-change="moved" aria-label="Starts at" />
  """
  attr(:id, :string, default: nil, doc: "Id of the input that holds the value.")
  attr(:name, :string, default: nil, doc: "Name of the value in the form.")

  attr(:value, :any,
    default: nil,
    doc: "A `Date`, `Time`, `NaiveDateTime` or `DateTime`, or its ISO 8601 text."
  )

  attr(:mode, :string,
    default: "date",
    values: ~w(date time datetime),
    doc: "What it edits."
  )

  attr(:precision, :string,
    default: "minute",
    values: @precisions,
    doc: "The smallest part of a time that is shown."
  )

  attr(:format, :string,
    default: nil,
    doc:
      "Order of the date and the clock, such as `dd.mm.yyyy 24h`, or one of the two. " <>
        "`date_picker/1` tells how to set it for the whole app."
  )

  attr(:disabled, :boolean,
    default: false,
    doc: "Dims it, blocks it and leaves it out of the form."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")

  attr(:rest, :global,
    include: ~w(form required),
    doc: "`aria-*` goes to the group of parts, the rest, such as `phx-change`, to the input."
  )

  slot(:suffix, doc: "Something at the end of the field, such as a button.")

  def datetime_field(assigns), do: field(assigns)

  @doc false
  # Without declared attributes, so that date_picker/1 may pass its `rest` whole. `{@rest}` would
  # turn change tracking off, and a patch would then replace the generated id.
  def field(assigns) do
    # Atoms were the documented values before 0.13.
    mode = to_string(assigns.mode || "date")
    text = canonical(assigns.value, mode)
    value = parse(text, mode)

    {aria, rest} =
      Enum.split_with(assigns.rest, fn {name, _} -> String.starts_with?("#{name}", "aria-") end)

    assigns =
      assigns
      |> Shared.put_id(assigns.id, "date")
      |> assign(:mode, mode)
      |> assign(:text, value && text)
      |> assign(:parts, parts(mode, assigns, value))
      |> assign(:aria, Keyword.put(aria, :"aria-label", aria[:"aria-label"] || label(mode)))
      |> assign(:rest, rest)

    ~H"""
    <div
      id={"#{@id}-fieldset"}
      class={Class.merge(["lui-input-wrap lui-dtf", @class])}
      phx-hook="LanternDatetimeField"
      role="group"
      data-mode={@mode}
      data-words={Dates.words(:field)}
      data-disabled={@disabled}
      data-invalid={@aria[:"aria-invalid"]}
      {@aria}
    >
      <input
        id={@id}
        name={@name}
        value={@text}
        disabled={@disabled}
        class="lui-sr-only"
        tabindex="-1"
        aria-hidden="true"
        {@rest}
      />
      <span class="lui-input lui-dtf-parts" phx-no-format><%= for part <- @parts do %>{part.before}<input
        data-key={part.key}
        role="spinbutton"
        aria-label={part.label}
        aria-valuenow={part.number}
        aria-valuetext={part.spoken}
        value={part.text}
        placeholder={part.placeholder}
        disabled={@disabled}
      /><% end %></span>
      <button
        :if={!@disabled}
        type="button"
        class="lui-dtf-btn"
        data-part="clear"
        aria-label={Shared.translate("Clear")}
        tabindex="-1"
      >×</button>
      {render_slot(@suffix)}
    </div>
    """
  end

  defp label("date"), do: Shared.translate("Date")
  defp label("time"), do: Shared.translate("Time")
  defp label("datetime"), do: Shared.translate("Date and time")

  defp parts(mode, assigns, value) do
    %{date: date, clock: clock} = Dates.format(assigns.format)
    smallest = Enum.find_index(@precisions, &(&1 == to_string(assigns.precision || "minute")))

    time =
      [hour: if(mode == "datetime", do: ", ", else: ""), minute: ":"] ++
        Enum.take([second: ":", millisecond: "."], smallest) ++
        if(clock == 12, do: [meridiem: " "], else: [])

    parts = %{"date" => date, "time" => time, "datetime" => date ++ time}[mode]

    for {key, before} <- parts do
      placeholder = @placeholders[key] || "--"
      number = value && number(key, value, clock)
      text = number && text(key, number, placeholder)

      %{
        key: key,
        label: if(key == :meridiem, do: "AM/PM", else: Shared.translate("#{key}")),
        before: before,
        placeholder: placeholder,
        number: number,
        text: text,
        spoken: if(key == :meridiem or text == nil, do: text || Shared.translate("empty"))
      }
    end
  end

  defp number(:hour, value, 12), do: rem(value.hour + 11, 12) + 1
  defp number(:meridiem, value, _), do: div(value.hour, 12)
  defp number(:millisecond, value, _), do: value.microsecond |> elem(0) |> div(1000)
  defp number(key, value, _), do: Map.fetch!(value, key)

  defp text(:meridiem, number, _), do: Enum.at(~w(AM PM), number)

  defp text(_, number, placeholder),
    do: number |> to_string() |> String.pad_leading(byte_size(placeholder), "0")

  defp canonical(nil, _mode), do: ""
  defp canonical(text, _mode) when is_binary(text), do: text
  defp canonical(%Date{} = date, "datetime"), do: "#{date}T00:00:00.000"
  defp canonical(value, "date"), do: Date.to_iso8601(value)

  defp canonical(%{microsecond: {us, _}} = value, mode) do
    value = %{value | microsecond: {div(us, 1000) * 1000, 3}}
    if mode == "time", do: Time.to_iso8601(value), else: NaiveDateTime.to_iso8601(value)
  end

  # Text that is no date or time gives nil, and shows as empty.
  defp parse(text, mode) do
    text = if text =~ ~r/(^|[T ])\d\d:\d\d$/, do: text <> ":00", else: text

    result =
      case mode do
        "date" -> Date.from_iso8601(text)
        "time" -> Time.from_iso8601(text)
        "datetime" -> NaiveDateTime.from_iso8601(text)
      end

    with {:error, _} <- result, do: nil, else: ({:ok, value} -> value)
  end
end
