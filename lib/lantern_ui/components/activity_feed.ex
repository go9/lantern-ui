defmodule LanternUI.Components.ActivityFeed do
  @moduledoc """
  `activity_feed/1` shows what goes on, line by line, and stays with the newest line.

  For a few milestones on a rail use `timeline/1`, and for the output of a command `log_view/1`.
  """
  use Phoenix.Component

  import LanternUI.Components.Icon
  import LanternUI.Components.RelativeTime

  alias LanternUI.Class
  alias LanternUI.Shared

  @doc """
  The box around the lines, oldest first.

      <.activity_feed id="activity" label="Activity" follow={@running?} class="max-h-96">
        <.activity_section label="Pack">
          <:trailing>2m so far</:trailing>
          <.activity_item icon="document" at={@at}>Read the packing list</.activity_item>
          <.activity_item icon="check" color="success" at={@at}>Packed 12 boxes</.activity_item>
        </.activity_section>
        <:empty>Nothing yet. The first step shows up here.</:empty>
      </.activity_feed>

  With `follow` it starts at the last line, stays with new ones unless people scroll up, and
  screen readers hear each new line. It needs a height for that. Without sections, put the
  lines straight in it.
  """
  attr(:id, :string, required: true, doc: "DOM id.")
  attr(:label, :string, required: true, doc: "Name for screen readers.")
  attr(:follow, :boolean, default: false, doc: "New lines come in: stay with them.")
  attr(:class, :any, default: nil, doc: "Extra classes, such as a height.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")
  slot(:inner_block, required: true, doc: "The sections or the lines.")
  slot(:empty, doc: "Shown while there are no lines.")

  def activity_feed(assigns) do
    ~H"""
    <div
      id={@id}
      class={Class.merge(["lui-activity", @class])}
      role="log"
      aria-label={@label}
      aria-live={if @follow, do: "polite", else: "off"}
      tabindex="0"
      phx-hook="LanternLogView"
      data-follow={@follow}
      {@rest}
    >
      <ol class="lui-activity-lines">{render_slot(@inner_block)}</ol>
      <div :if={@empty != []} class="lui-activity-empty">{render_slot(@empty)}</div>
    </div>
    """
  end

  @doc """
  Lines that belong together, under a heading that stays in view while they scroll.

      <.activity_feed id="activity" label="Activity">
        <.activity_section label="Pack">
          <:trailing><.relative_time datetime={@started_at} format="elapsed" /></:trailing>
          <.activity_item>Read the packing list</.activity_item>
        </.activity_section>
      </.activity_feed>
  """
  attr(:label, :string, required: true, doc: "The heading.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML attributes.")
  slot(:inner_block, required: true, doc: "The lines.")
  slot(:trailing, doc: "At the end of the heading, such as how long it took.")

  def activity_section(assigns) do
    ~H"""
    <li class={Class.merge(["lui-activity-section", @class])} {@rest}>
      <div class="lui-activity-heading">
        <h3>{@label}</h3>
        <span :if={@trailing != []}>{render_slot(@trailing)}</span>
      </div>
      <ol aria-label={@label}>{render_slot(@inner_block)}</ol>
    </li>
    """
  end

  @doc """
  One line.

      <.activity_feed id="activity" label="Activity">
        <.activity_item icon="user" highlighted at={@at}>Use the small boxes</.activity_item>
        <.activity_item muted at={@at}>I will count the shelves first.</.activity_item>
        <.activity_item icon="x-mark" color="danger" code="mix test" at={@at}>Tests failed</.activity_item>
      </.activity_feed>

  Several things in one line, such as the files that were read, go in a `collapsible/1` inside it.
  """
  attr(:id, :string, default: nil, doc: "DOM id.")
  attr(:icon, :string, default: nil, doc: "Name of an icon.")

  attr(:color, :string,
    default: "neutral",
    values: ~w(neutral success warning danger),
    doc: "Color of the icon. The words of `danger` get it too."
  )

  attr(:code, :string,
    default: nil,
    doc: "A command or a file in monospace, in one line under the words."
  )

  attr(:at, :any,
    default: nil,
    doc: "When: a `DateTime`, shown as \"3m ago\", or your own words."
  )

  attr(:muted, :boolean, default: false, doc: "Quiet text, and at most four lines of it.")

  attr(:highlighted, :boolean,
    default: false,
    doc: "A tinted line, for what a person said between the others."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")
  slot(:leading, doc: "Your own icon, instead of `icon`. It gets the `color` too.")
  slot(:inner_block, required: true, doc: "What happened.")

  def activity_item(assigns) do
    ~H"""
    <li
      id={@id}
      class={Class.merge(["lui-activity-item", @class])}
      data-color={@color != "neutral" && @color}
      data-muted={@muted}
      data-highlighted={@highlighted}
      {@rest}
    >
      <.icon :if={@icon && @leading == []} name={@icon} class="lui-activity-icon" />
      <span :if={@leading != []} class="lui-activity-icon">{render_slot(@leading)}</span>
      <div class="lui-activity-text">
        <span :if={@color in ~w(warning danger)} class="lui-sr-only">{Shared.translate(
          if @color == "danger", do: "Error", else: "Warning"
        )}:</span>
        <div>{if @muted, do: trim(render_slot(@inner_block)), else: render_slot(@inner_block)}</div>
        <code :if={@code} title={@code}>{@code}</code>
      </div>
      <time :if={is_binary(@at)}>{@at}</time>
      <.relative_time
        :if={@at && !is_binary(@at)}
        id={@id && "#{@id}-at"}
        datetime={@at}
        format="short"
      />
    </li>
    """
  end

  # Its line breaks are kept, so those around the text in the template must go, also around the
  # comments of `debug_heex_annotations`.
  defp trim(slot),
    do:
      slot
      |> Phoenix.HTML.Safe.to_iodata()
      |> IO.iodata_to_binary()
      |> String.replace(~r/<!--.*?-->/s, "")
      |> String.trim()
      |> Phoenix.HTML.raw()
end
