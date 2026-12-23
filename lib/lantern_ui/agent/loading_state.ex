defmodule LanternUI.Agent.LoadingState do
  @moduledoc """
  `loading_state/1` shows that an agent is working: a grid of nine cells in motion, what it
  is doing, and for how long.
  """
  use Phoenix.Component

  import LanternUI.Agent.Text, only: [shimmer: 1]

  alias LanternUI.Agent.Parts
  alias LanternUI.Class
  alias LanternUI.Shared

  @variants ~w(drive dots orbit)

  # When each cell lights up, row by row, in ms. `nil` stays dark.
  @chevron [90, 180, 270, 0, 90, 180, 90, 180, 270]
  @lap [0, 110, 220, 770, nil, 330, 660, 550, 440]

  @doc """
  Render it while the work goes on, and remove it when the result is there.

      <.loading_state :if={@busy} label="Reading 12 files" started_at={@started_at} />

  The clock runs in the browser and is still right after a reload. Without `started_at` it
  starts when the component appears. Screen readers hear the label and not the clock.

  `code` is the command or the file it works on. When you have not heard from it for a while, say
  so with `state="quiet"`: nothing moves then, because nobody knows whether it still works.

      <.loading_state
        label={if @quiet?, do: "No word from the agent", else: "Running the tests"}
        state={if @quiet?, do: "quiet", else: "working"}
        code="mix test"
        started_at={@started_at}
      >
        <:trailing>Heard from <.relative_time datetime={@heard_at} format="elapsed" /> ago</:trailing>
      </.loading_state>

  Something to look at during a long wait goes in the block. It appears in a small 16:9 card,
  and the card shows the grid until a picture or a video has loaded:

      <.loading_state label="Rendering your video" started_at={@started_at}>
        <video src={~p"/videos/preview.mp4"} autoplay muted loop playsinline></video>
      </.loading_state>
  """
  attr(:id, :string, default: nil, doc: "Element id. One is generated without it.")

  attr(:label, :string,
    default: nil,
    doc: "What it is doing. Screen readers hear it when it changes. `Working` without it."
  )

  attr(:variant, :string,
    default: "drive",
    values: @variants,
    doc: "`drive` sweeps to the right, `dots` does it with round cells, `orbit` runs in circles."
  )

  attr(:state, :string,
    default: "working",
    values: ~w(working quiet),
    doc: "`quiet` stands still in the color of a warning, without the clock and `code`."
  )

  attr(:code, :string, default: nil, doc: "The command or file, in monospace under the line.")
  attr(:started_at, DateTime, default: nil, doc: "When the work started, in UTC.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")
  slot(:trailing, doc: "At the end of the line, such as when you last heard from it.")
  slot(:inner_block, doc: "A picture or a video to look at meanwhile.")

  def loading_state(assigns) do
    assigns =
      assigns
      |> Shared.put_id(assigns.id, "loading-state")
      |> assign(:quiet?, assigns.state == "quiet")

    ~H"""
    <div
      id={@id}
      class={Class.merge(["lui-agent-loading", @class])}
      data-state={@quiet? && "quiet"}
      {@rest}
    >
      <div class="lui-agent-loading-line">
        <.cells :if={!@quiet?} variant={@variant || "drive"} />
        <span role="status">
          <.shimmer :if={!@quiet?}>{@label || Shared.translate("Working")}</.shimmer>
          <span :if={@quiet?}>{@label || Shared.translate("No answer")}</span>
        </span>
        <Parts.timer :if={!@quiet?} id={"#{@id}-timer"} ms={Parts.since(@started_at)} />
        <span :if={@trailing != []} class="lui-agent-loading-end">{render_slot(@trailing)}</span>
      </div>
      <code :if={@code && !@quiet?} title={@code}>{@code}</code>
      <div :if={@inner_block != []} class="lui-agent-loading-media">
        <.cells variant="drive" />
        {render_slot(@inner_block)}
      </div>
    </div>
    """
  end

  attr(:variant, :string, required: true)

  defp cells(assigns) do
    assigns = assign(assigns, :delays, if(assigns.variant == "orbit", do: @lap, else: @chevron))

    ~H"""
    <span class="lui-agent-cells" data-variant={@variant} aria-hidden="true">
      <i :for={delay <- @delays} style={delay && "animation-delay: #{delay}ms"}></i>
    </span>
    """
  end
end
