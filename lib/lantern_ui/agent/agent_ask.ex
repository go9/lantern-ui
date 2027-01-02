defmodule LanternUI.Agent.AgentAsk do
  @moduledoc """
  `agent_ask/1` is one question from an agent, with the control its answer needs.
  `agent_asks/1` stacks several: one in front, the rest waiting behind it.
  """
  use Phoenix.Component

  import LanternUI.Agent.ApprovalCard, only: [choices: 1]
  import LanternUI.Agent.Text, only: [pill: 1, shimmer: 1]
  import LanternUI.Components.Button
  import LanternUI.Components.Collapsible
  import LanternUI.Components.Form, only: [error: 1, input: 1]
  import LanternUI.Components.Icon
  import LanternUI.Components.RelativeTime

  alias LanternUI.Agent.Parts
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

  A word between backticks in the `title` shows as code.

  The text inside is the reason. `evidence` shows what made the agent ask:

      <.agent_ask
        id={"ask-\#{@ask.id}"}
        title="Let Scoop Ops read your design files"
        submit_label="Connect"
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
  `note` turns green and the fields are gone. In a chat or a list let `plain` fold to that one
  line. `undo` is a button to take the answer back, which sends `"action"` as `"undo"`. The
  question is then as it was, with what the person typed. Give it only while your server can:

      <.agent_ask
        id="sort"
        variant="plain"
        type="text"
        title="Should the table keep its order in the URL?"
        state={@ask.state}
        note={@ask.answer && "You answered: \#{@ask.answer}"}
        undo={@ask.undo? && "Undo"}
        on_submit={JS.push("answer", value: %{id: @ask.id})}
      />

  `:actions` stand after the other buttons. As a submit button with the name `action` it puts
  the question off: the form then sends it with the answer so far, which does not count:

      <.agent_ask
        id="plan"
        type="choice"
        title="How should this ship?"
        options={[{"Merge now", "merge"}, {"Wait for review", "wait"}]}
        recommended="merge"
        other="Something else…"
        error={@error}
        on_submit="answer"
      >
        <:actions>
          <.button type="submit" name="action" value="later" size="sm" variant="ghost" formnovalidate>
            Later
          </.button>
        </:actions>
      </.agent_ask>

  With `press` one press on an option answers, and the recommended one comes first. An option with
  a `confirm` text asks again before it counts:

      <.agent_ask
        id="release"
        type="choice"
        title="Release `v1.4`?"
        press
        waiting_since={@ask.inserted_at}
        options={[
          %{label: "Release now", value: "now", description: "Goes to every shop"},
          %{label: "Drop it", value: "drop", confirm: "This deletes the draft."}
        ]}
        recommended="now"
        other="Something else"
        on_submit="answer"
      >
        The checks have passed.
        <:details>12 changes since the last release.</:details>
      </.agent_ask>

  `approve` and `yes_no` can take words along, as `"comment"`. `comment` lets people add some,
  `submit_reason` and `decline_reason` ask for them:

      <.agent_ask
        id="merge"
        title="Merge without the checks?"
        submit_reason="Why is that fine?"
        decline="Send back…"
        decline_reason="What has to change?"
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

  attr(:variant, :string,
    default: "card",
    values: ~w(card plain),
    doc:
      "`plain` has no card, for inside a row or a panel. Once it is done, only its `note` is left."
  )

  attr(:waiting_since, :any, default: nil, doc: "A `DateTime`. Shows how long it has waited.")
  attr(:type, :string, default: "approve", values: @types, doc: "How it is answered.")
  attr(:options, :list, default: [], doc: "What to pick from, as in `choices/1`.")

  attr(:recommended, :any,
    default: nil,
    doc:
      "The value of the option the agent recommends. For `text`, an answer to send in one press."
  )

  attr(:press, :boolean, default: false, doc: "For `choice`: one press on an option answers.")
  attr(:min, :integer, default: nil, doc: "For `choices`: how many to pick at least.")
  attr(:max, :integer, default: nil, doc: "For `choices`: how many to pick at most.")
  attr(:other, :string, default: nil, doc: "Placeholder of a field for an answer of one's own.")
  attr(:placeholder, :string, default: nil, doc: "Hint in the field of `text` and `secret`.")

  attr(:upload, Phoenix.LiveView.UploadConfig,
    default: nil,
    doc: "For `file`: `@uploads.name`. Without it the form posts the file to `action`."
  )

  attr(:help_text, :string,
    default: nil,
    doc: "For `text` and `secret`: a line under the field, such as where it goes."
  )

  attr(:confirm_word, :string,
    default: nil,
    doc: "For `secret`: a word people type before they can send it. It is in `\"confirm\"`."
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

  attr(:undo, :string,
    default: nil,
    doc: "Text of a button after the `note` of `done` that takes the answer back, if you can."
  )

  attr(:submit_label, :string, default: nil, doc: "Text of the main button.")

  attr(:decline, :any,
    default: nil,
    doc: "Text of the other button of `approve` and `yes_no`. `false` leaves it out."
  )

  attr(:comment, :string,
    default: nil,
    doc:
      "For `approve` and `yes_no`: text of a button that opens a field for words with either " <>
        "answer, such as `Add a comment`."
  )

  attr(:submit_reason, :string,
    default: nil,
    doc: "Asks for a reason with the main answer: the hint in its field."
  )

  attr(:decline_reason, :string,
    default: nil,
    doc: "Asks for a reason after a press on the other button: the hint in its field."
  )

  attr(:disabled_reason, :string,
    default: nil,
    doc: "Why the main button does not work yet. It turns the button off. Not with `press`."
  )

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

  slot :details, doc: "Everything else, folded behind one word. It stays as people left it." do
    attr(:label, :string, doc: "That word. `Details` without it.")
  end

  slot(:actions, doc: "Links and buttons of your own after the others.")

  slot :evidence, doc: "What made the agent ask, as lines on a small sheet at the side." do
    attr(:title, :string, doc: "Where it was seen.")
    attr(:detail, :string, doc: "When, in grey after the title.")
  end

  slot(:summary, doc: "The evidence in two words, below the sheet.")

  def agent_ask(assigns) do
    type = assigns.type || "approve"
    check!(type, assigns)
    {yes, submit} = @yes[type] || {nil, "Send"}
    {no, decline} = @no[type] || {nil, nil}

    assigns =
      assigns
      |> assign(type: type, state: assigns.state || "waiting", yes: yes)
      |> assign(submit_label: assigns.submit_label || Shared.translate(submit))
      |> assign(no: assigns.decline != false && no)
      |> assign(decline: assigns.decline || (decline && Shared.translate(decline)))

    assigns =
      assign(assigns,
        plain?: assigns.variant == "plain",
        titled?: assigns.variant != "plain" or assigns.state != "done",
        press?: type == "choice" and assigns.press,
        undoable?:
          !!(assigns.state == "done" && assigns.undo &&
               (assigns.on_submit || assigns.rest[:action])),
        name: String.replace(assigns.title, "`", "")
      )

    ~H"""
    <.form
      for={%{}}
      id={@id}
      class={Class.merge(["lui-agent-ask", !@plain? && "lui-agent-card", @class])}
      data-variant={@plain? && "plain"}
      data-type={@type}
      aria-labelledby={@titled? && "#{@id}-title"}
      aria-label={!@titled? && @name}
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
        <div :if={@titled?} class="lui-agent-ask-heading">
          <div class="lui-agent-ask-head">
            <h3 id={"#{@id}-title"}><.title text={@title} /></h3>
            <.pill :if={@waiting_since && @state == "waiting"}>
              <.icon name="clock" /><span class="lui-agent-ask-waiting">{Shared.translate("Waiting")}</span><.relative_time
                id={"#{@id}-waiting"}
                datetime={@waiting_since}
                format="elapsed"
              />
            </.pill>
          </div>
          <p :if={@inner_block != []}>{render_slot(@inner_block)}</p>
          <.collapsible :for={details <- @details} variant="quiet" class="lui-agent-ask-details">
            <:header>{details[:label] || Shared.translate("Details")}</:header>
            {render_slot(details)}
          </.collapsible>
        </div>
        <%!-- What was typed waits here for Undo, but never a secret. --%>
        <div
          :if={!@yes && (@state != "done" || (@undoable? && @type in ~w(choice choices text)))}
          class="lui-agent-ask-answer"
          hidden={@undoable?}
        >
          {answer(assigns)}
        </div>
        <.error :if={@error} id={"#{@id}-error"} role="alert">{@error}</.error>
        <%!-- One place in every state, so that the words are still there after Undo. --%>
        <fieldset
          :if={
            @yes && (@comment || @submit_reason || @decline_reason) &&
              (@state != "done" || @undoable?)
          }
          class="lui-agent-ask-said"
          hidden={@state != "waiting"}
          disabled={@state != "waiting"}
        >
          {words(assigns)}
        </fieldset>
        <div class="lui-agent-ask-foot">
          <p role="status">
            <span :if={@state == "working"} class="lui-agent-ask-working">
              <.shimmer>{@note || Shared.translate("Working…")}</.shimmer>
            </span>
            <.pill :if={@state == "done"} color="success" class="lui-agent-done">
              <.icon name="check" />{@note || Shared.translate("Done")}
            </.pill>
          </p>
          <Parts.undo :if={@undoable?} id={"#{@id}-undo"} label={@undo} />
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

  # What only some types can take. The rest, such as `press`, has no effect on the others, so that
  # a page may pass it along whatever the type is.
  @only [
    decline: ~w(approve yes_no),
    comment: ~w(approve yes_no),
    submit_reason: ~w(approve yes_no),
    decline_reason: ~w(approve yes_no),
    min: ~w(choices),
    max: ~w(choices),
    upload: ~w(file),
    confirm_word: ~w(secret),
    help_text: ~w(text secret)
  ]

  defp check!(type, assigns) do
    for {name, types} <- @only, assigns[name] && type not in types do
      raise ArgumentError,
            "agent_ask: `#{name}` is for the type #{Enum.join(types, " or ")}, not #{type}"
    end

    if assigns.comment && assigns.submit_reason,
      do: raise(ArgumentError, "agent_ask: `submit_reason` or `comment`, not both")

    if assigns.disabled_reason && assigns.press && type == "choice",
      do:
        raise(
          ArgumentError,
          "agent_ask: `disabled_reason` has no button to turn off with `press`"
        )
  end

  # Words between backticks are code.
  defp title(assigns) do
    parts = String.split(assigns.text, "`")
    parts = if rem(length(parts), 2) == 1, do: Enum.with_index(parts), else: [{assigns.text, 0}]
    assigns = assign(assigns, :parts, parts)

    ~H"""
    <span phx-no-format><%= for {part, i} <- @parts do %><code :if={rem(i, 2) == 1}>{part}</code>{if rem(i, 2) == 0, do: part}<% end %></span>
    """
  end

  # The words that go with approve and decline. Opening the one for "no" turns the other off.
  defp words(assigns) do
    ~H"""
    <textarea
      :if={@comment || @submit_reason}
      id={"#{@id}-comment"}
      name="comment"
      rows="2"
      hidden={!@submit_reason}
      required={!!@submit_reason}
      placeholder={@submit_reason || @comment}
      aria-label={@submit_reason || @comment}
      class="lui-agent-ask-words"
      phx-mounted={JS.ignore_attributes(["hidden", "disabled"])}
    ></textarea>
    <fieldset
      :if={@decline_reason}
      id={"#{@id}-decline"}
      class="lui-agent-ask-decline"
      hidden
      disabled
      phx-mounted={JS.ignore_attributes(["hidden", "disabled"])}
    >
      <textarea
        id={"#{@id}-decline-reason"}
        name="comment"
        rows="2"
        required
        placeholder={@decline_reason}
        aria-label={@decline_reason}
        class="lui-agent-ask-words"
      ></textarea>
      <div class="lui-agent-ask-foot">
        <.button
          type="submit"
          name="answer"
          value={@no}
          size="sm"
          variant="solid"
          class="lui-agent-btn"
        >
          {String.trim_trailing(@decline, "…")}
        </.button>
        <.button
          type="button"
          size="sm"
          variant="ghost"
          class="lui-agent-btn"
          phx-click={decline(@id, false)}
        >
          {Shared.translate("Cancel")}
        </.button>
      </div>
    </fieldset>
    """
  end

  defp decline(id, true) do
    {"disabled", ""}
    |> JS.set_attribute(to: "##{id}-comment")
    |> JS.remove_attribute("disabled", to: "##{id}-decline")
    |> show("#{id}-decline", "#{id}-decline-reason")
  end

  defp decline(id, false) do
    {"disabled", ""}
    |> JS.set_attribute(to: "##{id}-decline")
    |> JS.set_attribute({"hidden", ""}, to: "##{id}-decline")
    |> JS.remove_attribute("disabled", to: "##{id}-comment")
    |> JS.focus(to: "##{id}-no")
  end

  defp show(js \\ %JS{}, id, focus),
    do: js |> JS.remove_attribute("hidden", to: "##{id}") |> JS.focus(to: "##{focus}")

  defp answer(%{press?: true} = assigns) do
    recommended = to_string(assigns.recommended)

    options =
      (assigns.options || [])
      |> Enum.map(&Map.put(option(&1), :recommended?, to_string(option(&1).value) == recommended))
      |> Enum.sort_by(&(!&1.recommended?))
      |> Enum.with_index()

    assigns = assign(assigns, :options, options)

    ~H"""
    <div class="lui-agent-ask-press" role="group" aria-label={@name}>
      <.button
        :for={{option, i} <- @options}
        type={if option[:confirm], do: "button", else: "submit"}
        name={!option[:confirm] && "answer"}
        value={!option[:confirm] && option.value}
        size="sm"
        variant={if option.recommended?, do: "solid", else: "surface"}
        class={["lui-agent-btn", option.recommended? && "lui-agent-ask-first"]}
        disabled={@state != "waiting"}
        phx-click={
          option[:confirm] && show("#{@id}-confirm-#{i}", "#{@id}-confirm-#{i} button:last-child")
        }
      >
        <span>
          {option.label}
          <span :if={option.recommended?} class="lui-agent-ask-mark">{Shared.translate("Recommended")}</span>
          <small :if={option[:description]}>{option.description}</small>
        </span>
      </.button>
    </div>
    <div
      :for={{option, i} <- @options}
      :if={option[:confirm]}
      id={"#{@id}-confirm-#{i}"}
      class="lui-agent-ask-confirm"
      role="group"
      aria-label={option.label}
      hidden
      phx-mounted={JS.ignore_attributes("hidden")}
    >
      <p>{option.confirm}</p>
      <div class="lui-agent-ask-foot">
        <.button
          type="submit"
          name="answer"
          value={option.value}
          size="sm"
          variant="solid"
          color="danger"
          class="lui-agent-btn"
          disabled={@state != "waiting"}
        >
          {option.label}
        </.button>
        <.button
          type="button"
          size="sm"
          variant="ghost"
          class="lui-agent-btn"
          phx-click={JS.set_attribute({"hidden", ""}, to: "##{@id}-confirm-#{i}")}
        >
          {Shared.translate("Cancel")}
        </.button>
      </div>
    </div>
    <div :if={@other} class="lui-agent-ask-other">
      <.button
        type="button"
        id={"#{@id}-other-open"}
        size="sm"
        variant="link"
        color="neutral"
        disabled={@state != "waiting"}
        phx-click={show("#{@id}-other", "#{@id}-other input") |> JS.set_attribute({"hidden", ""})}
        phx-mounted={JS.ignore_attributes("hidden")}
      >{@other}</.button>
      <div id={"#{@id}-other"} hidden phx-mounted={JS.ignore_attributes("hidden")}>
        <.input
          id={"#{@id}-other-answer"}
          name="answer_other"
          size="sm"
          placeholder={@other}
          aria-label={@other}
          disabled={@state != "waiting"}
          autocomplete="off"
        />
        <.button type="submit" size="sm" variant="solid" class="lui-agent-btn lui-agent-go">
          {@submit_label}
        </.button>
      </div>
    </div>
    """
  end

  defp answer(%{type: type} = assigns) when type in ~w(choice choices) do
    ~H"""
    <.choices
      id={"#{@id}-choices"}
      name="answer"
      label={@name}
      min={@min}
      max={@max}
      options={@options || []}
      multiple={@type == "choices"}
      recommended={@recommended}
      other={@other}
      disabled={@state != "waiting"}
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
      disabled={@state != "waiting"}
      aria-labelledby={"#{@id}-title"}
      aria-describedby={@error && "#{@id}-error"}
    />
    <p :for={entry <- (@upload && @upload.entries) || []}>{entry.client_name}</p>
    <p :if={@refused != []} role="alert"><span>{Enum.join(@refused, " ")}</span></p>
    <input
      :if={!@upload}
      type="file"
      name="answer"
      disabled={@state != "waiting"}
      aria-labelledby={"#{@id}-title"}
      aria-describedby={@error && "#{@id}-error"}
    />
    """
  end

  defp answer(assigns) do
    ~H"""
    <p :if={@type == "text" && @recommended && @state == "waiting"} class="lui-agent-ask-suggestion">
      <span><b>{Shared.translate("Recommended:")}</b> {@recommended}</span>
      <.button
        type="button"
        size="sm"
        variant="surface"
        class="lui-agent-btn"
        data-answer={@recommended}
      >
        {Shared.translate("Use this answer")}
      </.button>
    </p>
    <.input
      id={"#{@id}-answer"}
      type={if @type == "secret", do: "password", else: "text"}
      name={if @type == "secret", do: "password", else: "answer"}
      placeholder={@placeholder}
      disabled={@state != "waiting"}
      autocomplete="off"
      aria-label={String.replace(@title, "`", "")}
      aria-invalid={@error && "true"}
      aria-describedby={described(@id, @error, @help_text)}
      required={!!@confirm_word}
    />
    <p :if={@help_text} id={"#{@id}-help"} class="lui-agent-ask-help">{@help_text}</p>
    <.input
      :if={@type == "secret" && @confirm_word}
      id={"#{@id}-confirm"}
      name="confirm"
      size="sm"
      placeholder={Shared.translate("Type %{word} to confirm", word: @confirm_word)}
      aria-label={Shared.translate("Type %{word} to confirm", word: @confirm_word)}
      pattern={exactly(@confirm_word)}
      required
      disabled={@state != "waiting"}
      autocomplete="off"
    />
    """
  end

  # Not `Regex.escape/1`: a browser ignores a pattern with an escape it does not need, such as `\-`.
  defp exactly(word), do: String.replace(word, ~r/[\\^$.*+?()\[\]{}|\/]/, "\\\\\\0")

  defp described(id, error, help) do
    ids = for {given, name} <- [{error, "error"}, {help, "help"}], given, do: "#{id}-#{name}"
    if ids != [], do: Enum.join(ids, " ")
  end

  defp option({label, value}), do: %{label: label, value: value}
  defp option(%{} = option), do: option
  defp option(text), do: %{label: text, value: text}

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
      :if={!@press?}
      type="submit"
      name={@yes && "answer"}
      value={@yes}
      size="sm"
      variant="solid"
      class="lui-agent-btn lui-agent-go"
      disabled={!!@disabled_reason}
      data-off={@disabled_reason && ""}
      aria-describedby={@disabled_reason && "#{@id}-off"}
    >
      {@submit_label}
    </.button>
    <.button
      :if={@no}
      id={"#{@id}-no"}
      type={if @decline_reason, do: "button", else: "submit"}
      name={!@decline_reason && "answer"}
      value={!@decline_reason && @no}
      size="sm"
      variant="ghost"
      class="lui-agent-btn"
      phx-click={@decline_reason && decline(@id, true)}
      formnovalidate
    >
      {@decline}
    </.button>
    <.button
      :if={@yes && @comment && !@submit_reason}
      type="button"
      size="sm"
      variant="ghost"
      class="lui-agent-btn"
      phx-click={show("#{@id}-comment", "#{@id}-comment")}
      data-part="comment"
    >
      {@comment}
    </.button>
    {render_slot(@actions)}
    <p :if={@disabled_reason} id={"#{@id}-off"} class="lui-agent-ask-help">{@disabled_reason}</p>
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

  On the page about one thing, `variant="block"` puts the first three beside each other in a quiet
  tint, under a `title`. The rest is behind a link in `:actions`. With nothing to ask it is not there:

      <.agent_asks id="needs-you" variant="block" title={"\#{length(@asks)} things need you"}>
        <:actions><.button size="sm" variant="ghost" navigate="/asks">Show all</.button></:actions>
        <:ask :for={ask <- @asks} id={ask.id} title={ask.title}>
          <.agent_ask
            id={"ask-\#{ask.id}"}
            variant="plain"
            title={ask.title}
            submit_label={ask.button}
            decline={false}
            on_submit={Phoenix.LiveView.JS.push("answer", value: %{id: ask.id})}
          >
            {ask.reason}
            <:actions><.button size="sm" variant="ghost" navigate={ask.path}>Read more</.button></:actions>
          </.agent_ask>
        </:ask>
      </.agent_asks>
  """
  attr(:id, :string, required: true, doc: "Element id.")

  attr(:variant, :string,
    default: "deck",
    values: ~w(deck block),
    doc: "`block` shows the first three beside each other."
  )

  attr(:title, :string, default: nil, doc: "Heading of the `block`. It needs one.")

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

  slot(:actions, doc: "With `block`: a link or a button at the end of the title.")
  slot(:empty, doc: "What to show when nothing is asked.")

  def agent_asks(%{variant: "block", title: nil}),
    do: raise(ArgumentError, ~s(agent_asks: variant="block" needs a title))

  def agent_asks(%{variant: "block", ask: [], empty: []} = assigns), do: ~H""

  def agent_asks(%{variant: "block"} = assigns) do
    ~H"""
    <section
      id={@id}
      class={Class.merge(["lui-agent-asks-block", @class])}
      aria-labelledby={"#{@id}-title"}
      {@rest}
    >
      <div class="lui-agent-asks-head">
        <h2 id={"#{@id}-title"}>{@title}</h2>
        {render_slot(@actions)}
      </div>
      <div :if={@ask != []} class="lui-agent-asks-row">
        <div :for={ask <- Enum.take(@ask, 3)} id={"#{@id}-ask-#{ask.id}"}>{render_slot(ask)}</div>
      </div>
      {if @ask == [], do: render_slot(@empty)}
    </section>
    """
  end

  def agent_asks(assigns) do
    assigns =
      assigns
      |> assign(:count, length(assigns.ask))
      |> assign(
        :label,
        assigns.label ||
          Shared.translate({"question", "questions"}, count: length(assigns.ask))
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
