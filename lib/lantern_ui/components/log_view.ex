defmodule LanternUI.Components.LogView do
  @moduledoc """
  `log_view/1` shows log lines in monospace. `log_line/1` is one line, with an optional time,
  channel, severity, duration and details.

  Use it for command output and run traces, which people read and do not edit.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Components.Button
  alias LanternUI.Deprecated
  alias LanternUI.Shared
  alias Phoenix.LiveView.JS

  defp word(:log), do: "Log"
  defp word(:copy), do: "Copy"
  defp word(:copied), do: "Copied"
  defp word(:refused), do: "Could not copy"
  defp word("info"), do: "Info"
  defp word("success"), do: "Success"
  defp word("warning"), do: "Warning"
  defp word("error"), do: "Error"

  @doc """
  The view around the lines.

      <.log_view label="Deploy" copy follow class="max-h-96">
        <.log_line at="12:04:03" channel="bash" text="ls -la src" />
      </.log_view>

  With a height the lines scroll and the header stays in place. A long line scrolls inside the
  view, never the page. `--lui-log-view-gutter-w` sets the width of the time column.
  """
  attr(:id, :string, default: nil, doc: "DOM id. Generated for `follow` and `copy`.")
  attr(:label, :string, default: nil, doc: "Heading, and the name screen readers hear.")
  attr(:wrap, :boolean, default: false, doc: "Break long lines instead of scrolling them.")

  attr(:follow, :boolean,
    default: false,
    doc: "Start at the last line and stay with new ones, unless people scroll up."
  )

  attr(:copy, :boolean, default: false, doc: "Show a button that copies every line.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes for the view.")
  slot(:actions, doc: "Controls at the end of the header, such as a filter.")
  slot(:inner_block, required: true, doc: "The `log_line/1` lines.")

  def log_view(assigns) do
    hook = (assigns.follow || assigns.copy) && "LanternLogView"
    assigns = if hook, do: Shared.put_id(assigns, assigns.id, "log"), else: assigns
    # A map update, not assign/3: it follows from the two attributes, and is no change by itself.
    assigns = Map.put(assigns, :hook, hook)

    ~H"""
    <div
      id={@id}
      class={Class.merge(["lui-log-view", @class])}
      data-wrap={@wrap && "true"}
      data-follow={@follow}
      phx-hook={@hook}
      role="group"
      aria-label={@label || word(:log)}
      tabindex="0"
      {@rest}
    >
      <div :if={@label || @actions != [] || @copy} class="lui-log-view-header">
        <span class="lui-log-view-label">{@label}</span>
        <span class="lui-log-view-actions">
          {render_slot(@actions)}
          <Button.button :if={@copy} type="button" variant="ghost" size="xs" data-part="copy">
            <span
              role="status"
              data-copied={word(:copied)}
              data-refused={word(:refused)}
            >{word(:copy)}</span>
          </Button.button>
        </span>
      </div>
      <ol class="lui-log-view-lines" data-part="lines">
        {render_slot(@inner_block)}
      </ol>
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

  `detail` is folded under the line. What people opened stays open while the server adds lines.
  For that, give lines with a `detail` an `id`, or the loop a `:key`.
  """
  attr(:id, :string, default: nil, doc: "DOM id. Generated for a line with `detail`.")
  attr(:text, :string, default: nil, doc: "The line itself.")
  attr(:at, :string, default: nil, doc: "When, already formatted.")
  attr(:channel, :string, default: nil, doc: "Where it comes from: a tool, stream or service.")

  attr(:severity, :string,
    default: "neutral",
    values: ~w(neutral info success warning error),
    doc: "How bad it is."
  )

  attr(:meta, :string, default: nil, doc: "Short text at the end, usually a duration.")
  attr(:selected, :boolean, default: false, doc: "Marks the current line.")
  attr(:open, :boolean, default: false, doc: "Show the `detail` at first.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes for the line.")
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
            severity={@severity}
            text={@text}
            body={@inner_block}
            meta={@meta}
          />
        </summary>
        <div class="lui-log-line-detail">{render_slot(@detail)}</div>
      </details>
      <div :if={@detail == []} class="lui-log-line-row">
        <.cells
          at={@at}
          channel={@channel}
          severity={@severity}
          text={@text}
          body={@inner_block}
          meta={@meta}
        />
      </div>
    </li>
    """
  end

  defp cells(assigns) do
    ~H"""
    <span :if={@severity != "neutral"} class="lui-sr-only">{word(@severity)}:</span>
    <time :if={@at} class="lui-log-line-at">{@at}</time>
    <span :if={@channel} class="lui-log-line-channel">{@channel}</span>
    <span :if={@text} class="lui-log-line-body">{@text}</span>
    <span :if={!@text} class="lui-log-line-body" data-markup>{render_slot(@body)}</span>
    <span :if={@meta} class="lui-log-line-meta">{@meta}</span>
    """
  end
end
