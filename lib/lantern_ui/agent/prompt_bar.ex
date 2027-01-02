defmodule LanternUI.Agent.PromptBar do
  @moduledoc """
  `prompt_bar/1` is where people write to the agent. `model_picker/1` goes into its `:tools`,
  and `prompt_file/1` is one thing that goes along with the message.
  """
  use Phoenix.Component

  import LanternUI.Components.Button, only: [button: 1]
  import LanternUI.Components.Dropdown, only: [dropdown: 1]
  import LanternUI.Components.Icon
  import LanternUI.Components.Popover, only: [popover: 1]

  alias LanternUI.Class
  alias LanternUI.Shared
  alias Phoenix.LiveView.JS

  @doc """
  A form with one growing field. Enter sends, Shift+Enter starts a new line.

      <.prompt_bar id="prompt" on_send="send" error={@error} streaming={@answering} on_stop="stop" />

  In the LiveView:

      def handle_event("send", %{"text" => text, "message_id" => id}, socket) do
        case Chats.add_message(socket.assigns.chat, text, id) do
          {:ok, _} -> {:noreply, assign(socket, error: nil, answering: true)}
          {:error, reason} -> {:noreply, assign(socket, error: reason)}
        end
      end

  The field belongs to the person: no patch changes it, and it empties when your event is done.
  What they type until then stays, as the next message. With an `error` the text stays too.

  When the connection is lost during a send, nobody knows whether the message arrived. Its text
  stays, and sent again it has the same `message_id`. Use that as a unique key, and no message is
  there twice. The bar is a form itself, so put it outside of others, and nothing with a form of
  its own in its slots: the browser would end the bar there, and files would no longer arrive.

  A new `value` puts a text into the field, for instance a suggestion, and `""` empties it. `nil`,
  the same text and a new connection change nothing. So to offer the same text twice, set `value`
  to `nil` in between, for instance in your `on_send` event.

  `@` opens the sources and `/` the commands. Choosing one writes its name, or runs `on_click`:

      <.prompt_bar on_send="send">
        <:source name="Web search" description="News and pages"><.icon name="globe-alt" /></:source>
        <:source name="Mail" description="Read your mail" connected={@mail?} on_click="connect" />
        <:command name="restock" description="Build a reorder list" />
        <:tools>
          <.model_picker value={@model} on_change="model">
            <:model value="large">Large</:model>
          </.model_picker>
        </:tools>
      </.prompt_bar>

  With an `upload` people pick, drop and paste files, and can send them without text:

      <.prompt_bar
        on_send="send"
        on_change="typed"
        upload={@uploads.files}
        on_remove="remove_file"
        paste_as_file={4000}
      />

  In the LiveView:

      allow_upload(socket, :files, accept: :any, max_entries: 5, auto_upload: true)
      def handle_event("typed", _params, socket), do: {:noreply, socket}
      def handle_event("remove_file", %{"ref" => ref}, socket),
        do: {:noreply, cancel_upload(socket, :files, ref)}

  Take the files with `consume_uploaded_entries/3` in your `on_send` event. External uploads
  work as in every LiveView form.
  """
  attr(:id, :string, default: nil, doc: "Element id. One is generated without it.")

  attr(:on_send, :any,
    required: true,
    doc:
      "Event or `JS` command. It gets `text` and `message_id`, and the `action` when one was used."
  )

  attr(:on_change, :any,
    default: nil,
    doc: "Event or `JS` command while the person types. LiveView needs it for an `upload`."
  )

  attr(:value, :string,
    default: nil,
    doc:
      "Text to start with. A new one replaces what is there, but never `nil`, and never while " <>
        "the person is in the field."
  )

  attr(:draft, :string,
    default: nil,
    doc:
      "Name of what is being written, such as `chat-7`. The browser keeps the text under it until " <>
        "you take the message. With another name the bar shows that one's text."
  )

  attr(:label, :string,
    default: nil,
    doc: "Name of the field for screen readers. `Prompt` without it."
  )

  attr(:placeholder, :string,
    default: nil,
    doc: "Shown in the empty field. `Write a message…` without it."
  )

  attr(:variant, :string, default: "rounded", values: ~w(rounded pill), doc: "Its corners.")

  attr(:size, :string,
    default: "md",
    values: ~w(sm md lg),
    doc:
      "`md` is one line that grows. `sm` is that too, and its `:tools` come when people write. " <>
        "`lg` starts with several lines, for an empty page."
  )

  attr(:max_rows, :integer, default: 5, doc: "Lines before the field scrolls.")

  attr(:max_length, :integer,
    default: nil,
    doc: "Most characters. Over it, Send waits and a line says why."
  )

  attr(:error, :string,
    default: nil,
    doc: "Why you did not take the last message. The text stays. Clear it when you take one."
  )

  attr(:streaming, :boolean,
    default: false,
    doc: "An answer is coming in: nothing is sent, and Stop is there with `on_stop`."
  )

  attr(:on_stop, :any, default: nil, doc: "Event or `JS` command that stops the answer.")
  attr(:hold, :boolean, default: false, doc: "Send waits, typing does not.")

  attr(:ready, :boolean,
    default: false,
    doc: "There is something to send without text, for instance what `above` shows."
  )

  attr(:disabled, :boolean, default: false, doc: "Nobody can write here now.")

  attr(:dictation, :boolean,
    default: false,
    doc:
      "Offer to speak instead, where the browser can. Some browsers send the sound to their maker."
  )

  attr(:upload, Phoenix.LiveView.UploadConfig,
    default: nil,
    doc:
      "Your `@uploads` entry. With `auto_upload: true` a file goes up at once, and Send waits for it."
  )

  attr(:on_remove, :any,
    default: nil,
    doc: "Event or `JS` command that gets the `ref` of a file to cancel."
  )

  attr(:paste_as_file, :integer,
    default: nil,
    doc: "Longer pastes become the file `Pasted text.txt`. Needs an `upload` that accepts it."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes, `phx-target` among them.")

  slot(:above, doc: "Over the text: what goes with the message, for instance a `prompt_file/1`.")

  slot(:tools,
    doc:
      "Beside the text, or under it when there is no room: a `model_picker/1`, or buttons with `type=button`, since they are in a form."
  )

  slot :source, doc: "One row of the `@` menu. Its content is the mark: an icon or a logo." do
    attr(:name, :string, required: true, doc: "What is written after the `@`.")
    attr(:description, :string, doc: "What it holds, in grey.")
    attr(:on_click, :any, doc: "Event or `JS` command instead of writing the name.")

    attr(:connected, :boolean,
      doc: "Shows Connect or Connected. While it is `false` the row runs `on_click`."
    )
  end

  slot :command, doc: "One row of the `/` menu." do
    attr(:name, :string, required: true, doc: "What is written after the `/`.")
    attr(:description, :string, doc: "What it does, in grey.")
  end

  slot :action, doc: "Another way to send, in a menu beside Send. Its content is the label." do
    attr(:value, :string, required: true, doc: "What your `on_send` event gets as `action`.")
  end

  def prompt_bar(assigns) do
    if assigns.upload && !assigns.on_change do
      raise ArgumentError, "prompt_bar with an upload needs on_change, as every LiveView upload"
    end

    assigns =
      assigns
      |> Shared.put_id(assigns.id, "prompt")
      |> assign(:plus?, assigns.source != [] or assigns.upload != nil)
      |> assign(:label, assigns.label || Shared.translate("Prompt"))
      |> assign(:placeholder, assigns.placeholder || Shared.translate("Write a message…"))

    ~H"""
    <form
      id={@id}
      class={Class.merge(["lui-agent-prompt", @class])}
      phx-hook="LanternAgentPrompt"
      phx-submit={@on_send}
      phx-change={@on_change}
      phx-drop-target={@upload && !@disabled && @upload.ref}
      data-variant={@variant || "rounded"}
      data-size={@size || "md"}
      data-max-length={@max_length}
      data-paste={@paste_as_file}
      data-error={@error && ""}
      data-ready={@ready}
      data-full={@upload && upload_errors(@upload) != []}
      data-hold={@hold || @streaming || @disabled || (@upload && waits?(@upload))}
      data-listening={@dictation && Shared.translate("Listening…")}
      data-no-microphone={
        @dictation && Shared.translate("The browser does not let this page use the microphone.")
      }
      data-paste-name={@paste_as_file && Shared.translate("Pasted text.txt")}
      data-too-long={
        @max_length &&
          Shared.translate("Characters too many: %{count}. The limit is %{limit}.")
      }
      {@rest}
    >
      {render_slot(@above)}
      <.uploads id={@id} upload={@upload} error={@error} on_remove={@on_remove} />
      <p id={"#{@id}-note"} class="lui-agent-prompt-note" data-part="note" hidden></p>
      <div
        id={"#{@id}-row"}
        class="lui-agent-prompt-row"
        data-wide={@size == "lg"}
        style={"--rows: #{@max_rows || 5}"}
      >
        <.button
          :if={@plus?}
          type="button"
          size="icon-sm"
          variant="ghost"
          data-part="plus"
          aria-label={
            Shared.translate(if(@source == [], do: "Add files", else: "Add files and sources"))
          }
          aria-expanded={@source != [] && "false"}
          disabled={@disabled}
        >
          <.glyph name="plus" />
        </.button>
        <%!-- LiveView leaves it alone but for its `data-*`, which the hook reads. --%>
        <div
          id={"#{@id}-box"}
          class="lui-agent-prompt-box"
          phx-update="ignore"
          data-value={@value}
          data-draft={@draft}
          data-placeholder={@placeholder}
          data-disabled={@disabled}
        >
          <input type="hidden" name="message_id" />
          <textarea
            name="text"
            rows="1"
            aria-label={@label}
            placeholder={@placeholder}
            disabled={@disabled}
            enterkeyhint="send"
          >{Phoenix.HTML.Form.normalize_value("textarea", @value)}</textarea>
          <span aria-hidden="true"></span>
        </div>
        <div
          :if={@tools != []}
          class="lui-agent-prompt-tools"
          data-folded={@size == "sm"}
          phx-mounted={JS.ignore_attributes("data-folded")}
        >
          {render_slot(@tools)}
        </div>
        <.button
          :if={@dictation}
          type="button"
          size="icon-sm"
          variant="ghost"
          data-part="dictate"
          aria-label={Shared.translate("Dictate")}
          pressed={false}
          hidden
        >
          <.glyph name="microphone" /><span class="lui-agent-prompt-bars"><i /><i /><i /></span>
        </.button>
        <.dropdown :if={@action != []} id={"#{@id}-more"} placement="top-end">
          <:toggle>
            <.button
              type="button"
              size="icon-sm"
              variant="ghost"
              aria-label={Shared.translate("More ways to send")}
            >
              <.icon name="ellipsis-horizontal" />
            </.button>
          </:toggle>
          <button
            :for={action <- @action}
            type="submit"
            name="action"
            value={action.value}
            class="lui-dropdown-item"
            role="menuitem"
            tabindex="-1"
            disabled
          >
            {render_slot(action)}
          </button>
        </.dropdown>
        <.send_or_stop id={@id} on_stop={@streaming && @on_stop} />
      </div>
      <.live_file_input :if={@upload} upload={@upload} hidden />
      <.menus id={@id} upload={@upload} source={@source} command={@command} />
    </form>
    """
  end

  attr(:id, :string, required: true)
  attr(:on_stop, :any, required: true)

  defp send_or_stop(assigns) do
    ~H"""
    <.button
      :if={@on_stop}
      type="button"
      id={"#{@id}-stop"}
      data-part="stop"
      size="icon-sm"
      variant="solid"
      aria-label={Shared.translate("Stop")}
      phx-click={@on_stop}
    >
      <.glyph name="stop" />
    </.button>
    <.button
      :if={!@on_stop}
      id={"#{@id}-send"}
      type="submit"
      size="icon-sm"
      variant="solid"
      aria-label={Shared.translate("Send")}
      disabled
    >
      <.glyph name="send" />
    </.button>
    """
  end

  attr(:id, :string, required: true)
  attr(:upload, :any, required: true)
  attr(:error, :string, required: true)
  attr(:on_remove, :any, required: true)

  # The files, and what is wrong with them or with the last message.
  defp uploads(assigns) do
    entries = if assigns.upload, do: assigns.upload.entries, else: []
    assigns = assign(assigns, :files, Enum.reject(entries, & &1.cancelled?))

    ~H"""
    <div :if={@files != []} id={"#{@id}-files"} class="lui-agent-prompt-files">
      <.prompt_file
        :for={entry <- @files}
        id={"#{@id}-file-#{entry.ref}"}
        name={entry.client_name}
        progress={if !entry.done?, do: entry.progress}
        error={@upload |> upload_errors(entry) |> List.first() |> reason()}
        on_remove={@on_remove}
        data-part="file"
        phx-value-ref={entry.ref}
      />
    </div>
    <p
      :for={text <- [@error | Enum.map((@upload && upload_errors(@upload)) || [], &reason/1)]}
      :if={text}
      class="lui-agent-prompt-note"
      role="alert"
    >
      {text}
    </p>
    """
  end

  defp reason(nil), do: nil
  defp reason(:too_large), do: Shared.translate("Too large")
  defp reason(:too_many_files), do: Shared.translate("Too many files")
  defp reason(:not_accepted), do: Shared.translate("This kind of file cannot be sent")
  defp reason(_external), do: Shared.translate("The upload failed")

  # LiveView sends nothing with too many files. Without `auto_upload` it is Send that uploads.
  defp waits?(upload) do
    upload_errors(upload) != [] or
      (upload.auto_upload? and Enum.any?(upload.entries, &(&1.valid? and not &1.done?)))
  end

  attr(:id, :string, required: true)
  attr(:upload, :any, required: true)
  attr(:source, :list, required: true)
  attr(:command, :list, required: true)

  defp menus(assigns) do
    ~H"""
    <.menu
      :if={@source != []}
      id={"#{@id}-sources"}
      label={Shared.translate("Sources")}
      hint={Shared.translate("Type to search sources & files")}
    >
      <.row
        :if={@upload}
        id={"#{@id}-attach"}
        name={Shared.translate("Add photos & files")}
        description={Shared.translate("Upload from your computer")}
        data-part="attach"
      >
        <.glyph name="clip" />
      </.row>
      <.row
        :for={{source, i} <- Enum.with_index(@source)}
        id={"#{@id}-source-#{i}"}
        name={source.name}
        description={source[:description]}
        mark={source.inner_block && source}
        connected={source[:connected]}
        phx-click={source[:connected] != true && source[:on_click]}
      />
    </.menu>
    <.menu
      :if={@command != []}
      id={"#{@id}-commands"}
      label={Shared.translate("Commands")}
      hint={Shared.translate("Type to search commands")}
    >
      <.row
        :for={{command, i} <- Enum.with_index(@command)}
        id={"#{@id}-command-#{i}"}
        name={"/#{command.name}"}
        description={command[:description]}
      />
    </.menu>
    """
  end

  attr(:id, :string, required: true)
  attr(:label, :string, required: true)
  attr(:hint, :string, required: true)
  slot(:inner_block, required: true)

  defp menu(assigns) do
    ~H"""
    <div
      id={@id}
      class="lui-agent-prompt-menu lui-agent-glide"
      popover="manual"
      hidden
      phx-mounted={JS.ignore_attributes(["hidden", "style"])}
    >
      <span class="lui-agent-glide-mark" aria-hidden="true"></span>
      <div id={"#{@id}-list"} role="listbox" aria-label={@label}>{render_slot(@inner_block)}</div>
      <p data-part="empty" hidden>{Shared.translate("No results")}</p>
      <p class="lui-agent-prompt-hint">{@hint}</p>
    </div>
    """
  end

  attr(:id, :string, required: true)
  attr(:name, :string, required: true)
  attr(:description, :string, default: nil)
  attr(:mark, :any, default: nil)
  attr(:connected, :boolean, default: nil)
  attr(:rest, :global)
  slot(:inner_block)

  defp row(assigns) do
    ~H"""
    <div
      id={@id}
      role="option"
      aria-selected="false"
      data-glide-row
      data-name={to_string(@name)}
      data-connected={@connected != nil && to_string(@connected)}
      {@rest}
    >
      <span :if={@mark || @inner_block != []} class="lui-agent-prompt-mark" aria-hidden="true">
        {render_slot(@mark || @inner_block)}
      </span>
      <b>{@name}</b>
      <span class="lui-agent-prompt-about">{@description}</span>
      <em :if={@connected != nil}>
        {Shared.translate(if(@connected, do: "Connected", else: "Connect"))}
      </em>
    </div>
    """
  end

  @doc """
  One thing that goes along with the message. `prompt_bar/1` draws its uploads with it, and in
  the `:above` slot it stands for something of yours:

      <.prompt_bar on_send="send" ready={@order != nil}>
        <:above>
          <.prompt_file :if={@order} name={@order.title} on_remove="drop_order" />
        </:above>
      </.prompt_bar>
  """
  attr(:name, :string, required: true, doc: "Name of the file.")
  attr(:progress, :integer, default: nil, doc: "Percent uploaded, while it is on its way.")
  attr(:error, :string, default: nil, doc: "Why it cannot be sent.")

  attr(:on_remove, :any,
    default: nil,
    doc: "Event or `JS` command of the remove button. It gets the `phx-value-*` you pass."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")
  slot(:inner_block, doc: "Replaces the file icon.")

  def prompt_file(assigns) do
    {values, rest} =
      Map.split_with(assigns.rest, fn {name, _} -> to_string(name) =~ ~r/^phx-(value|target)/ end)

    assigns = assign(assigns, values: values, rest: rest)

    ~H"""
    <span class={Class.merge(["lui-agent-file", @class])} data-error={@error && ""} {@rest}>
      <span
        :if={@progress && !@error}
        class="lui-agent-file-progress"
        style={"--p: #{@progress}%"}
        role="progressbar"
        aria-label={Shared.translate("Uploading %{name}", name: @name)}
        aria-valuenow={@progress}
      />
      <%= if !@progress || @error do %>
        {render_slot(@inner_block)}
        <.icon :if={@inner_block == []} name="document" />
      <% end %>
      <span class="lui-agent-file-name">{@name}</span>
      <span :if={@error} class="lui-agent-file-error">{@error}</span>
      <button
        :if={@on_remove}
        type="button"
        aria-label={Shared.translate("Remove %{name}", name: @name)}
        phx-click={@on_remove}
        {@values}
      >
        <.icon name="x-mark" />
      </button>
    </span>
    """
  end

  @doc """
  Which model answers, for the `:tools` of a `prompt_bar/1`. You keep the choice.

      <.model_picker value={@model} on_change="model">
        <:model value="large" description="Flagship" flagship>Large</:model>
        <:model value="small" description="Basic">Small</:model>
      </.model_picker>

  In the LiveView:

      def handle_event("model", %{"model" => model}, socket), do: ...

  With many models, add a search field and tabs. With `levels` people also choose how long the
  model thinks:

      <.model_picker
        value={@model}
        on_change="model"
        search
        levels={[{"Low", "low"}, {"High", "high"}]}
        level={@level}
        on_level="level"
      >
        <:model :for={m <- @models} value={m.id} description={m.price} group={m.provider}>
          {m.name}
        </:model>
      </.model_picker>

  In the LiveView:

      def handle_event("level", %{"level" => level}, socket), do: ...
  """
  attr(:id, :string, default: nil, doc: "Element id. One is generated without it.")
  attr(:value, :string, default: nil, doc: "The model that is used now.")

  attr(:on_change, :any,
    required: true,
    doc: "Event or `JS` command. It gets the `model`."
  )

  attr(:label, :string,
    default: nil,
    doc: "Text of the button. Without it, the name of the model and the level."
  )

  attr(:search, :boolean, default: false, doc: "Show a field that filters the models.")

  attr(:levels, :list,
    default: [],
    doc: "How long it may think: `{label, value}` pairs, or names."
  )

  attr(:level, :string, default: nil, doc: "The level that is used now.")
  attr(:on_level, :any, default: nil, doc: "Event or `JS` command. It gets the `level`.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")

  slot :model, required: true, doc: "One model. Its content is the name." do
    attr(:value, :string, required: true, doc: "What `on_change` gets.")
    attr(:description, :string, doc: "One or two words after the name: a price, a speed.")
    attr(:group, :string, doc: "The tab it is under. Tabs show when there are several.")
    attr(:flagship, :boolean, doc: "A rainbow runs through the prompt bar when it is chosen.")
  end

  slot(:footer, doc: "Under the list: who else the choice is for, a link to the settings.")

  def model_picker(assigns) do
    chosen = Enum.find(assigns.model, &(&1.value == assigns.value))
    groups = assigns.model |> Enum.map(& &1[:group]) |> Enum.uniq() |> Enum.reject(&is_nil/1)

    assigns =
      assigns
      |> Shared.put_id(assigns.id, "models")
      |> assign(chosen: chosen, groups: groups, levels: assigns.levels || [])
      |> assign(:group, (chosen && chosen[:group]) || List.first(groups))
      |> assign(
        :level_name,
        Enum.find_value(assigns.levels || [], &level_name(&1, assigns.level))
      )

    ~H"""
    <%!-- `rest` stays off the popover: a spread there makes LiveView send a new id. --%>
    <div id={@id} class={Class.merge(["lui-agent-models-picker", @class])} {@rest}>
      <.popover id={"#{@id}-popover"} placement="top-start" class="lui-agent-models">
        <.button type="button" size="sm" variant="ghost" class="lui-agent-models-button">
          <span>
            <span class="lui-sr-only">{Shared.translate("Model:")}</span>
            <%= cond do %>
              <% @label -> %>
                {@label}
              <% @chosen -> %>
                {render_slot(@chosen)}{@level_name && " · #{@level_name}"}
              <% true -> %>
                {Shared.translate("Choose a model")}
            <% end %>
          </span>
          <.icon name="chevron-down" />
        </.button>
        <:content>
          <div
            id={"#{@id}-models"}
            phx-hook="LanternAgentModels"
            data-value={@value}
            data-flagship={@chosen && @chosen[:flagship]}
            data-wide={@search || @levels != [] || length(@groups) > 1}
          >
            <%!-- `form=""` keeps these fields out of the prompt's form. --%>
            <div
              :if={@search}
              id={"#{@id}-search"}
              class="lui-agent-models-search"
              phx-update="ignore"
            >
              <input
                type="text"
                form=""
                role="combobox"
                aria-expanded="true"
                aria-controls={"#{@id}-list"}
                aria-autocomplete="list"
                aria-label={Shared.translate("Search models")}
                placeholder={Shared.translate("Search models")}
                autocomplete="off"
              />
            </div>
            <div
              :if={length(@groups) > 1}
              id={"#{@id}-groups-#{:erlang.phash2(@groups)}"}
              phx-update="ignore"
            >
              <.radios
                name={"#{@id}-group"}
                label={Shared.translate("Provider")}
                options={@groups}
                value={@group}
              />
            </div>
            <%!-- Chrome makes what scrolls a tab stop of its own, unless it is told otherwise. --%>
            <div
              id={"#{@id}-list"}
              class="lui-agent-glide"
              role="listbox"
              aria-label={Shared.translate("Models")}
              tabindex={if @search, do: "-1", else: "0"}
            >
              <span class="lui-agent-glide-mark" aria-hidden="true"></span>
              <div
                :for={{model, i} <- Enum.with_index(@model)}
                id={"#{@id}-#{i}"}
                role="option"
                aria-selected={to_string(model.value == @value)}
                data-glide-row
                data-group={length(@groups) > 1 && model[:group]}
                phx-click={@on_change}
                phx-value-model={model.value}
              >
                <b>{render_slot(model)}</b>
                <span>{model[:description]}</span>
              </div>
            </div>
            <p data-part="empty" hidden>{Shared.translate("No results")}</p>
            <.radios
              :if={@levels != []}
              name={"#{@id}-level"}
              label={Shared.translate("Thinking")}
              options={@levels}
              value={@level}
              on_change={@on_level}
            />
            <div :if={@footer != []} class="lui-agent-models-foot">{render_slot(@footer)}</div>
          </div>
        </:content>
      </.popover>
    </div>
    """
  end

  defp level_name({label, value}, value), do: label
  defp level_name(value, value), do: value
  defp level_name(_option, _value), do: nil

  attr(:name, :string, required: true)
  attr(:label, :string, required: true)
  attr(:options, :list, required: true)
  attr(:value, :string, required: true)
  attr(:on_change, :any, default: nil)

  defp radios(assigns) do
    ~H"""
    <div class="lui-agent-models-radios" role="radiogroup" aria-label={@label}>
      <label :for={{label, value} <- Enum.map(@options, &if(is_tuple(&1), do: &1, else: {&1, &1}))}>
        <input
          type="radio"
          form=""
          name={@name}
          value={value}
          checked={value == @value}
          phx-click={@on_change}
          phx-value-level={@on_change && value}
        />
        <span>{label}</span>
      </label>
    </div>
    """
  end

  # What Lantern's icon set does not have, or draws too thin for these small buttons.
  @glyphs %{
    "plus" => "M12 5v14M5 12h14",
    "send" => "M12 19V5M5 12l7-7 7 7",
    "stop" => "M7 7h10v10H7z",
    "microphone" =>
      "M12 2a3 3 0 0 0-3 3v7a3 3 0 0 0 6 0V5a3 3 0 0 0-3-3zM19 10v2a7 7 0 0 1-14 0v-2M12 19v3",
    "clip" =>
      "m21.4 11.05-9.19 9.19a6 6 0 0 1-8.49-8.49l8.57-8.57A4 4 0 1 1 18 8.84l-8.59 8.57a2 2 0 0 1-2.83-2.83l8.49-8.48"
  }
  attr(:name, :string, required: true)

  defp glyph(assigns) do
    assigns = assign(assigns, :path, @glyphs[assigns.name])

    ~H"""
    <svg class="lui-icon" data-glyph={@name} viewBox="0 0 24 24" aria-hidden="true"><path d={@path} /></svg>
    """
  end
end
