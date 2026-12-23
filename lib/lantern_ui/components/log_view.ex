defmodule LanternUI.Components.LogView do
  @moduledoc """
  Log lines in monospace, each with an optional time, channel, severity and
  duration. Server-rendered; no hook.

  Use it for command output and run traces, which are read and not edited. Long
  lines scroll inside the view, never the page; `wrap` breaks them instead. Give
  the root a height and the header stays in place while the lines scroll.
  `--lui-log-view-gutter-w` sets the width of the time column.

  A line with `:detail` is a native `<details>`. `open` sets how it starts; after
  that the browser owns it, so a patch that adds lines does not close what the
  reader opened.
  """
  use Phoenix.Component

  alias LanternUI.{Class, Deprecated}
  alias Phoenix.LiveView.JS

  @severity_labels %{
    "neutral" => nil,
    "info" => "Info",
    "success" => "Success",
    "warning" => "Warning",
    "error" => "Error"
  }

  @doc """
  Renders the view around `log_line/1` elements.

      <.log_view id="run-trace" label="Trace">
        <.log_line at="12:04:03" channel="bash">ls -la src</.log_line>
      </.log_view>
  """
  attr(:id, :string, default: nil, doc: "DOM id for the root element.")

  attr(:label, :string,
    default: nil,
    doc: "Heading above the lines, and the name screen readers hear."
  )

  attr(:wrap, :boolean, default: false, doc: "Break long lines instead of scrolling them.")
  attr(:class, :any, default: nil, doc: "Extra classes merged onto the root element.")
  attr(:rest, :global, doc: "Arbitrary HTML/`phx-*` attributes passed through.")
  slot(:actions, doc: "Controls at the right of the header (filters, toggles).")
  slot(:inner_block, required: true, doc: "One or more `log_line/1` children.")

  def log_view(assigns) do
    ~H"""
    <div
      id={@id}
      class={Class.merge(["lui-log-view", @class])}
      data-wrap={@wrap && "true"}
      role="group"
      aria-label={@label || "Log"}
      tabindex="0"
      {@rest}
    >
      <div :if={@label || @actions != []} class="lui-log-view-header">
        <span :if={@label} class="lui-log-view-label">{@label}</span>
        <span :if={@actions != []} class="lui-log-view-actions">{render_slot(@actions)}</span>
      </div>
      <ol class="lui-log-view-lines">
        {render_slot(@inner_block)}
      </ol>
    </div>
    """
  end

  @doc """
  Renders one line.

      <.log_line at="12:04:05" channel="bash" severity="error" meta="412 ms">
        No such file or directory
        <:detail>exit status 2</:detail>
      </.log_line>
  """
  attr(:at, :string,
    default: nil,
    doc: "Time, already formatted; the component does not format it."
  )

  attr(:channel, :string,
    default: nil,
    doc: "What produced the line: a tool, stream or subsystem."
  )

  attr(:severity, :string,
    values: Map.keys(@severity_labels),
    default: "neutral",
    doc: "Colors the line's edge and is read out to screen readers."
  )

  attr(:meta, :string, default: nil, doc: "Short text at the end, usually a duration.")
  attr(:selected, :boolean, default: false, doc: "Marks the line as the current one.")
  attr(:open, :boolean, default: false, doc: "Start with `:detail` shown.")
  attr(:class, :any, default: nil, doc: "Extra classes merged onto the line root.")
  attr(:rest, :global, doc: "Arbitrary HTML/`phx-*` attributes passed through.")
  slot(:inner_block, required: true, doc: "The line's text. Spaces inside it are kept.")
  slot(:detail, doc: "Text folded under the line, such as a stack trace.")

  def log_line(assigns) do
    severity = Deprecated.string(assigns.severity, "log_line severity") || "neutral"

    # A map update, not assign/3: an old atom value must not count as a change on
    # every render, which would resend it for each line.
    assigns =
      %{
        assigns
        | severity: severity,
          inner_block: trim_edges(assigns.inner_block),
          detail: trim_edges(assigns.detail)
      }
      |> assign(:severity_label, @severity_labels[severity])

    ~H"""
    <li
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
          <.log_line_cells
            at={@at}
            channel={@channel}
            meta={@meta}
            severity_label={@severity_label}
            body={@inner_block}
          />
        </summary>
        <div class="lui-log-line-detail">{render_slot(@detail)}</div>
      </details>
      <div :if={@detail == []} class="lui-log-line-row">
        <.log_line_cells
          at={@at}
          channel={@channel}
          meta={@meta}
          severity_label={@severity_label}
          body={@inner_block}
        />
      </div>
    </li>
    """
  end

  # The text is `white-space: pre`, so the newlines a template puts around slot
  # content would draw as blank rows. Only the template's own outer text is
  # trimmed; leading spaces in the data stay.
  defp trim_edges(slots),
    do: Enum.map(slots, fn slot -> %{slot | inner_block: trim(slot.inner_block)} end)

  # A slot body is rendered markup or a function that returns it.
  defp trim(fun) when is_function(fun, 2), do: fn changed, arg -> trim(fun.(changed, arg)) end

  defp trim(%Phoenix.LiveView.Rendered{static: static, fingerprint: fingerprint} = rendered) do
    static =
      static
      |> List.update_at(0, &String.trim_leading/1)
      |> List.update_at(-1, &String.trim_trailing/1)

    # Other statics than the template's, so another fingerprint for the client.
    %{rendered | static: static, fingerprint: :erlang.phash2({fingerprint, :trimmed})}
  end

  defp trim(other), do: other

  attr(:at, :string, required: true)
  attr(:channel, :string, required: true)
  attr(:meta, :string, required: true)
  attr(:severity_label, :string, required: true)
  attr(:body, :any, required: true)

  defp log_line_cells(assigns) do
    ~H"""
    <span :if={@severity_label} class="lui-sr-only">{@severity_label}:</span>
    <time :if={@at} class="lui-log-line-at">{@at}</time>
    <span :if={@channel} class="lui-log-line-channel">{@channel}</span>
    <span class="lui-log-line-body">{render_slot(@body)}</span>
    <span :if={@meta} class="lui-log-line-meta">{@meta}</span>
    """
  end
end
