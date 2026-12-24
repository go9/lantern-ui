defmodule LanternUI.Agent.Parts do
  @moduledoc false
  # What several agent components are made of. `assets/agent/README.md` says when to use which.
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Components.Button
  alias LanternUI.Components.Icon
  alias LanternUI.Components.RelativeTime
  alias LanternUI.Components.Tabs
  alias LanternUI.Shared
  alias Phoenix.LiveView.JS

  @doc "Takes an answer back, after the line it left. With an id, so that a patch makes it of no other button."
  attr(:id, :string, required: true)
  attr(:label, :string, required: true)

  def undo(assigns) do
    ~H"""
    <Button.button
      id={@id}
      type="submit"
      name="action"
      value="undo"
      size="sm"
      variant="ghost"
      class="lui-agent-btn lui-agent-undo"
      formnovalidate
    >
      {@label}
    </Button.button>
    """
  end

  @doc """
  A running clock. The browser counts, so a patch does not move it. `ms` is where it starts,
  see `since/1`. A clock that has stopped is `clock/2`, as text. Screen readers skip a running
  one: when the time matters, the component says it in words.
  """
  attr(:id, :string, required: true)
  attr(:ms, :integer, default: 0)
  attr(:down, :boolean, default: false, doc: "Count down to zero.")

  attr(:format, :string,
    default: "tenths",
    values: ~w(tenths clock recording),
    doc: "`3.4s`, `1:05` or `01:05`. After an hour `1h 4m` or `1:04:05`, after a day `2d 3h`."
  )

  attr(:class, :any, default: nil)

  def timer(assigns) do
    ~H"""
    <span
      id={@id}
      class={Class.merge(["lui-agent-timer", @class])}
      aria-hidden="true"
      phx-hook="LanternAgentTimer"
      phx-update="ignore"
      data-ms={@ms}
      data-down={@down}
      data-format={@format}
    >{clock(@ms, @format)}</span>
    """
  end

  @doc """
  How long something takes: a `timer/1` from `started_at`, and the time it took once there is a
  `finished_at`. Nothing without a start.
  """
  attr(:id, :string, required: true)
  attr(:started_at, DateTime, default: nil)
  attr(:finished_at, DateTime, default: nil)
  attr(:format, :string, default: "clock", doc: "Of the running clock, see `timer/1`.")

  def elapsed(assigns) do
    ~H"""
    <.timer :if={@started_at && !@finished_at} id={@id} ms={since(@started_at)} format={@format} />
    <span :if={@started_at && @finished_at} class="lui-agent-timer">{took(@started_at, @finished_at)}</span>
    """
  end

  @doc "The time between two moments, as `1:05` or `1:04:05`."
  def took(from, to), do: to |> DateTime.diff(from, :millisecond) |> max(0) |> clock("clock")

  @doc "Milliseconds since `time`, or 0 without one."
  def since(nil), do: 0
  def since(time), do: max(DateTime.diff(DateTime.utc_now(), time, :millisecond), 0)

  @doc "Milliseconds as `timer/1` writes them."
  def clock(ms, "tenths") when ms >= 3_600_000, do: ms |> div(1000) |> RelativeTime.elapsed()
  def clock(ms, _format) when ms >= 86_400_000, do: ms |> div(1000) |> RelativeTime.elapsed()
  def clock(ms, "recording"), do: ms |> clock("clock") |> String.pad_leading(5, "0")

  def clock(ms, "clock") do
    seconds = div(ms, 1000)
    minutes = div(seconds, 60)

    if minutes < 60,
      do: "#{minutes}:#{two(seconds)}",
      else: "#{div(minutes, 60)}:#{two(minutes)}:#{two(seconds)}"
  end

  def clock(ms, "tenths") do
    tenths = div(ms, 100)
    seconds = "#{tenths |> rem(600) |> div(10)}.#{rem(tenths, 10)}s"
    if tenths < 600, do: seconds, else: "#{div(tenths, 600)}m #{seconds}"
  end

  defp two(n), do: n |> rem(60) |> to_string() |> String.pad_leading(2, "0")

  @doc """
  Content that folds open and shut, and whose height glides when the content changes. A
  closed one is out of the tab order. Its button has `aria-expanded`, `aria-controls` with the
  same `id`, and `phx-click={toggle(id)}`. CSS sets `--lui-agent-fold` for another duration and
  reads the height of the content from `--lui-agent-height`.
  """
  attr(:id, :string, required: true)

  attr(:open, :boolean,
    required: true,
    doc: "Until the person uses the button. Then they decide."
  )

  attr(:class, :any, default: nil)
  slot(:inner_block, required: true)

  def reveal(assigns) do
    ~H"""
    <div
      id={@id}
      class={Class.merge(["lui-agent-reveal", @class])}
      data-open={to_string(@open)}
      phx-hook="LanternAgentHeight"
      phx-mounted={JS.ignore_attributes("style")}
    >
      <div>{render_slot(@inner_block)}</div>
    </div>
    """
  end

  @doc "Opens and closes a `reveal/1` from its button. LiveView keeps the choice across patches."
  def toggle(id) do
    JS.toggle_attribute({"aria-expanded", "true", "false"})
    |> JS.toggle_attribute({"data-open", "true", "false"}, to: "##{id}")
  end

  @doc """
  Text that types itself out as it grows. `text` is all there is so far. It announces nothing:
  the component says once, in a `role="status"`, that the answer is there.
  """
  attr(:id, :string, required: true)
  attr(:text, :string, required: true)

  attr(:streaming, :boolean,
    required: true,
    doc: "More may come. Text that is complete from the start is just shown."
  )

  attr(:class, :any, default: nil)
  attr(:rest, :global)

  def stream_text(assigns) do
    ~H"""
    <span
      id={@id}
      class={Class.merge(["lui-agent-stream", @class])}
      phx-hook="LanternAgentStream"
      phx-update="ignore"
      data-text={@text}
      data-streaming={@streaming}
      {@rest}
    >{@text}</span>
    """
  end

  @doc """
  Copies the text of the element with the id `from`, or its `data-lui-copy`, and shows a check for a
  moment. Without a block it is only an icon. With `download`, a file name, it saves the text.
  """
  attr(:id, :string, required: true)
  attr(:label, :string, required: true)
  attr(:from, :string, required: true)
  attr(:class, :any, default: nil)
  attr(:download, :string, default: nil)
  slot(:inner_block)

  def copy(assigns) do
    ~H"""
    <Button.button
      id={@id}
      type="button"
      size={if @inner_block == [], do: "icon-xs", else: "xs"}
      variant="ghost"
      aria-label={@label}
      title={@inner_block == [] && @label}
      class={["lui-agent-copy", @class]}
      phx-hook="LanternAgentCopy"
      phx-mounted={JS.ignore_attributes("data-copied")}
      data-from={@from}
      data-download={@download}
      data-copied-text={if @download, do: Shared.translate("Saved"), else: Shared.translate("Copied")}
      data-failed-text={Shared.translate("Could not copy")}
    >
      <Icon.icon name={if @download, do: "arrow-down-tray", else: "square-2-stack"} /><Icon.icon name="check" />{render_slot(
        @inner_block
      )}
    </Button.button>
    <span id={"#{@id}-status"} class="lui-sr-only" role="status"></span>
    """
  end

  @doc """
  A link to the `href`, `navigate` or `patch` in `from`, a slot or assigns, or only its text
  without one. An `href` opens in a new tab.
  """
  attr(:from, :map, required: true)
  attr(:class, :any, default: nil)
  attr(:rest, :global)
  slot(:inner_block, required: true)

  def source_link(assigns) do
    assigns = assign(assigns, :link, link_to(assigns.from))

    ~H"""
    <.link :if={@link != []} class={@class} {@link} {@rest}>{render_slot(@inner_block)}</.link>
    <span :if={@link == []} class={@class} {@rest}>{render_slot(@inner_block)}</span>
    """
  end

  @doc """
  What a `<.link>` needs, or `[]`. An agent makes up addresses, so only the web, a mail and a path
  are links. `<.link>` raises for others, but not for ` javascript:` with a space in front.
  """
  def link_to(%{href: "mailto:" <> _ = href}), do: [href: href]

  def link_to(from) do
    with {key, to} <-
           Enum.find(from, fn {k, to} -> k in [:href, :navigate, :patch] && is_binary(to) end),
         true <- to =~ ~r{\A(https?://|[/?#])} do
      if key == :href, do: [href: to, target: "_blank", rel: "noreferrer"], else: [{key, to}]
    else
      _ -> []
    end
  end

  @doc """
  What `<.link>` takes for the `navigate`, `patch` or `href` of a row: `[navigate: "/a"]`, or `[]`
  without one. An address that a browser would run, or that `<.link>` refuses with an error,
  such as `javascript:`, is none: it may come from people.
  """
  def destination(row) do
    Enum.find_value([:navigate, :patch, :href], [], fn key ->
      if to = safe(key, row[key]), do: [{key, to}]
    end)
  end

  # A path or a query, where a colon is only text, or one of a few schemes.
  defp safe(:href, to) when is_binary(to), do: LanternUI.Shared.safe_href(to)

  defp safe(_live, to) when is_binary(to),
    do: if(to =~ ~r/\A(https?:|[^:\/?#]*([\/?#]|\z))/, do: to)

  defp safe(_key, to), do: to

  @doc """
  A list whose highlight glides to the row under the pointer or the focus. Each row has
  `data-glide-row`. A row with `data-active` gets it while nothing is hovered.
  """
  attr(:id, :string, required: true)
  attr(:class, :any, default: nil)
  attr(:rest, :global)
  slot(:inner_block, required: true)

  def glide(assigns) do
    ~H"""
    <div
      id={@id}
      class={Class.merge(["lui-agent-glide", @class])}
      phx-hook="LanternAgentGlide"
      {@rest}
    >
      <span
        class="lui-agent-glide-mark"
        aria-hidden="true"
        phx-mounted={JS.ignore_attributes("style")}
      />
      {render_slot(@inner_block)}
    </div>
    """
  end

  @doc """
  A few choices in one pill, with a thumb that slides to the chosen one. `on_change` gets the
  value as `%{"tab" => value}`.
  """
  attr(:id, :string, required: true)
  attr(:label, :string, required: true)
  attr(:options, :list, required: true, doc: "`{label, value}` pairs.")
  attr(:value, :string, required: true)
  attr(:on_change, :string, required: true)
  attr(:class, :any, default: nil)

  def segments(assigns) do
    ~H"""
    <Tabs.tabs_list
      id={@id}
      class={["lui-agent-segments", @class]}
      role="radiogroup"
      aria-label={@label}
      active_tab={@value}
      style={"--n: #{length(@options)}; --i: #{Enum.find_index(@options, &(elem(&1, 1) == @value)) || 0}"}
    >
      <:tab
        :for={{label, value} <- @options}
        name={value}
        phx-click={@on_change}
        phx-value-tab={value}
      >
        {label}
      </:tab>
      <span class="lui-agent-segments-thumb" aria-hidden="true"></span>
    </Tabs.tabs_list>
    """
  end
end
