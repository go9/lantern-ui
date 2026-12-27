defmodule LanternUI.Components.LogView do
  @moduledoc """
  `log_view/1` shows log lines in monospace. `log_line/1` is one line, with an optional time,
  channel, severity, duration and details.

  Use it for command output and run traces, which people read and do not edit.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Components.Button
  alias LanternUI.Components.RelativeTime
  alias LanternUI.Deprecated
  alias LanternUI.Shared
  alias Phoenix.LiveView.JS

  @doc """
  The view around the lines.

      <.log_view label="Deploy" copy follow class="max-h-96">
        <.log_line at="12:04:03" channel="bash" text="ls -la src" />
      </.log_view>

  With a height the lines scroll and the header stays in place. A long line scrolls inside the
  view, never the page. `--lui-log-view-gutter-w` sets the width of the time column.

  For thousands of lines, `truncate` cuts each one to the width of the view, and the browser draws
  only what is on screen. `follow` can be a switch in the header: turning it on goes to the end.

      <.log_view id="trace" follow={@follow} truncate class="max-h-96">
        <:actions><.switch id="follow" name="follow" label="Follow" checked={@follow} phx-click="follow" /></:actions>
        <.log_line id="line-1" at="12:04:03" text="Read the plan"><:detail><pre>{@json}</pre></:detail></.log_line>
        <:empty>Nothing yet.</:empty>
      </.log_view>
  """
  attr(:id, :string, default: nil, doc: "DOM id. Generated for `follow` and `copy`.")
  attr(:label, :string, default: nil, doc: "Heading, and the name screen readers hear.")
  attr(:wrap, :boolean, default: false, doc: "Break long lines instead of scrolling them.")

  attr(:truncate, :boolean, default: false, doc: "Cut long lines off instead of scrolling them.")

  attr(:follow, :boolean,
    default: false,
    doc: "Start at the last line and stay with new ones, unless people scroll up."
  )

  attr(:copy, :boolean, default: false, doc: "Show a button that copies every line.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes for the view.")
  slot(:actions, doc: "Controls at the end of the header, such as a filter.")
  slot(:empty, doc: "A line for when there are none.")
  slot(:inner_block, required: true, doc: "The `log_line/1` lines.")

  def log_view(assigns) do
    assigns =
      if assigns.follow || assigns.copy,
        do: Shared.put_id(assigns, assigns.id, "log"),
        else: assigns

    ~H"""
    <div
      id={@id}
      class={Class.merge(["lui-log-view", @class])}
      data-wrap={@wrap && "true"}
      data-truncate={@truncate}
      data-follow={@follow}
      phx-hook={(@follow || @copy) && "LanternLogView"}
      role="group"
      aria-label={@label || Shared.translate("Log")}
      tabindex="0"
      {@rest}
    >
      <div :if={@label || @actions != [] || @copy} class="lui-log-view-header">
        <span :if={@label} class="lui-log-view-label">{@label}</span>
        <span class="lui-log-view-actions">
          {render_slot(@actions)}
          <Button.button :if={@copy} type="button" variant="ghost" size="xs" data-part="copy">
            <span
              role="status"
              data-copied={Shared.translate("Copied")}
              data-refused={Shared.translate("Could not copy")}
            >{Shared.translate("Copy")}</span>
          </Button.button>
        </span>
      </div>
      <ol class="lui-log-view-lines" data-part="lines">
        {render_slot(@inner_block)}
      </ol>
      <p :if={@empty != []} class="lui-log-view-empty">{render_slot(@empty)}</p>
    </div>
    """
  end

  @doc """
  One line. `severity` colors it, and screen readers hear it.

      <.log_view>
        <.log_line
          id="line-7"
          at="12:04:05"
          channel="bash"
          severity="error"
          text="No such file or directory"
          meta="412 ms"
        >
          <:detail><pre>exit status 2</pre></:detail>
        </.log_line>
      </.log_view>

  `text` keeps its spaces. For a line with markup, such as a link, write it inside instead.

  `bar` draws when the line ran, and for how long. `left` and `width` are percentages of a time
  that the lines share, and `color` and `variant` are those of `gantt/1`. In a narrow view the bars
  hide, so say the time in `at` and `meta` too:

      <.log_view label="Build">
        <.log_line at="12:04:03" text="mix compile" meta="24s" bar={%{left: 0, width: 40, color: "info"}} />
        <.log_line at="12:04:27" text="mix test" meta="36s" bar={%{left: 40, width: 60, color: "danger"}} />
      </.log_view>

  `detail` is folded under the line. What people opened stays open while the server adds lines.
  For that, give lines with a `detail` an `id`, or the loop a `:key`. With large details, add a
  `phx-click` that says which line was opened, and render the detail's content only then.
  """
  attr(:id, :string, default: nil, doc: "DOM id. Generated for a line with `detail`.")
  attr(:text, :string, default: nil, doc: "The line itself.")

  attr(:at, :any,
    default: nil,
    doc: "When. A `DateTime` shows as the time in the reader's own zone; a string stays as it is."
  )

  attr(:channel, :string, default: nil, doc: "Where it comes from: a tool, stream or service.")

  attr(:severity, :string,
    default: "neutral",
    values: ~w(neutral info success warning error),
    doc: "How bad it is."
  )

  attr(:meta, :string, default: nil, doc: "Short text at the end, usually a duration.")

  attr(:bar, :map,
    default: nil,
    doc:
      "When it ran, drawn before `meta`: `left` and `width`, and maybe a `color` and a `variant`."
  )

  attr(:selected, :boolean, default: false, doc: "Marks the current line.")
  attr(:open, :boolean, default: false, doc: "Show the `detail` at first.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes for the line.")
  slot(:leading, doc: "Your own icon before the text, instead of `channel`.")
  slot(:inner_block, doc: "The line as markup, instead of `text`.")
  slot(:detail, doc: "Folded under the line. A `pre` in it keeps its line breaks.")

  def log_line(assigns) do
    # A map update, not assign/3: an old atom value must not count as a change.
    assigns = %{
      assigns
      | severity: Deprecated.string(assigns.severity, "log_line severity") || "neutral"
    }

    assigns = Shared.put_item_id(assigns, "line", [:text, :inner_block])

    ~H"""
    <li
      id={@id}
      class={Class.merge(["lui-log-line", @class])}
      data-severity={@severity}
      data-selected={@selected && "true"}
      aria-current={@selected && "true"}
      {@rest}
    >
      <details
        :if={@detail != []}
        class="lui-log-line-details"
        open={@open}
        phx-mounted={JS.ignore_attributes(["open"])}
      >
        <summary class="lui-log-line-row">
          <.cells
            at={@at}
            channel={@channel}
            leading={@leading}
            severity={@severity}
            text={@text}
            inner_block={@inner_block}
            meta={@meta}
            bar={@bar}
          />
        </summary>
        <div class="lui-log-line-detail">{render_slot(@detail)}</div>
      </details>
      <div :if={@detail == []} class="lui-log-line-row">
        <.cells
          at={@at}
          channel={@channel}
          leading={@leading}
          severity={@severity}
          text={@text}
          inner_block={@inner_block}
          meta={@meta}
          bar={@bar}
        />
      </div>
    </li>
    """
  end

  defp cells(assigns) do
    ~H"""
    <span :if={@severity != "neutral"} class="lui-sr-only">{Shared.translate(
      String.capitalize(@severity)
    )}:</span>
    <RelativeTime.relative_time
      :if={is_struct(@at)}
      class="lui-log-line-at"
      datetime={@at}
      format="time"
    />
    <time :if={@at && !is_struct(@at)} class="lui-log-line-at">{@at}</time>
    <span :if={@channel} class="lui-log-line-channel">{@channel}</span>
    <span :if={@leading != []} class="lui-log-line-icon">{render_slot(@leading)}</span>
    <span :if={@text} class="lui-log-line-body">{@text}</span>
    <span :if={!@text} class="lui-log-line-body" data-markup>{render_slot(@inner_block)}</span>
    <span :if={@bar} class="lui-log-line-bar" aria-hidden="true"><i
      class="lui-time-bar"
      data-color={@bar[:color]}
      data-variant={@bar[:variant]}
      style={place(@bar)}
    ></i></span>
    <span :if={@meta} class="lui-log-line-meta">{@meta}</span>
    """
  end

  # Kept inside its column, also when a line ran past the ends of the shared time.
  defp place(%{left: left, width: width}) do
    [from, to] = for at <- [left, left + width], do: at |> max(0) |> min(100)
    "left:#{Float.round(from / 1, 3)}%;width:#{Float.round((to - from) / 1, 3)}%"
  end
end
