defmodule LanternUI.Agent.AgentScreen do
  @moduledoc """
  `agent_screen/1` shows the screen an agent works on: a small card that opens to a large view.
  """
  use Phoenix.Component

  import LanternUI.Components.Icon

  alias LanternUI.Agent.Parts
  alias LanternUI.Class
  alias LanternUI.Components.Button
  alias LanternUI.Shared
  alias Phoenix.LiveView.JS

  @doc ~S"""
  The picture or the video goes in the block. The large view shows the same element, so a stream
  goes on when the person opens or closes it.

      <.agent_screen id="screen" name="Scoop Ops">
        <video src={@stream_url} autoplay muted loop playsinline></video>
      </.agent_screen>

  `actions` are the buttons at the top of the large view. While something is recorded, a red
  clock runs there and on the card:

      <.agent_screen
        id="screen"
        name="Scoop Ops"
        connecting={!@frame}
        recording_since={@recording_since}
      >
        <img :if={@frame} src={@frame} alt="" />
        <:actions>
          <.button :if={!@recording_since} size="sm" class="lui-agent-btn" phx-click="record">
            Teach a task
          </.button>
          <.button
            :if={@recording_since}
            size="sm"
            variant="solid"
            color="danger"
            class="lui-agent-btn"
            phx-click="stop"
          >
            End
          </.button>
        </:actions>
      </.agent_screen>
  """
  attr(:id, :string, default: nil, doc: "Element id. One is generated without it.")
  attr(:name, :string, required: true, doc: "Whose screen it is.")

  attr(:connecting, :boolean,
    default: false,
    doc: "Black with a spinner, until there is something to see."
  )

  attr(:cursor, :any,
    default: nil,
    doc: "Where the agent's pointer is, as `{x, y}` in percent. It glides to a new place."
  )

  attr(:recording_since, DateTime,
    default: nil,
    doc: "Shows that the screen is recorded, and for how long. In UTC."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")
  slot(:inner_block, doc: "An `img`, a `video` or a `canvas`.")
  slot(:actions, doc: "Buttons at the top of the large view.")

  def agent_screen(assigns) do
    assigns = Shared.put_id(assigns, assigns.id, "agent-screen")

    ~H"""
    <div id={@id} class={Class.merge(["lui-agent-screen", @class])} {@rest}>
      <div class="lui-agent-screen-frame">
        <%!-- Always there, and in the page until it opens: moving a video would stop it. --%>
        <dialog
          id={"#{@id}-view"}
          role="group"
          aria-label={Shared.translate("%{name}'s screen", name: @name)}
          phx-hook="LanternAgentScreen"
          phx-mounted={JS.ignore_attributes(["open", "role"])}
        >
          <div class="lui-agent-screen-bar">
            <strong>{@name}</strong>
            <%!-- Always there, so that the buttons after it keep the focus when a recording starts. --%>
            <span class={@recording_since && "lui-agent-screen-rec"}>
              <Parts.elapsed
                id={"#{@id}-timer"}
                started_at={@recording_since}
                format="recording"
              />
            </span>
            <div class="lui-agent-screen-actions">{render_slot(@actions)}</div>
            <Button.button
              type="button"
              size="icon-sm"
              variant="ghost"
              aria-label={Shared.translate("Collapse")}
              data-part="close"
            >
              <.icon name="arrows-pointing-in" />
            </Button.button>
          </div>
          <div class="lui-agent-screen-media">
            {render_slot(@inner_block)}
            <span
              :if={@cursor && !@connecting}
              class="lui-agent-screen-cursor"
              style={"left: #{elem(@cursor, 0)}%; top: #{elem(@cursor, 1)}%"}
            ></span>
            <div :if={@connecting} class="lui-agent-screen-wait" aria-hidden="true">
              {Shared.translate("Connecting to agent's screen")}
            </div>
          </div>
          <span class="lui-sr-only" role="status">{cond do
            @connecting -> Shared.translate("Connecting to agent's screen")
            @recording_since -> Shared.translate("Recording")
            true -> nil
          end}</span>
          <button
            :if={!@connecting}
            type="button"
            class="lui-agent-screen-open"
            aria-label={Shared.translate("Open %{name}'s screen", name: @name)}
            data-part="open"
          ><span><.icon name="arrows-pointing-out" />{Shared.translate("Open")}</span></button>
        </dialog>
      </div>
      <p class="lui-agent-screen-name">{Shared.translate("%{name}'s screen", name: @name)}</p>
    </div>
    """
  end
end
