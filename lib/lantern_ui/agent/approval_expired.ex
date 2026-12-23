defmodule LanternUI.Agent.ApprovalExpired do
  @moduledoc """
  `approval_expired/1` asks for one approval, and stays honest when nobody answers: it says
  what became of the request and offers one way on.
  """
  use Phoenix.Component

  import LanternUI.Agent.Text, only: [shimmer: 1]
  import LanternUI.Components.Button
  import LanternUI.Components.Icon

  alias LanternUI.Agent.Parts
  alias LanternUI.Class
  alias LanternUI.Shared

  @states ~w(waiting sending expired timed_out failed approved declined)
  @labels %{
    "expired" => "Expired",
    "timed_out" => "Timed out",
    "failed" => "Failed",
    "approved" => "Approved",
    "declined" => "Declined"
  }
  @retry %{"expired" => "Ask again", "timed_out" => "Resume", "failed" => "Retry"}

  @doc """
  Your LiveView decides the state. The card only draws the countdown to `expires_at`, and it
  stands still at zero until the state changes.

      <.approval_expired
        id="restock"
        state={@order.state}
        title="Send the restock order to Polar Freezer Co.?"
        reason="Pistachio is down to 2 tubs."
        expires_at={@order.expires_at}
        on_submit="restock"
      >
        <:icon><.icon name="inbox" /></:icon>
        12 tubs pistachio, 8 salted caramel
      </.approval_expired>

  Every button sends `on_submit` with its own `answer`:

      def handle_event("restock", %{"answer" => "approve"}, socket)

  `approve` and `decline` come while it waits, `retry` when it lapsed and `undo` afterwards.
  While the focus is in the card, Enter approves too, and the button shows it.

  `reason` and `note` go with the state. While it waits, `reason` is why the agent asks;
  later it is what went wrong. `note` is the small line at the foot, and all that is left
  once it is approved or declined:

      <.approval_expired
        id="lapsed"
        state="expired"
        title="Send the restock order?"
        reason="Nobody answered in time"
        note="Asked at 2:41 PM"
        on_submit="restock"
      />
      <.approval_expired
        id="sent"
        state="approved"
        title="Send the restock order?"
        note="Approved the restock order."
        undo="Undo"
        on_submit="restock"
      />
  """
  attr(:id, :string, required: true, doc: "Element id.")
  attr(:title, :string, required: true, doc: "What is asked.")

  attr(:state, :string,
    default: "waiting",
    values: @states,
    doc: "What became of the request. Screen readers hear it when it changes."
  )

  attr(:reason, :string,
    default: nil,
    doc: "The strip above the card. It is left out without it."
  )

  attr(:note, :string, default: nil, doc: "The line at the foot, or all of it when it is over.")

  attr(:expires_at, DateTime,
    default: nil,
    doc: "Counts down in minutes and seconds. Say a deadline that is hours away in `note`."
  )

  attr(:on_submit, :any, default: nil, doc: "Event or `JS` command that gets the `answer`.")
  attr(:approve, :string, default: nil, doc: "Text of the main button. `Approve` without it.")

  attr(:decline, :string,
    default: nil,
    doc: "Text of the button beside it. `Decline` without it."
  )

  attr(:retry, :string,
    default: nil,
    doc: "Text of the button once it lapsed. `Ask again`, `Resume` or `Retry` without it."
  )

  attr(:undo, :string, default: nil, doc: "Text of a button to take the answer back, if you can.")

  attr(:focus_next, :string,
    default: nil,
    doc: "Id of what gets the focus when the card goes away while the focus is in it."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")

  attr(:rest, :global,
    include: ~w(action),
    doc: "HTML and `phx-*` attributes. With `action` the form also works without JavaScript."
  )

  slot(:icon, doc: "A small picture of what it is about.")
  slot(:inner_block, doc: "Details in one or two lines.")

  def approval_expired(assigns) do
    state = assigns.state || "waiting"

    assigns =
      assigns
      |> assign(:state, state)
      |> assign(:lapsed?, state in Map.keys(@retry))
      |> assign(:over?, state in ~w(approved declined))
      |> assign(:label, @labels[state] && Shared.translate(@labels[state]))
      |> assign(:again, @retry[state] && Shared.translate(@retry[state]))

    ~H"""
    <.form
      for={%{}}
      id={@id}
      class={Class.merge(["lui-agent-expired", @class])}
      data-state={@state}
      aria-label={@title}
      phx-submit={@on_submit}
      phx-hook="LanternAgentExpired"
      method="post"
      tabindex="-1"
      data-focus-next={@focus_next}
      {@rest}
    >
      <p class="lui-sr-only" role="status">
        <%!-- The time that was left when it was asked. Said once, and not again with every patch. --%>
        <span
          :if={@state == "waiting"}
          id={"#{@id}-news-#{@expires_at && DateTime.to_unix(@expires_at)}"}
          phx-update="ignore"
        >{waiting(@expires_at)}</span>
        {if @state != "waiting", do: news(assigns)}
      </p>
      <div class="lui-agent-reveal" data-open="true">
        <div>
          <div :if={@over?} id={"#{@id}-over"} class="lui-agent-expired-over">
            <span class="lui-agent-expired-mark" aria-hidden="true">
              <.icon name={if @state == "approved", do: "check", else: "x-mark"} />
            </span>
            <span>{@note || @label}</span>
            <button :if={@undo} type="submit" name="answer" value="undo">{@undo}</button>
          </div>
          <div :if={!@over?} id={"#{@id}-open"}>
            <div :if={@reason} class="lui-agent-expired-strip">
              <p id={"#{@id}-why-#{if @lapsed?, do: @state}"}>
                <b>{@label || Shared.translate("Why")}</b> · {@reason}
              </p>
            </div>
            <div class="lui-agent-card">
              <div class="lui-agent-expired-body">
                <span :if={@icon != []} class="lui-agent-expired-icon" aria-hidden="true">{render_slot(
                  @icon
                )}</span>
                <div>
                  <h3>{@title}</h3>
                  <p :if={@inner_block != []}>{render_slot(@inner_block)}</p>
                </div>
              </div>
              {foot(assigns)}
            </div>
          </div>
        </div>
      </div>
    </.form>
    """
  end

  defp foot(assigns) do
    ~H"""
    <div class="lui-agent-expired-foot">
      <div id={"#{@id}-note-#{@lapsed?}"}>
        <.shimmer :if={@state == "sending"}>{@note || Shared.translate("Sending…")}</.shimmer>
        <%!-- A new time is a new element. Until then no patch moves the clock. --%>
        <span
          :if={@state == "waiting" && @expires_at}
          id={"#{@id}-until-#{DateTime.to_unix(@expires_at)}"}
          class="lui-agent-expired-clock"
          style={"--left: #{left(@expires_at)}ms"}
          phx-update="ignore"
        >
          <.icon name="clock" /> {Shared.translate("Expires in")}
          <Parts.timer
            id={"#{@id}-timer-#{DateTime.to_unix(@expires_at)}"}
            ms={left(@expires_at)}
            format="clock"
            down
          />
        </span>
        <span :if={@note && (@lapsed? || (@state == "waiting" && !@expires_at))}>{@note}</span>
      </div>
      <div id={"#{@id}-actions-#{@lapsed?}"}>
        <.button
          :if={@lapsed?}
          type="submit"
          name="answer"
          value="retry"
          size="sm"
          class="lui-agent-btn"
        >
          {@retry || @again}
        </.button>
        <.button
          :if={!@lapsed?}
          type="submit"
          name="answer"
          value="decline"
          size="sm"
          variant="ghost"
          class="lui-agent-btn"
          disabled={@state == "sending"}
        >
          {@decline || Shared.translate("Decline")}
        </.button>
        <.button
          :if={!@lapsed?}
          type="submit"
          name="answer"
          value="approve"
          size="sm"
          variant="solid"
          kbd={@state == "waiting" && "⏎"}
          aria-keyshortcuts={@state == "waiting" && "Enter"}
          class="lui-agent-btn"
          disabled={@state == "sending"}
        >
          {@approve || Shared.translate("Approve")}
        </.button>
      </div>
    </div>
    """
  end

  # What a screen reader hears. The clock itself stays silent.
  defp waiting(nil), do: Shared.translate("Waiting for an answer.")

  defp waiting(at) do
    seconds = div(left(at), 1000)

    if seconds < 90,
      do:
        Shared.translate(
          {"Waiting for an answer. Expires in %{count} second.",
           "Waiting for an answer. Expires in %{count} seconds."},
          count: seconds
        ),
      else:
        Shared.translate(
          {"Waiting for an answer. Expires in %{count} minute.",
           "Waiting for an answer. Expires in %{count} minutes."},
          count: round(seconds / 60)
        )
  end

  defp news(%{state: "sending"} = assigns), do: assigns.note || Shared.translate("Sending…")
  defp news(%{over?: true} = assigns), do: assigns.note || assigns.label
  defp news(assigns), do: Enum.join([assigns.label | List.wrap(assigns.reason)], ". ")

  defp left(at), do: max(DateTime.diff(at, DateTime.utc_now(), :millisecond), 0)
end
