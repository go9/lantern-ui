defmodule LanternUI.Components.SplitPane do
  @moduledoc """
  `split_pane/1` is two columns with a line between them that people drag, for a list
  beside its detail. The `LanternSplitPane` hook resizes by pointer and keyboard; the
  server decides which column shows on a narrow screen.
  """
  use Phoenix.Component
  alias LanternUI.Class
  alias Phoenix.LiveView.JS

  @doc """
  Two columns, the first one resizable. `size`, `min` and `max` are its width in
  percent. Below 48rem only `mobile_pane` shows; change it from your own selection and
  back controls. Both columns stay in the page, so a half-written form survives.

      <.split_pane id="reports" label="Width of the list" storage_key="reports">
        <:primary>Report list</:primary>
        <:secondary>Selected report</:secondary>
      </.split_pane>

  Alone in a box with a height it fills the box. Under a heading, make the box a flex
  column and it takes what is left.

  Left and Right resize by 1%, with Shift by 10%; Home and End go to the limits.
  `storage_key` keeps the width in this browser, so put the user or project in it.
  """
  attr(:id, :string, required: true, doc: "Stable id; the columns and line derive theirs.")

  attr(:label, :string, required: true, doc: "Accessible name of the line that resizes.")
  attr(:size, :integer, default: 35, doc: "Initial primary width as a percentage.")
  attr(:min, :integer, default: 20, doc: "Minimum primary percentage, greater than zero.")
  attr(:max, :integer, default: 80, doc: "Maximum primary percentage, less than 100.")
  attr(:storage_key, :string, default: nil, doc: "Opt-in localStorage key suffix.")

  attr(:mobile_pane, :string,
    values: ~w(primary secondary),
    default: "primary",
    doc: "Server-selected visible pane below 48rem."
  )

  attr(:class, :any, default: nil, doc: "Extra root classes.")
  attr(:rest, :global, doc: "Global attributes passed to the root.")
  slot(:primary, required: true, doc: "Inline-start content, whose width the separator controls.")
  slot(:secondary, required: true, doc: "Content filling the remaining column space.")

  def split_pane(assigns) do
    assigns =
      assign(assigns,
        size: assigns.size || 35,
        min: assigns.min || 20,
        max: assigns.max || 80,
        mobile_pane: assigns.mobile_pane || "primary"
      )

    unless 0 < assigns.min and assigns.min <= assigns.size and assigns.size <= assigns.max and
             assigns.max < 100 do
      raise ArgumentError, "split_pane requires 0 < min <= size <= max < 100"
    end

    ~H"""
    <div
      id={@id}
      class={Class.merge(["lui-split-pane", @class])}
      phx-hook="LanternSplitPane"
      data-size={@size}
      data-min={@min}
      data-max={@max}
      data-storage-key={@storage_key}
      data-mobile-pane={@mobile_pane}
      {@rest}
    >
      <div
        id={"#{@id}-primary"}
        class="lui-split-pane-primary"
        data-part="primary"
        style={"--lantern-split-size: #{@size / 100}"}
        phx-mounted={JS.ignore_attributes("style")}
      >
        {render_slot(@primary)}
      </div>
      <div
        id={"#{@id}-separator"}
        class="lui-split-pane-separator"
        data-part="separator"
        role="separator"
        tabindex="0"
        aria-label={@label}
        aria-orientation="vertical"
        aria-controls={"#{@id}-primary"}
        aria-valuemin={@min}
        aria-valuemax={@max}
        aria-valuenow={@size}
        phx-mounted={JS.ignore_attributes("aria-valuenow")}
      >
      </div>
      <div id={"#{@id}-secondary"} class="lui-split-pane-secondary" data-part="secondary">
        {render_slot(@secondary)}
      </div>
    </div>
    """
  end
end
