defmodule LanternUI.Agent.CredentialSetup do
  @moduledoc """
  `credential_setup/1` connects a service by hand: a field for each key and one button.
  """
  use Phoenix.Component

  import LanternUI.Agent.Text, only: [shimmer: 1]
  import LanternUI.Components.Button
  import LanternUI.Components.Icon

  alias LanternUI.Agent.Parts
  alias LanternUI.Class
  alias LanternUI.Shared

  @doc """
  The keys go to `on_submit` once, as params with the names of the fields. Nothing sends them
  back: a field has no value to give, and the browser empties it once you are `connected`.

      <.credential_setup
        id="slack"
        title={if @slack == "connected", do: "Slack connected", else: "Connect Slack"}
        state={@slack}
        note="Checking with Slack…"
        on_submit="connect"
      >
        <:icon><.icon name="inbox" /></:icon>
        <:link href="https://api.slack.com/apps">Open Slack</:link>
        <:field
          name="bot_token"
          label="Bot token"
          description="OAuth & Permissions"
          prefix="xoxb-"
          error={@errors[:bot_token]}
          ending={@token_ending}
        />
        <:field
          name="signing_secret"
          label="Signing secret"
          description="Basic Information"
          pattern="[a-f0-9]{32}"
          placeholder="32 characters"
          error={@errors[:signing_secret]}
          ending={@secret_ending}
        />
      </.credential_setup>

  `prefix` and `pattern` say what a key looks like. A key that is pasted into the wrong field
  moves to its own, with a note that says so.

  Phoenix keeps params with `token` or `password` in their name out of the logs. For a field
  with another name, add it: `config :phoenix, :filter_parameters, ["password", "token", "secret"]`.

  Set `state="checking"` while you try the keys, and `state="connected"` when they work. Then
  the form folds away to the last characters of each key. Keep those, and not the key, in your
  assigns. "Replace keys" and "Cancel" send `on_submit` with `"action"` as `"replace"` or
  `"cancel"`: answer with `state="editing"` or `state="connected"`.
  """
  attr(:id, :string,
    required: true,
    doc: "Element id. What was typed survives a reconnect only when it stays the same."
  )

  attr(:title, :string, required: true, doc: "Screen readers hear it when it changes.")

  attr(:state, :string,
    default: "editing",
    values: ~w(editing checking connected),
    doc: "The form, the form while you try the keys, or what is saved."
  )

  attr(:note, :string, default: nil, doc: "What goes on while it is `checking`.")
  attr(:submit_label, :string, default: nil, doc: "Text of the button. `Connect` without it.")

  attr(:on_submit, :any,
    default: nil,
    doc: "Event or `JS` command that gets the keys, or an `action`."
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

  slot(:icon, doc: "Logo of the service.")

  slot :link, doc: "Where the keys are found. Opens in a new tab." do
    attr(:href, :string, required: true, doc: "The page of the service.")
  end

  slot :field, required: true, doc: "One key." do
    attr(:name, :string, required: true, doc: "Name of the key in the params.")
    attr(:label, :string, required: true, doc: "What the service calls it.")
    attr(:description, :string, doc: "Where on their page it is, at the right of the label.")
    attr(:placeholder, :string, doc: "What it looks like. The `prefix` and `…` without it.")
    attr(:prefix, :string, doc: "How every such key starts.")
    attr(:pattern, :string, doc: "A regular expression for the whole key, as in HTML.")
    attr(:error, :string, doc: "What is wrong and what to copy instead.")
    attr(:ending, :string, doc: "The end of the saved key. No more than 4 characters are shown.")
  end

  def credential_setup(assigns) do
    state = assigns.state || "editing"

    assigns =
      assigns
      |> assign(:state, state)
      |> assign(:connected?, state == "connected")
      |> assign(:saved?, Enum.any?(assigns.field, & &1[:ending]))

    ~H"""
    <.form
      for={%{}}
      id={@id}
      class={Class.merge(["lui-agent-credential lui-agent-card", @class])}
      data-state={@state}
      aria-labelledby={"#{@id}-title"}
      autocomplete="off"
      novalidate
      phx-hook="LanternAgentCredentials"
      phx-submit={@on_submit}
      method="post"
      tabindex="-1"
      data-focus-next={@focus_next}
      {@rest}
    >
      <div class="lui-agent-credential-head">
        <span :if={@icon != []} class="lui-agent-credential-icon" aria-hidden="true">{render_slot(
          @icon
        )}</span>
        <h3 id={"#{@id}-title"} aria-live="polite">{@title}</h3>
        <.button
          :if={@connected?}
          type="submit"
          name="action"
          value="replace"
          size="sm"
          variant="ghost"
          class="lui-agent-btn"
        >
          {Shared.translate("Replace keys")}
        </.button>
        <.button
          :for={link <- @link}
          :if={!@connected?}
          href={link.href}
          target="_blank"
          rel="noreferrer"
          size="sm"
          variant="ghost"
          class="lui-agent-btn"
        >
          {render_slot(link)}<.icon name="arrow-right" />
        </.button>
      </div>
      <Parts.reveal id={"#{@id}-form"} open={!@connected?}>
        <div class="lui-agent-credential-form">
          <.key
            :for={field <- @field}
            id={"#{@id}-field-#{field.name}"}
            note={"#{@id}-note-#{field.name}"}
            field={field}
            readonly={@state != "editing"}
          />
          <div class="lui-agent-credential-foot">
            <p role="status">
              <.shimmer :if={@state == "checking"}>{@note || Shared.translate("Checking…")}</.shimmer>
            </p>
            <.button
              type="submit"
              size="sm"
              variant="solid"
              class="lui-agent-btn lui-agent-credential-send"
              disabled={@state != "editing"}
            >
              {@submit_label || Shared.translate("Connect")}
            </.button>
            <.button
              :if={@saved? && @state == "editing"}
              type="submit"
              name="action"
              value="cancel"
              size="sm"
              variant="ghost"
              class="lui-agent-btn"
            >
              {Shared.translate("Cancel")}
            </.button>
          </div>
        </div>
      </Parts.reveal>
      <Parts.reveal id={"#{@id}-saved"} open={@connected?}>
        <dl>
          <div :for={field <- @field}>
            <dt>{field.label}</dt>
            <dd>
              <span class="lui-sr-only">{Shared.translate("ends in")}</span>
              <span>{field[:prefix]}<i aria-hidden="true">••••••••</i>{String.slice(
                field[:ending] || "",
                -4..-1//1
              )}</span>
            </dd>
          </div>
        </dl>
      </Parts.reveal>
    </.form>
    """
  end

  attr(:id, :string, required: true)
  attr(:note, :string, required: true)
  attr(:field, :map, required: true)
  attr(:readonly, :boolean, required: true)

  # No `value`, whatever the caller has.
  defp key(assigns) do
    ~H"""
    <div
      class="lui-agent-credential-key"
      data-prefix={@field[:prefix]}
      data-pattern={@field[:pattern]}
    >
      <label for={@id}>
        {@field.label} <span :if={@field[:description]}>{@field.description}</span>
      </label>
      <input
        type="text"
        id={@id}
        name={@field.name}
        placeholder={@field[:placeholder] || (@field[:prefix] && "#{@field[:prefix]}…")}
        autocomplete="off"
        autocapitalize="off"
        spellcheck="false"
        readonly={@readonly}
        aria-invalid={@field[:error] && "true"}
        aria-describedby={@note}
      />
      <div id={@note} class="lui-agent-credential-note">
        <div>
          <p :if={@field[:error]} class="lui-agent-credential-error">{@field.error}</p>
          <p class="lui-agent-credential-moved">
            {Shared.translate("That was your %{label}, so it's been moved here.", label: @field.label)}
          </p>
        </div>
      </div>
    </div>
    """
  end
end
