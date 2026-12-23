defmodule LanternUI.Components.DatePicker do
  @moduledoc """
  Form fields for a date, a time, both, or two dates that make a period.

  People type into the field or open the calendar: with its button, or with Alt and the down
  arrow. `datetime_field/1` describes the keys and the values that the form gets.
  """

  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Components.DatetimeField
  alias LanternUI.Components.Form
  alias LanternUI.Components.Icon
  alias LanternUI.Deprecated
  alias LanternUI.Shared
  alias Phoenix.HTML.FormField

  @sizes ~w(xs sm md lg xl)

  @doc """
  A date. The form gets `2026-12-24`, or `""` when it is empty.

      <.date_picker field={@form[:due_on]} label="Due date" />
      <.date_picker name="day" value={~D[2026-12-24]} min={~D[2026-12-01]} week_start={1} />

  `phx-change` fires on the form, or on the field itself:

      <.date_picker name="day" label="Day" phx-change="show_day" />
  """
  attr(:id, :any, default: nil, doc: "Id of the input. Taken from `field` when there is one.")
  attr(:field, FormField, default: nil, doc: "Gives the id, name, value and errors.")
  attr(:name, :any, default: nil, doc: "Name of the value in the form.")
  attr(:value, :any, default: nil, doc: "A `Date`, or text such as `2026-12-24`.")
  attr(:label, :string, default: nil, doc: "Text above the field.")
  attr(:sublabel, :string, default: nil, doc: "Quieter text next to the label.")
  attr(:description, :string, default: nil, doc: "A line under the label.")
  attr(:help_text, :string, default: nil, doc: "A line under the field, until there is an error.")
  attr(:errors, :list, default: [], doc: "Error messages.")

  attr(:min, :any,
    default: nil,
    doc: "First day the calendar offers, a `Date` or its text. People can still type another day."
  )

  attr(:max, :any, default: nil, doc: "Last day the calendar offers.")

  attr(:week_start, :integer,
    default: 0,
    values: 0..6,
    doc: "First day of the week: 0 is Sunday, 1 is Monday."
  )

  attr(:size, :string, default: "md", values: @sizes, doc: "Height of the field.")

  attr(:disabled, :boolean,
    default: false,
    doc: "Dims it, blocks it and leaves it out of the form."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")

  attr(:rest, :global,
    include: ~w(form required),
    doc:
      "Attributes of the input, such as `phx-change`. `aria-label` names a field without a label."
  )

  def date_picker(assigns), do: picker(assigns, "date")

  @doc """
  A date and a time. The form gets `2026-12-24T08:45:00.000`, without a time zone.

      <.date_time_picker field={@form[:starts_at]} label="Starts at" />
  """
  attr(:id, :any, default: nil, doc: "Id of the input. Taken from `field` when there is one.")
  attr(:field, FormField, default: nil, doc: "Gives the id, name, value and errors.")
  attr(:name, :any, default: nil, doc: "Name of the value in the form.")
  attr(:value, :any, default: nil, doc: "A `NaiveDateTime` or `DateTime`, or its ISO 8601 text.")
  attr(:label, :string, default: nil, doc: "Text above the field.")
  attr(:sublabel, :string, default: nil, doc: "Quieter text next to the label.")
  attr(:description, :string, default: nil, doc: "A line under the label.")
  attr(:help_text, :string, default: nil, doc: "A line under the field, until there is an error.")
  attr(:errors, :list, default: [], doc: "Error messages.")

  attr(:min, :any,
    default: nil,
    doc: "First day the calendar offers, a `Date` or its text. People can still type another day."
  )

  attr(:max, :any, default: nil, doc: "Last day the calendar offers.")

  attr(:week_start, :integer,
    default: 0,
    values: 0..6,
    doc: "First day of the week: 0 is Sunday, 1 is Monday."
  )

  attr(:precision, :string,
    default: "minute",
    values: ~w(minute second millisecond),
    doc: "The smallest part of the time that is shown."
  )

  attr(:size, :string, default: "md", values: @sizes, doc: "Height of the field.")

  attr(:disabled, :boolean,
    default: false,
    doc: "Dims it, blocks it and leaves it out of the form."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")

  attr(:rest, :global,
    include: ~w(form required),
    doc:
      "Attributes of the input, such as `phx-change`. `aria-label` names a field without a label."
  )

  def date_time_picker(assigns), do: picker(assigns, "datetime")

  @doc """
  A time of day, without a calendar. The form gets `08:45:00.000`.

      <.time_picker field={@form[:opens_at]} label="Opens at" />
  """
  attr(:id, :any, default: nil, doc: "Id of the input. Taken from `field` when there is one.")
  attr(:field, FormField, default: nil, doc: "Gives the id, name, value and errors.")
  attr(:name, :any, default: nil, doc: "Name of the value in the form.")
  attr(:value, :any, default: nil, doc: "A `Time`, or text such as `08:45`.")
  attr(:label, :string, default: nil, doc: "Text above the field.")
  attr(:sublabel, :string, default: nil, doc: "Quieter text next to the label.")
  attr(:description, :string, default: nil, doc: "A line under the label.")
  attr(:help_text, :string, default: nil, doc: "A line under the field, until there is an error.")
  attr(:errors, :list, default: [], doc: "Error messages.")

  attr(:precision, :string,
    default: "minute",
    values: ~w(minute second millisecond),
    doc: "The smallest part of the time that is shown."
  )

  attr(:size, :string, default: "md", values: @sizes, doc: "Height of the field.")

  attr(:disabled, :boolean,
    default: false,
    doc: "Dims it, blocks it and leaves it out of the form."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")

  attr(:rest, :global,
    include: ~w(form required),
    doc:
      "Attributes of the input, such as `phx-change`. `aria-label` names a field without a label."
  )

  def time_picker(assigns), do: picker(assigns, "time")

  defp picker(%{field: %FormField{}} = assigns, mode),
    do: assigns |> Shared.assign_field() |> picker(mode)

  defp picker(assigns, mode) do
    assigns = Shared.put_id(assigns, assigns.id, "date-picker")
    errors = assigns.errors || []
    rest = Map.put_new(assigns.rest, :"aria-label", assigns.label)

    invalid =
      if errors == [],
        do: %{},
        else: %{"aria-invalid": "true", "aria-describedby": "#{assigns.id}-error"}

    assigns =
      assign(assigns,
        mode: mode,
        errors: errors,
        precision: assigns[:precision],
        calendar?: mode != "time",
        rest: Map.merge(rest, invalid)
      )

    ~H"""
    <div
      id={"#{@id}-picker"}
      class={Class.merge(["lui-field", @class])}
      data-size={@size || "md"}
      phx-hook="LanternPicker"
    >
      <Form.label :if={@label} for={@id} sublabel={@sublabel}>{@label}</Form.label>
      <p :if={@description} class="lui-description">{@description}</p>
      <DatetimeField.field
        id={@id}
        name={@name}
        mode={@mode}
        precision={@precision}
        value={@value}
        disabled={@disabled}
        class={nil}
        rest={@rest}
      >
        <:suffix :if={@calendar?}>
          <button
            type="button"
            class="lui-dtf-btn"
            data-part="toggle"
            aria-label="Open calendar"
            aria-haspopup="dialog"
            tabindex="-1"
            disabled={@disabled}
          ><Icon.icon name="calendar" /></button>
        </:suffix>
      </DatetimeField.field>
      <%!-- The browser draws the calendar when it opens. --%>
      <div
        :if={@calendar?}
        id={"#{@id}-calendar"}
        class="lui-cal lui-picker-panel"
        phx-update="ignore"
        popover="manual"
        hidden
        role="dialog"
        aria-label="Choose a date"
        data-part="panel"
        data-week-start={@week_start != 0 && @week_start}
        data-min={@min}
        data-max={@max}
      >
      </div>
      <p :if={@help_text && @errors == []} class="lui-help">{@help_text}</p>
      <div :if={@errors != []} id={"#{@id}-error"}>
        <Form.error :for={error <- @errors}>{error}</Form.error>
      </div>
    </div>
    """
  end

  @doc """
  Two dates that make a period, each in its own form field.

      <.date_range_picker label="Period" start_field={@form[:from]} end_field={@form[:to]} />

  The calendars do not know about each other: check on the server that the end is not before the
  start.
  """
  attr(:id, :any, default: nil, doc: "Id of the group.")
  attr(:start_field, FormField, required: true, doc: "Form field of the first day.")
  attr(:end_field, FormField, required: true, doc: "Form field of the last day.")
  attr(:label, :string, default: nil, doc: "Text above the two fields.")
  attr(:separator, :string, default: "to", doc: "Text between the two fields.")
  attr(:min, :any, default: nil, doc: "First day the calendars offer, a `Date` or its text.")
  attr(:max, :any, default: nil, doc: "Last day the calendars offer.")

  attr(:week_start, :integer,
    default: 0,
    values: 0..6,
    doc: "First day of the week: 0 is Sunday, 1 is Monday."
  )

  attr(:size, :string, default: "md", values: @sizes, doc: "Height of the fields.")

  attr(:disabled, :boolean,
    default: false,
    doc: "Dims it, blocks it and leaves it out of the form."
  )

  attr(:navigation, :string, default: nil, doc: "Deprecated: it never did anything.")
  attr(:placeholder, :string, default: nil, doc: "Deprecated: it never did anything.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "Attributes of the group.")

  def date_range_picker(assigns) do
    for name <- [:navigation, :placeholder],
        assigns[name],
        do: Deprecated.warn_attr(:date_range_picker, name)

    ~H"""
    <div id={@id} class={Class.merge(["lui-field", @class])} role="group" aria-label={@label} {@rest}>
      <Form.label :if={@label} for={@start_field.id}>{@label}</Form.label>
      <div class="lui-date-range-row">
        <.date_picker
          field={@start_field}
          min={@min}
          max={@max}
          week_start={@week_start}
          size={@size}
          disabled={@disabled}
          aria-label="First day"
        />
        <span class="lui-date-range-sep">{@separator}</span>
        <.date_picker
          field={@end_field}
          min={@min}
          max={@max}
          week_start={@week_start}
          size={@size}
          disabled={@disabled}
          aria-label="Last day"
        />
      </div>
    </div>
    """
  end
end
