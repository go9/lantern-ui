defmodule LanternUI.Agent.Thinking do
  @moduledoc """
  `thinking/1` shows what an agent did to get to its answer: a line that says what goes on,
  and under it the steps, one by one.
  """
  use Phoenix.Component

  import LanternUI.Agent.Text, only: [shimmer: 1]
  import LanternUI.Components.Icon
  import LanternUI.Components.RelativeTime
  import LanternUI.Components.StatusGlyph, only: [status_glyph: 1]

  alias LanternUI.Agent.Parts
  alias LanternUI.Class
  alias LanternUI.Shared

  @variants ~w(steps reasoning search coding)

  @doc """
  Add a step when the agent takes it, and set `state="done"` at the end.

      <.thinking state={@state} label={@label}>
        <:step :for={step <- @steps} detail={step.result}>{step.title}</:step>
      </.thinking>

  It is open while the agent works and folds up when it is done, or as `open` says. When the
  person opens or closes it, it stays that way.

  The last step is the one it works on, and the others are done. A step's own `state` says
  otherwise: `failed`, or `working` when several run at once.

  In a chat one line is enough for all the work. Keep it folded, let the `label` say what goes on
  now, and give it a clock. Afterwards the steps, their times and the cost are one press away:

      <.thinking
        open={false}
        state={@run.state}
        label={if @run.finished_at, do: "Worked for", else: @run.now}
        started_at={@run.started_at}
        finished_at={@run.finished_at}
      >
        <:step :for={step <- @run.steps} detail={step.took}>{step.title}</:step>
      </.thinking>

  `reasoning` is for sentences. `search` lists the pages that were read:

      <.thinking variant="search" state="done" label="Searched the web" query="waffle cones" more={7}>
        <:step href="https://example.com/cones" detail="example.com">Cones by the case</:step>
      </.thinking>

  `coding` lists files and commands. With `on_click` a step is a button, for instance to show
  its output. `selected` marks the one that is shown:

      <.thinking variant="coding" label="Running tools">
        <:step
          :for={tool <- @tools}
          detail={tool.target}
          added={tool.added}
          removed={tool.removed}
          selected={tool.id == @shown}
          on_click={JS.push("show", value: %{id: tool.id})}
        >
          {tool.name}
        </:step>
      </.thinking>
  """
  attr(:id, :string, default: nil, doc: "Element id. One is generated without it.")

  attr(:variant, :string,
    default: "steps",
    values: @variants,
    doc: "What the steps are: things to do, sentences, web pages, or files and commands."
  )

  attr(:state, :string,
    default: "working",
    values: ~w(working done failed),
    doc:
      "`working` shimmers, and the last step is under way. A run whose last step `failed` has failed too."
  )

  attr(:label, :string,
    default: nil,
    doc: "What goes on, or what was done. Screen readers hear it when it changes."
  )

  attr(:started_at, :any,
    default: nil,
    doc: "Shows how long it takes since then, such as `1m 5s`. A `DateTime`, or as Ecto gives it."
  )

  attr(:finished_at, :any,
    default: nil,
    doc: "Stops the time. Without it no time shows once it is `done`."
  )

  attr(:query, :string, default: nil, doc: "What was searched for, above the steps.")

  attr(:more, :integer,
    default: nil,
    doc: "How many steps are left out: `+7 more` below the rest."
  )

  attr(:open, :boolean,
    default: nil,
    doc: "Show the steps. Without it they show while it works. The person's own choice wins."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")
  slot(:icon, doc: "Replaces the sign before the label.")

  slot :step, doc: "One step. Its text is what was done." do
    attr(:state, :string,
      values: ~w(working done failed),
      doc:
        "Without it the last one is as the whole: `working`, `done` or `failed`. The others are `done`."
    )

    attr(:detail, :string, doc: "A file, a site or a result, in grey after the text.")
    attr(:href, :string, doc: "Makes the step a link. It opens in a new tab.")
    attr(:image, :string, doc: "URL of a site's icon, for `search`. A globe without it.")
    attr(:added, :integer, doc: "Lines added.")
    attr(:removed, :integer, doc: "Lines removed.")
    attr(:on_click, :any, doc: "Event or `JS` command. Makes the step a button.")
    attr(:selected, :boolean, doc: "Marks the button whose output is shown.")
  end

  def thinking(assigns) do
    working? = assigns.state not in ~w(done failed)

    failed? =
      !working? and
        (assigns.state == "failed" or match?(%{state: "failed"}, List.last(assigns.step)))

    last =
      if working?, do: "working", else: if(assigns.state == "failed", do: "failed", else: "done")

    assigns =
      assigns
      |> Shared.put_id(assigns.id, "thinking")
      |> assign(:variant, assigns.variant || "steps")
      |> assign(:working?, working?)
      |> assign(:sign, if(working?, do: "working", else: if(failed?, do: "failed", else: "done")))
      |> assign(:timed?, assigns.started_at && (working? || assigns.finished_at))
      |> assign(:open?, if(is_nil(assigns.open), do: working?, else: assigns.open))
      |> assign(
        :label,
        assigns.label || Shared.translate(if(working?, do: "Thinking", else: "Thought"))
      )
      |> assign(:steps, steps(assigns.step, last))

    ~H"""
    <div
      id={@id}
      class={Class.merge(["lui-agent-thinking", @class])}
      data-variant={@variant}
      data-state={@sign}
      {@rest}
    >
      <button
        type="button"
        class="lui-agent-thinking-toggle"
        aria-expanded={to_string(@open?)}
        aria-controls={"#{@id}-steps"}
        phx-click={Parts.toggle("#{@id}-steps")}
      >
        <span class="lui-agent-thinking-icon" aria-hidden="true">
          {render_slot(@icon)}
          <.status_glyph :if={@icon == []} status={@sign} />
        </span>
        <.shimmer :if={@working?}>{@label}</.shimmer>
        <span :if={!@working?} class="lui-agent-thinking-label">{@label}</span>
        <span :if={@sign == "failed"} class="lui-sr-only">{Shared.translate("Failed")}</span>
        <.relative_time
          :if={@timed?}
          id={"#{@id}-timer"}
          class="lui-agent-timer"
          datetime={@started_at}
          until={@finished_at}
          format="elapsed"
          aria-hidden={@working? && "true"}
        />
        <.icon name="chevron-down" />
      </button>
      <%!-- A status inside a button is not announced. --%>
      <span class="lui-sr-only" role="status" phx-no-format>{@label}<%= if @timed? && !@working? do %> <.relative_time
        id={"#{@id}-took"} datetime={@started_at} until={@finished_at} format="elapsed" /><% end %><%= if @sign == "failed" do %> {Shared.translate("Failed")}<% end %></span>
      <Parts.reveal id={"#{@id}-steps"} open={@open?}>
        <p :if={@query} class="lui-agent-thinking-query"><.icon name="magnifying-glass" />{@query}</p>
        <ul role="list" aria-label={Shared.translate("Steps")}>
          <li
            :for={{step, state, i} <- @steps}
            style={"--i: #{min(i, 3)}"}
            data-state={state}
            aria-current={state == "working" && "step"}
          >
            <.link
              :if={step[:href]}
              href={step[:href]}
              target="_blank"
              rel="noreferrer"
              class="lui-agent-step"
            >
              <.content step={step} state={state} index={i} variant={@variant} />
            </.link>
            <button
              :if={!step[:href] && step[:on_click]}
              type="button"
              class="lui-agent-step"
              aria-pressed={to_string(step[:selected] || false)}
              phx-click={step[:on_click]}
            >
              <.content step={step} state={state} index={i} variant={@variant} />
            </button>
            <div :if={!step[:href] && !step[:on_click]} class="lui-agent-step">
              <.content step={step} state={state} index={i} variant={@variant} />
            </div>
          </li>
        </ul>
        <p :if={@more} class="lui-agent-thinking-more">
          {Shared.translate("+%{count} more", count: @more)}
        </p>
      </Parts.reveal>
    </div>
    """
  end

  defp steps(steps, last) do
    count = length(steps)

    for {step, i} <- Enum.with_index(steps, 1) do
      {step, step[:state] || if(i == count, do: last, else: "done"), i - 1}
    end
  end

  attr(:step, :map, required: true)
  attr(:state, :string, required: true)
  attr(:index, :integer, required: true)
  attr(:variant, :string, required: true)

  defp content(assigns) do
    ~H"""
    <.status_glyph :if={@variant == "steps" || @state == "failed"} status={@state} />
    <span
      :if={@variant == "search" && @state != "failed"}
      class="lui-agent-step-site"
      data-tone={rem(@index, 3)}
    >
      <img :if={@step[:image]} src={@step[:image]} alt="" />
      <.icon :if={!@step[:image]} name="globe-alt" />
    </span>
    <span class="lui-agent-step-text">{render_slot(@step)}</span>
    <span :if={@state == "failed"} class="lui-sr-only">{Shared.translate("Failed")}</span>
    <span :if={@step[:detail]} class="lui-agent-step-detail">{@step[:detail]}</span>
    <span :if={@step[:added] || @step[:removed]} class="lui-agent-step-lines">
      <ins>+{@step[:added] || 0}</ins> <del>−{@step[:removed] || 0}</del>
    </span>
    """
  end
end
