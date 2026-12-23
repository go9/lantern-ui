defmodule LanternUI.Agent.AgentAsk do
  @moduledoc """
  `agent_ask/1` is one question from an agent, with the control its answer needs.
  `agent_asks/1` stacks several: one in front, the rest waiting behind it.
  """
  use Phoenix.Component

  import LanternUI.Agent.ApprovalCard, only: [choices: 1]
  import LanternUI.Agent.Text, only: [pill: 1, shimmer: 1]
  import LanternUI.Components.Button
  import LanternUI.Components.Form, only: [error: 1, input: 1]
  import LanternUI.Components.Icon

  alias LanternUI.Class
  alias LanternUI.Shared
  alias Phoenix.LiveView.JS

  @types ~w(approve yes_no choice choices text secret file)
  @yes %{"approve" => {"approve", "Approve"}, "yes_no" => {"yes", "Yes"}}
  @no %{"approve" => {"decline", "Decline"}, "yes_no" => {"no", "No"}}

  @doc """
  A form with one question. The `type` says how it is answered, and what the params hold:

  | `type` | Params |
  |---|---|
  | `approve` | `"answer"` is `"approve"` or `"decline"` |
  | `yes_no` | `"answer"` is `"yes"` or `"no"` |
  | `choice` | `"answer"` is a value of `options`, or `"answer_other"` is a text |
  | `choices` | `"answer"` is a list of values. `"answer_other"` too |
  | `text` | `"answer"` is a text |
  | `secret` | `"password"` is the secret. Phoenix keeps that name out of the logs |
  | `file` | the file is in your `upload` |

  The text inside is the reason. `evidence` shows what made the agent ask:

      <.agent_ask
        id={"ask-\#{@ask.id}"}
        title="Let Scoop Ops read your design files"
        submit="Connect"
        decline="Not now"
        state={@ask.state}
        note={@ask.note}
        on_submit={JS.push("answer", value: %{id: @ask.id})}
      >
        Your team shared 38 links this month. Scoop Ops can't open any of them yet.
        <:evidence title="# design" detail="this month">
          <p>design/pistachio-tub</p>
        </:evidence>
        <:summary>38 links, 6 files</:summary>
      </.agent_ask>

  With `state="working"` the buttons give way to the `note`, and with `state="done"` the
  `note` turns green and the fields are gone.

  `dismiss` and `discuss` add buttons that put the question off. They send `"action"` with
  `"dismiss"` or `"discuss"`, and the answer so far, which does not count:

      <.agent_ask
        id="plan"
        type="choice"
        title="How should this ship?"
        options={[{"Merge now", "merge"}, {"Wait for review", "wait"}]}
        recommended="merge"
        other="Something else…"
        dismiss="Dismiss"
        discuss="Discuss"
        error={@error}
        on_submit="answer"
      />

  Reasons why LiveView refuses a file stand beside its name.

  A secret goes to the server once. No attribute takes one, so none can come back to the
  page. A `file` needs an upload of your LiveView, and `phx-change`:

      <.agent_ask
        id="menu"
        type="file"
        title="Send me the summer menu"
        upload={@uploads.menu}
        phx-change="validate"
        on_submit="answer"
      />
  """
  attr(:id, :string,
    required: true,
    doc: "Element id. What was typed survives a reconnect only when it stays the same."
  )

  attr(:title, :string, required: true, doc: "The question.")
  attr(:type, :string, default: "approve", values: @types, doc: "How it is answered.")
  attr(:options, :list, default: [], doc: "What to pick from, as in `choices/1`.")
  attr(:recommended, :any, default: nil, doc: "The value of the option the agent recommends.")
  attr(:other, :string, default: nil, doc: "Placeholder of a field for an answer of one's own.")
  attr(:placeholder, :string, default: nil, doc: "Hint in the field of `text` and `secret`.")

  attr(:upload, Phoenix.LiveView.UploadConfig,
    default: nil,
    doc: "For `file`: `@uploads.name`. Without it the form posts the file to `action`."
  )

  attr(:error, :string, default: nil, doc: "What is wrong with the answer.")

  attr(:state, :string,
    default: "waiting",
    values: ~w(waiting working done),
    doc: "`working` while your server acts on the answer."
  )

  attr(:note, :string,
    default: nil,
    doc: "What goes on or what was done. Screen readers hear it."
  )

  attr(:submit, :string, default: nil, doc: "Text of the main button.")

  attr(:decline, :string,
    default: nil,
    doc: "Text of the other button of `approve` and `yes_no`."
  )

  attr(:dismiss, :string, default: nil, doc: "Text of a button that puts the question away.")
  attr(:discuss, :string, default: nil, doc: "Text of a button that answers by talking first.")
  attr(:on_submit, :any, default: nil, doc: "Event or `JS` command that gets the answer.")

  attr(:focus_next, :string,
    default: nil,
    doc: "Id of what gets the focus when the question goes away while the focus is in it."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")

  attr(:rest, :global,
    include: ~w(action),
    doc: "HTML and `phx-*` attributes. With `action` the form also works without JavaScript."
  )

  slot(:inner_block, doc: "The reason, in a sentence or two.")

  slot :evidence, doc: "What made the agent ask, as lines on a small sheet at the side." do
    attr(:title, :string, doc: "Where it was seen.")
    attr(:detail, :string, doc: "When, in grey after the title.")
  end

  slot(:summary, doc: "The evidence in two words, below the sheet.")

  def agent_ask(assigns) do
    type = assigns.type || "approve"
    {yes, submit} = @yes[type] || {nil, "Send"}
    {no, decline} = @no[type] || {nil, nil}

    assigns =
      assigns
      |> assign(type: type, state: assigns.state || "waiting", yes: yes, no: no)
      |> assign(submit: assigns.submit || Shared.translate(submit))
      |> assign(decline: assigns.decline || (decline && Shared.translate(decline)))

    ~H"""
    <.form
      for={%{}}
      id={@id}
      class={Class.merge(["lui-agent-ask lui-agent-card", @class])}
      aria-labelledby={"#{@id}-title"}
      multipart={@type == "file"}
      phx-hook="LanternAgentAsk"
      phx-submit={@on_submit}
      method="post"
      autocomplete={@type == "secret" && "off"}
      tabindex="-1"
      data-focus-next={@focus_next}
      {@rest}
    >
      <div class="lui-agent-ask-main">
        <div>
          <h3 id={"#{@id}-title"}>{@title}</h3>
          <p :if={@inner_block != []}>{render_slot(@inner_block)}</p>
        </div>
        <div :if={!@yes && @state != "done"} class="lui-agent-ask-answer">{answer(assigns)}</div>
        <.error :if={@error} id={"#{@id}-error"} role="alert">{@error}</.error>
        <div class="lui-agent-ask-foot">
          <p role="status">
            <span :if={@state == "working"} class="lui-agent-ask-working">
              <.shimmer>{@note || Shared.translate("Working…")}</.shimmer>
            </span>
            <.pill :if={@state == "done"} color="success" class="lui-agent-done">
              <.icon name="check" />{@note || Shared.translate("Done")}
            </.pill>
          </p>
          {if @state == "waiting", do: actions(assigns)}
        </div>
      </div>
      <div :if={@evidence != [] || @summary != []} class="lui-agent-ask-evidence">
        <div :for={sheet <- @evidence} class="lui-agent-ask-sheet">
          <p :if={sheet[:title]}>{sheet.title} <span :if={sheet[:detail]}>· {sheet.detail}</span></p>
          {render_slot(sheet)}
        </div>
        <p :if={@summary != []} class="lui-agent-ask-summary">{render_slot(@summary)}</p>
      </div>
    </.form>
    """
  end

  defp answer(%{type: type} = assigns) when type in ~w(choice choices) do
    ~H"""
    <.choices
      id={"#{@id}-choices"}
      name="answer"
      label={@title}
      options={@options || []}
      multiple={@type == "choices"}
      recommended={@recommended}
      other={@other}
      disabled={@state == "working"}
    />
    """
  end

  defp answer(%{type: "file"} = assigns) do
    assigns = assign(assigns, :refused, (assigns.upload && refused(assigns.upload)) || [])

    ~H"""
    <.live_file_input
      :if={@upload}
      upload={@upload}
      aria-invalid={@refused != [] && "true"}
      disabled={@state == "working"}
      aria-labelledby={"#{@id}-title"}
      aria-describedby={@error && "#{@id}-error"}
    />
    <p :for={entry <- (@upload && @upload.entries) || []}>{entry.client_name}</p>
    <p :if={@refused != []} role="alert"><span>{Enum.join(@refused, " ")}</span></p>
    <input
      :if={!@upload}
      type="file"
      name="answer"
      disabled={@state == "working"}
      aria-labelledby={"#{@id}-title"}
      aria-describedby={@error && "#{@id}-error"}
    />
    """
  end

  defp answer(assigns) do
    ~H"""
    <.input
      id={"#{@id}-answer"}
      type={if @type == "secret", do: "password", else: "text"}
      name={if @type == "secret", do: "password", else: "answer"}
      placeholder={@placeholder}
      disabled={@state == "working"}
      autocomplete="off"
      aria-labelledby={"#{@id}-title"}
      aria-invalid={@error && "true"}
      aria-describedby={@error && "#{@id}-error"}
    />
    """
  end

  defp refused(upload) do
    for {_ref, reason} <- upload.errors, uniq: true do
      case reason do
        :too_large -> Shared.translate("Too large.")
        :not_accepted -> Shared.translate("Not a type of file that is asked for.")
        :too_many_files -> Shared.translate("Too many files.")
        _ -> Shared.translate("The file could not be sent.")
      end
    end
  end

  defp actions(assigns) do
    ~H"""
    <.button
      type="submit"
      name={@yes && "answer"}
      value={@yes}
      size="sm"
      variant="solid"
      class="lui-agent-btn lui-agent-go"
    >
      {@submit}
    </.button>
    <.button
      :if={@no}
      type="submit"
      name="answer"
      value={@no}
      size="sm"
      variant="ghost"
      class="lui-agent-btn"
    >
      {@decline}
    </.button>
    <.button
      :for={{action, text} <- [{"discuss", @discuss}, {"dismiss", @dismiss}]}
      :if={text}
      type="submit"
      name="action"
      value={action}
      size="sm"
      variant="ghost"
      class="lui-agent-btn"
      formnovalidate
    >
      {text}
    </.button>
    <%!-- Only shown inside agent_asks. --%>
    <button
      type="button"
      class="lui-agent-asks-fold"
      aria-label={Shared.translate("Put the questions away")}
      data-fold
    >
      <.icon name="chevron-down" />
    </button>
    """
  end

  @doc """
  Several questions in one place. The first is in front, and the others look out behind it.

      <.agent_asks id="asks" label="suggestions">
        <:ask :for={ask <- @asks} id={ask.id} title={ask.title} icon="folder">
          <.agent_ask id={"ask-\#{ask.id}"} title={ask.title} on_submit="answer" />
        </:ask>
        <:empty>No more suggestions for now</:empty>
      </.agent_asks>

  Take a question off the list once it is answered or put off: it drops away and the next one
  comes forward. A new one goes to the back, wherever it is in the list, so that nothing
  changes under a person's hand.

  The person can point at the top edge to see what waits, bring another question forward,
  and fold all of it into a small button, with the arrow or with Escape.
  """
  attr(:id, :string, required: true, doc: "Element id.")

  attr(:label, :string,
    default: nil,
    doc: "What the small button counts, such as `suggestions`. `questions` without it."
  )

  attr(:focus_next, :string,
    default: nil,
    doc: "Id of what gets the focus when the last question goes away while the focus is in it."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")

  slot :ask, doc: "One question: an `agent_ask/1`." do
    attr(:id, :any, required: true, doc: "Says which question it is, also when the list changes.")

    attr(:title, :string,
      required: true,
      doc: "The question, for the button that brings it forward."
    )

    attr(:icon, :string, doc: "Name of an `icon/1` for the small button.")
    attr(:image, :string, doc: "URL of a picture instead of the icon.")
  end

  slot(:empty, doc: "What to show when nothing is asked.")

  def agent_asks(assigns) do
    assigns =
      assigns
      |> assign(:count, length(assigns.ask))
      |> assign(
        :label,
        assigns.label ||
          Shared.translate(if(length(assigns.ask) == 1, do: "question", else: "questions"))
      )

    ~H"""
    <div
      id={@id}
      class={Class.merge(["lui-agent-asks", @class])}
      phx-hook="LanternAgentAsks"
      data-focus-next={@focus_next}
      phx-mounted={JS.ignore_attributes(["data-folded", "data-fanned", "data-changing"])}
      {@rest}
    >
      <div class="lui-agent-asks-deck">
        <div
          :for={{ask, i} <- Enum.with_index(@ask)}
          id={"#{@id}-ask-#{ask.id}"}
          class="lui-agent-asks-card"
          data-depth={min(i, 3)}
          phx-mounted={JS.ignore_attributes(["data-depth", "data-out"])}
          phx-remove={
            JS.set_attribute({"data-leaving", ""}) |> JS.transition("lui-agent-asks-gone", time: 200)
          }
        >
          <div tabindex="-1" phx-mounted={JS.ignore_attributes("inert")}>{render_slot(ask)}</div>
          <button
            type="button"
            class="lui-agent-asks-front"
            aria-label={Shared.translate("Bring forward: %{title}", title: ask.title)}
          ></button>
        </div>
        <div
          :if={@count == 0 && @empty != []}
          class="lui-agent-asks-empty lui-agent-card"
          tabindex="-1"
        >
          {render_slot(@empty)}
        </div>
        <button
          :if={@count > 0}
          type="button"
          class="lui-agent-asks-pill"
          aria-expanded="false"
          aria-label={Shared.translate("Show %{count} %{label}", count: @count, label: @label)}
        >
          <span class="lui-agent-asks-marks" aria-hidden="true">
            <span :for={ask <- Enum.take(@ask, 3)}>
              <img :if={ask[:image]} src={ask.image} alt="" />
              <.icon :if={!ask[:image]} name={ask[:icon] || "information-circle"} />
            </span>
          </span>
          <span><b>{@count}</b> {@label}</span>
        </button>
      </div>
    </div>
    """
  end
end
