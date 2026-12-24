defmodule LanternUI.Agent.ApprovalCard do
  @moduledoc """
  `approval_card/1` holds the questions an agent has before it goes on, one at a time.
  `choices/1` is a list of answers to pick from.
  """
  use Phoenix.Component

  import LanternUI.Agent.Text, only: [pill: 1]
  import LanternUI.Components.Button
  import LanternUI.Components.Icon

  alias LanternUI.Agent.Parts
  alias LanternUI.Class
  alias LanternUI.Shared
  alias Phoenix.LiveView.JS

  @doc """
  A card with a page for each question. A page holds any control.

      <.approval_card id="launch" label="Before the launch" on_submit="answer">
        <:page id="flavors" title="How many flavors should we launch?">
          <.choices name="flavors" options={["Three", "Five", "Just one"]} other="Something else…" />
        </:page>
        <:page id="market" title="Which market do we enter first?">
          <.input name="market" aria-label="Market" />
        </:page>
      </.approval_card>

  The answers go to `on_submit` together, as params with the names of the fields. A page that
  was skipped sends nothing, or an empty text. Nothing is sent before the person presses Send.
  Afterwards say so with `done`, and the card gives way to that line. `undo` is a
  button to take the answers back, which sends `"action"` as `"undo"`. The card is then as it was,
  with what the person typed. Give it only while your server can.

  All pages stay in the document, so what was typed on one is still there after a look at
  another. The person turns the pages and not the server: when a question arrives or is
  gone, the card stays on the page with the same `id`.

  "Skip" goes on to the next question without an answer. On the last page it does what
  `on_dismiss` does, so without `on_dismiss` there is none.

  Leave `on_submit` out when each page has a form or buttons of its own. Take the page of an
  answered question away, and the next one moves up:

      <.approval_card id="waiting" label="Waiting for you">
        <:page :for={run <- @runs} id={run.id} title={run.question}>
          <.button phx-click="approve" phx-value-id={run.id}>Approve</.button>
        </:page>
      </.approval_card>
  """
  attr(:id, :string,
    required: true,
    doc: "Element id. What was typed survives a reconnect only when it stays the same."
  )

  attr(:label, :string, required: true, doc: "What the questions are about, for screen readers.")

  attr(:on_submit, :any,
    default: nil,
    doc: "Event or `JS` command that gets the answers. Makes the card a form."
  )

  attr(:submit_label, :string,
    default: nil,
    doc: "Text of the button on the last page. `Send` without it."
  )

  attr(:on_dismiss, :any,
    default: nil,
    doc: "Event or `JS` command that closes the card without sending. No button without it."
  )

  attr(:done, :string,
    default: nil,
    doc: "Says that the answers arrived, such as `Answers sent`. The questions are gone then."
  )

  attr(:undo, :string,
    default: nil,
    doc: "Text of a button after `done` that takes the answers back, if you can."
  )

  attr(:focus_next, :string,
    default: nil,
    doc: "Id of what gets the focus when the card goes away while the focus is in it."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")

  attr(:rest, :global,
    include: ~w(action),
    doc: "HTML and `phx-*` attributes. With `action` the form also works without JavaScript."
  )

  slot :page, doc: "One question. Its content is the way to answer." do
    attr(:id, :any, required: true, doc: "Says which question it is, also when the list changes.")
    attr(:title, :string, doc: "The question.")
  end

  def approval_card(assigns) do
    assigns =
      assigns
      |> assign(:form?, !!(assigns.on_submit || assigns.rest[:action]))
      |> assign(:count, length(assigns.page))
      |> then(&assign(&1, :undoable?, !!(&1.done && &1.undo && &1.form?)))
      |> assign(
        :class,
        Class.merge(["lui-agent-approval", !assigns.done && "lui-agent-card", assigns.class])
      )

    ~H"""
    <.form
      :if={@form?}
      for={%{}}
      id={@id}
      class={@class}
      aria-label={@label}
      data-last={@count < 2}
      phx-hook="LanternAgentApproval"
      phx-submit={@on_submit}
      method="post"
      tabindex="-1"
      data-focus-next={@focus_next}
      {@rest}
    >
      {card(assigns)}
    </.form>
    <div
      :if={!@form?}
      id={@id}
      class={@class}
      role="group"
      aria-label={@label}
      data-last={@count < 2}
      phx-hook="LanternAgentApproval"
      tabindex="-1"
      data-focus-next={@focus_next}
      {@rest}
    >
      {card(assigns)}
    </div>
    """
  end

  defp card(assigns) do
    ~H"""
    <p role="status" class="lui-agent-approval-done">
      <.pill :if={@done} color="success" class="lui-agent-done"><.icon name="check" />{@done}</.pill>
    </p>
    <Parts.undo :if={@undoable?} id={"#{@id}-undo"} label={@undo} />
    <.button
      :if={@on_dismiss && !@done}
      type="button"
      size="icon-sm"
      variant="ghost"
      class="lui-agent-approval-dismiss"
      aria-label={Shared.translate("Dismiss")}
      phx-click={@on_dismiss}
    >
      <.icon name="x-mark" />
    </.button>
    <%!-- What was typed waits here for Undo. Switched off, so that Undo does not send it. --%>
    <fieldset
      :if={!@done || @undoable?}
      class="lui-agent-approval-pages"
      role="presentation"
      disabled={@undoable?}
      hidden={@undoable?}
    >
      <section
        :for={{page, i} <- Enum.with_index(@page)}
        id={"#{@id}-page-#{page.id}"}
        aria-labelledby={page[:title] && "#{@id}-h3-#{page.id}"}
        tabindex="-1"
        hidden={i > 0}
        phx-mounted={JS.ignore_attributes(["hidden", "data-leaving"])}
      >
        <h3 :if={page[:title]} id={"#{@id}-h3-#{page.id}"}>{page.title}</h3>
        {render_slot(page)}
      </section>
    </fieldset>
    <div
      :if={(!@done || @undoable?) && @count > 0 && (@form? || @count > 1)}
      class="lui-agent-approval-foot"
      hidden={@undoable?}
    >
      <div :if={@count > 1} class="lui-agent-approval-pager">
        <button
          type="button"
          data-step="back"
          aria-label={Shared.translate("Previous question")}
          disabled
        >
          <.icon name="chevron-up" />
        </button>
        <span
          id={"#{@id}-count"}
          class="lui-agent-approval-count"
          aria-hidden="true"
          phx-update="ignore"
        >1/{@count}</span>
        <button type="button" data-step="on" aria-label={Shared.translate("Next question")}>
          <.icon name="chevron-down" />
        </button>
        <span
          id={"#{@id}-status"}
          class="lui-sr-only"
          role="status"
          data-text={Shared.translate("%{page} of %{total}")}
          phx-update="ignore"
        />
      </div>
      <.button
        :if={@count > 1}
        type="button"
        size="sm"
        variant="surface"
        class="lui-agent-btn lui-agent-approval-skip"
        data-step="skip"
      >
        {Shared.translate("Skip")}
      </.button>
      <.button
        :if={@form? && @count > 1}
        type="button"
        size="sm"
        variant="solid"
        class="lui-agent-btn lui-agent-go lui-agent-approval-next"
        data-step="next"
      >
        {Shared.translate("Continue")}
      </.button>
      <.button
        :if={@form?}
        type="submit"
        size="sm"
        variant="solid"
        class="lui-agent-btn lui-agent-go lui-agent-approval-send"
      >
        {@submit_label || Shared.translate("Send")}
      </.button>
    </div>
    """
  end

  @doc """
  Answers to pick from, in a form of your own or on a page of `approval_card/1`.

      <.choices name="market" label="Market" options={["Food trucks", "Grocery freezers"]} />

  An option is a text, a `{label, value}` pair, or a map that adds a `description`.
  `recommended` marks the one the agent would take. It is not picked for the person:

      <.choices
        name="plan"
        options={[
          %{label: "Merge now", value: "merge", description: "Ships today"},
          %{label: "Wait for review", value: "wait"}
        ]}
        recommended="merge"
        other="Something else…"
      />

  The answer to `other` has a name of its own: `plan_other` here. With `multiple` the
  params hold a list, and nothing at all when nothing is picked.
  """
  attr(:id, :string, default: nil, doc: "Element id. Generated without it.")
  attr(:name, :string, required: true, doc: "Name of the answer in the params.")
  attr(:options, :list, required: true, doc: "What there is to pick from.")
  attr(:value, :any, default: nil, doc: "What is picked: a value, or a list with `multiple`.")
  attr(:multiple, :boolean, default: false, doc: "More than one can be picked.")
  attr(:min, :integer, default: nil, doc: "With `multiple`: how many to pick at least.")
  attr(:max, :integer, default: nil, doc: "With `multiple`: how many to pick at most.")
  attr(:recommended, :any, default: nil, doc: "The value the agent recommends.")

  attr(:other, :string,
    default: nil,
    doc: "Placeholder of a field for an answer that is not in the list. No field without it."
  )

  attr(:label, :string,
    default: nil,
    doc: "Names the list for screen readers. The title of a page around it is enough."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, include: ~w(disabled), doc: "HTML and `phx-*` attributes.")

  def choices(assigns) do
    assigns =
      assigns
      |> Shared.put_id(assigns.id, "choices")
      |> assign(:hint, assigns.multiple && hint(assigns.min || 0, assigns.max))
      |> assign(:picked, assigns.value |> List.wrap() |> Enum.map(&to_string/1))

    ~H"""
    <fieldset
      id={@id}
      class={Class.merge(["lui-agent-choices", @class])}
      aria-label={@label}
      phx-hook="LanternAgentChoices"
      data-min={@min}
      data-max={@max}
      {@rest}
    >
      <Parts.glide id={"#{@id}-rows"}>
        <label :for={option <- Enum.map(@options, &option/1)} class="lui-agent-choice" data-glide-row>
          <input
            type={if @multiple, do: "checkbox", else: "radio"}
            name={if @multiple, do: "#{@name}[]", else: @name}
            value={option.value}
            checked={to_string(option.value) in @picked}
          />
          <span>
            {option.label}
            <.pill
              :if={@recommended != nil && to_string(option.value) == to_string(@recommended)}
              color="accent"
            >
              {Shared.translate("Recommended")}
            </.pill>
            <small :if={option[:description]}>{option.description}</small>
          </span>
        </label>
        <label :if={@other} class="lui-agent-choice" data-glide-row>
          <input type="text" name={other(@name)} placeholder={@other} aria-label={@other} />
        </label>
      </Parts.glide>
      <p :if={@hint} class="lui-agent-choices-hint">{@hint}</p>
    </fieldset>
    """
  end

  defp hint(min, nil) when min < 2, do: nil
  defp hint(min, nil), do: Shared.translate("Pick at least %{min}", min: min)
  defp hint(n, n), do: Shared.translate("Pick %{count}", count: n)
  defp hint(min, max) when min < 1, do: Shared.translate("Pick up to %{max}", max: max)
  defp hint(min, max), do: Shared.translate("Pick %{min} to %{max}", min: min, max: max)

  defp option({label, value}), do: %{label: label, value: value}
  defp option(%{} = option), do: option
  defp option(text), do: %{label: text, value: text}

  # `order[plan]` becomes `order[plan_other]`.
  defp other(name), do: String.replace(name, ~r/(\]?)$/, "_other\\1", global: false)
end
