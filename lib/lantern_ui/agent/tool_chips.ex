defmodule LanternUI.Agent.ToolChips do
  @moduledoc """
  `tool_chips/1` sums up a run of an agent: the tools it used, and the files it changed.
  """
  use Phoenix.Component

  import LanternUI.Components.Icon
  import LanternUI.Components.RelativeTime

  alias LanternUI.Agent.Parts
  alias LanternUI.Class
  alias LanternUI.Shared
  alias Phoenix.LiveView.JS

  @doc ~S"""
  Add a tool when the agent uses it, and the files at the end.

      <.tool_chips
        id="run"
        label="4 tool calls"
        started_at={@run.started_at}
        finished_at={@run.finished_at}
      >
        <:tool label="Think" icon="sparkles" note="Planning the week">
          Weekend demand carries pistachio, so it goes first.
        </:tool>
        <:tool :for={call <- @run.calls} label={call.name} target={call.target} output={call.output} />
        <:file :for={file <- @run.files} name={file.path} added={file.added} removed={file.removed} diff={file.diff} />
      </.tool_chips>

  It is open until there is a `finished_at`, or as `open` says. A tool with `output` or a block
  opens too. What the person opens or closes stays that way, and keeps the list open.

  In `output` and `diff`, lines that start with `+` are green and those with `-` red.
  """
  attr(:id, :string, default: nil, doc: "Element id. One is generated without it.")

  attr(:label, :string,
    required: true,
    doc: "What was done, in a few words. Screen readers hear it when it changes."
  )

  attr(:started_at, DateTime,
    default: nil,
    doc: "Shows how long it takes since then, such as `1m 5s`. In UTC."
  )

  attr(:finished_at, DateTime, default: nil, doc: "Stops the time and folds up the list.")

  attr(:open, :boolean,
    default: nil,
    doc: "Show the list. Without it, it shows until the run is finished."
  )

  attr(:more, :integer, default: nil, doc: "How many files are left out: `+2 more` after them.")
  attr(:on_more, :any, default: nil, doc: "Event or `JS` command. Makes `more` a button.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")

  slot :tool, doc: "One use of a tool. The block says in words what came of it." do
    attr(:id, :string, doc: "Needed only when earlier tools can go away.")
    attr(:label, :string, required: true, doc: "What it did.")
    attr(:icon, :string, doc: "Name of a Lantern icon. `command-line` without it.")
    attr(:target, :string, doc: "A file or a command, in a chip.")
    attr(:note, :string, doc: "Words in the chip, in place of a target.")
    attr(:output, :string, doc: "What it printed or wrote, as lines of code.")
  end

  slot :file, doc: "A changed file. Its text, if any, is ignored." do
    attr(:name, :string, required: true, doc: "The name.")
    attr(:added, :integer, doc: "Lines added.")
    attr(:removed, :integer, doc: "Lines removed.")
    attr(:diff, :string, doc: "The changed lines, shown on hover, focus and tap.")
  end

  def tool_chips(assigns) do
    assigns =
      assigns
      |> Shared.put_id(assigns.id, "tool-chips")
      |> assign(
        :open?,
        if(is_nil(assigns.open), do: is_nil(assigns.finished_at), else: assigns.open)
      )

    ~H"""
    <div
      id={@id}
      class={Class.merge(["lui-agent-tools", @class])}
      phx-hook="LanternAgentTools"
      {@rest}
    >
      <button
        type="button"
        class="lui-agent-tools-toggle"
        aria-expanded={to_string(@open?)}
        aria-controls={"#{@id}-list"}
        phx-click={Parts.toggle("#{@id}-list")}
      >
        <.icon name="chevron-down" />
        <span>{@label}</span>
        <.relative_time
          :if={@started_at}
          id={"#{@id}-timer"}
          class="lui-agent-timer"
          datetime={@started_at}
          until={@finished_at}
          format="elapsed"
          aria-hidden={!@finished_at && "true"}
        />
      </button>
      <%!-- A status inside a button is not announced. --%>
      <span class="lui-sr-only" role="status">{@label}</span>
      <Parts.reveal id={"#{@id}-list"} open={@open?}>
        <.tool :for={{tool, i} <- Enum.with_index(@tool)} id={"#{@id}-#{tool[:id] || i}"} tool={tool} />
        <div :if={@file != []} class="lui-agent-tools-files">
          <.changed
            :for={{file, i} <- Enum.with_index(@file)}
            id={"#{@id}-file-#{i}"}
            file={file}
            index={i}
          />
          <button
            :if={@more && @on_more}
            type="button"
            class="lui-agent-tools-more"
            phx-click={@on_more}
          >
            {more(@more)}
          </button>
          <span :if={@more && !@on_more} class="lui-agent-tools-more">{more(@more)}</span>
        </div>
      </Parts.reveal>
    </div>
    """
  end

  defp more(count), do: Shared.translate("+%{count} more", count: count)

  attr(:id, :string, required: true)
  attr(:tool, :map, required: true)

  defp tool(assigns) do
    assigns = assign(assigns, :opens?, assigns.tool[:output] || assigns.tool.inner_block)

    ~H"""
    <div class="lui-agent-tool">
      <button
        :if={@opens?}
        type="button"
        class="lui-agent-tool-line"
        aria-expanded="false"
        aria-controls={"#{@id}-output"}
      ><.line tool={@tool} /><.icon name="chevron-down" /></button>
      <div :if={!@opens?} class="lui-agent-tool-line"><.line tool={@tool} /></div>
      <Parts.reveal :if={@opens?} id={"#{@id}-output"} open={false}>
        <div class="lui-agent-tool-output">
          <.code :if={@tool[:output]} text={@tool.output} />
          {if @tool.inner_block, do: render_slot(@tool)}
        </div>
      </Parts.reveal>
    </div>
    """
  end

  attr(:tool, :map, required: true)

  defp line(assigns) do
    ~H"""
    <.icon name={@tool[:icon] || "command-line"} />
    <span>{@tool.label}</span>
    <code :if={@tool[:target]}>{@tool.target}</code>
    <span :if={!@tool[:target] && @tool[:note]}>{@tool.note}</span>
    """
  end

  attr(:id, :string, required: true)
  attr(:file, :map, required: true)
  attr(:index, :integer, required: true)

  defp changed(assigns) do
    ~H"""
    <span
      id={@id}
      style={"--i: #{min(@index, 5)}"}
      phx-hook={@file[:diff] && "LanternAgentToolFile"}
    >
      <button
        :if={@file[:diff]}
        type="button"
        class="lui-agent-tools-file"
        aria-expanded="false"
        aria-controls={"#{@id}-diff"}
        phx-mounted={JS.ignore_attributes("aria-expanded")}
      ><.name file={@file} /></button>
      <span :if={!@file[:diff]} class="lui-agent-tools-file"><.name file={@file} /></span>
      <div
        :if={@file[:diff]}
        id={"#{@id}-diff"}
        class="lui-agent-tools-diff"
        popover
        phx-mounted={JS.ignore_attributes("style")}
      >
        <p><.name file={@file} /></p>
        <.code text={@file.diff} signs />
      </div>
    </span>
    """
  end

  attr(:file, :map, required: true)

  defp name(assigns) do
    ~H"""
    <span>{@file.name}</span><ins :if={@file[:added]}>+{@file.added}</ins><del :if={
      (@file[:removed] || 0) > 0
    }>−{@file.removed}</del>
    """
  end

  attr(:text, :string, required: true)
  attr(:signs, :boolean, default: false, doc: "CSS writes the sign, in a column of its own.")

  defp code(assigns) do
    ~H"""
    <code><span
      :for={line <- String.split(@text, ["\r\n", "\n"])}
      data-kind={kind(line)}
    >{if @signs, do: String.replace(line, ~r/^[-+ ]/, ""), else: line}</span></code>
    """
  end

  defp kind("+" <> _), do: "added"
  defp kind("-" <> _), do: "removed"
  defp kind(_line), do: nil
end
