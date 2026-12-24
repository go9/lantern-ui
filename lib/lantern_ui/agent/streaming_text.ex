defmodule LanternUI.Agent.StreamingText do
  @moduledoc """
  An answer that types itself out while the agent writes it, with its sources and what to ask
  next. `citation/1` names a source inside the text, and `sent_message/1` is the message it
  answers.
  """
  use Phoenix.Component

  import LanternUI.Components.Icon

  alias LanternUI.Agent.Parts
  alias LanternUI.Class
  alias LanternUI.Components.Button
  alias LanternUI.Shared
  alias Phoenix.LiveView.JS

  @doc """
  Render all the text there is so far, and set `streaming` while more may come.

      <.streaming_text id={"answer-\#{@answer.id}"} streaming={@answer.streaming} on_retry="retry">
        <p>{@answer.text}</p>
      </.streaming_text>

  The browser shows the new words one by one and goes faster when many wait. The actions, the
  sources and the follow-ups appear when the last word is there. Text that has nothing in common
  with the text before, or no text at all, starts it again. Without `streaming` the text is just
  there.

  Its text is 15px, and so is a message. `--lantern-answer-text` sets another size for both:

      :root { --lantern-answer-text: 0.875rem; }

  ## Markdown

  Turn the Markdown into HTML in your app, for instance with [MDEx](https://hexdocs.pm/mdex):

      def markdown(text) do
        text
        |> MDEx.to_html!(
          auto_close: true,
          extension: [table: true],
          sanitize: Keyword.put(MDEx.Document.default_sanitize_options(), :rm_tags, ["img"])
        )
        |> Phoenix.HTML.raw()
      end

  `auto_close` closes bold text, code and links that are not finished yet, so no loose `**` shows
  up. Never leave out `sanitize`: a model repeats what it has read, and that can be a script. An
  image is taken out, because loading it can send what the model knows to its address.

      <.streaming_text id="answer" streaming={@streaming} copy_text={@text}>
        {Phoenix.HTML.raw(@html)}
      </.streaming_text>

  Every change sends the whole answer. Collect the words for about 100 ms before you assign them.

  ## Sources and follow-ups

      <.streaming_text id="answer" on_feedback="rate" feedback={@feedback}>
        <p>Pistachio grows fastest.</p>
        <:source title="Scoop Data" href="https://scoopdata.io" image={~p"/images/scoop.svg"} />
        <:follow_up on_click={JS.push("ask", value: %{text: "What sells in winter?"})}>
          What sells in winter?
        </:follow_up>
      </.streaming_text>

  When the text cites by number, such as `[2]`, give each source its `number`. It takes the place
  of the icon. Without sources nothing shows:

      <.streaming_text id="answer">
        <p>{@answer.text}</p>
        <:source :for={s <- @answer.sources} number={s.number} title={s.file} navigate={s.path} />
      </.streaming_text>
  """
  attr(:id, :string, default: nil, doc: "Element id. One is generated without it.")

  attr(:streaming, :boolean,
    default: false,
    doc: "More text may come. Keep it on until the last word."
  )

  attr(:copy_text, :string,
    default: nil,
    doc: "What the copy button copies, such as the Markdown. Without it, the text as shown."
  )

  attr(:on_retry, :any, default: nil, doc: "Event or `JS` command that answers again.")

  attr(:on_feedback, :any,
    default: nil,
    doc:
      "Event or `JS` command of the two thumbs. It gets `%{\"feedback\" => \"up\" | \"down\"}`."
  )

  attr(:feedback, :string, default: nil, values: [nil, "up", "down"], doc: "The chosen thumb.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")
  slot(:inner_block, required: true, doc: "The answer so far.")

  slot :source,
    doc: "A page or a file the answer is based on. Three show their mark, all are in the list." do
    attr(:title, :string, required: true, doc: "Name of the page or the site.")
    attr(:href, :string, doc: "Address of the page. It opens in a new tab.")
    attr(:navigate, :string, doc: "A page of your app instead of `href`.")
    attr(:patch, :string, doc: "As `navigate`, within the same LiveView.")
    attr(:number, :integer, doc: "How the text cites it, such as `2` for `[2]`.")

    attr(:image, :string,
      doc: "URL of the site's icon. Without it: the `number`, or the first letter of the title."
    )
  end

  slot :follow_up, doc: "Something to ask next." do
    attr(:on_click, :any, doc: "Event or `JS` command that asks it.")
  end

  def streaming_text(assigns) do
    assigns = Shared.put_id(assigns, assigns.id, "answer")

    ~H"""
    <div
      id={@id}
      class={Class.merge(["lui-agent-answer", @class])}
      phx-hook="LanternAgentAnswer"
      phx-mounted={JS.ignore_attributes("data-typing")}
      data-streaming={@streaming}
      {@rest}
    >
      <div
        id={"#{@id}-text"}
        class="lui-agent-answer-text"
        aria-busy={@streaming && "true"}
        data-lui-copy={@copy_text}
      >
        {render_slot(@inner_block)}
      </div>
      <span class="lui-sr-only" role="status" data-ready={Shared.translate("The answer is ready")}>{if @streaming,
        do: Shared.translate("Writing the answer")}</span>
      <div class="lui-agent-answer-row lui-agent-answer-after">
        <Parts.copy id={"#{@id}-copy"} label={Shared.translate("Copy")} from={"#{@id}-text"} />
        <Button.button
          :if={@on_retry}
          type="button"
          size="icon-xs"
          variant="ghost"
          aria-label={Shared.translate("Answer again")}
          title={Shared.translate("Answer again")}
          phx-click={@on_retry}
        >
          <.icon name="arrow-path" />
        </Button.button>
        <Button.button
          :for={{value, label, icon} <- thumbs()}
          :if={@on_feedback}
          type="button"
          size="icon-xs"
          variant="ghost"
          aria-label={label}
          title={label}
          pressed={@feedback == value}
          phx-click={@on_feedback}
          phx-value-feedback={value}
        >
          <.icon name={icon} />
        </Button.button>
        <button
          :if={@source != []}
          type="button"
          class="lui-agent-answer-sources"
          aria-expanded="false"
          aria-controls={"#{@id}-sources"}
          phx-click={Parts.toggle("#{@id}-sources")}
        >
          <span class="lui-agent-answer-stack" aria-hidden="true">
            <.mark :for={source <- Enum.take(@source, 3)} source={source} />
          </span>
          {sources(length(@source))}
        </button>
      </div>
      <Parts.reveal :if={@source != []} id={"#{@id}-sources"} open={false}>
        <ul class="lui-agent-answer-list" role="list" aria-label={Shared.translate("Sources")}>
          <li :for={source <- @source}>
            <Parts.source_link from={source}>
              <.mark source={source} />
              <span class="lui-agent-answer-title">{source.title}</span>
              <span :if={source[:href] && Parts.link_to(source) != []} class="lui-agent-answer-host">{host(
                source.href
              )}</span>
            </Parts.source_link>
          </li>
        </ul>
      </Parts.reveal>
      <div :if={@follow_up != []} class="lui-agent-answer-next lui-agent-answer-after">
        <p id={"#{@id}-next"}>{Shared.translate("Follow-ups")}</p>
        <ul role="list" aria-labelledby={"#{@id}-next"}>
          <li :for={{follow_up, i} <- Enum.with_index(@follow_up)} style={"--i: #{min(i, 3)}"}>
            <button type="button" phx-click={follow_up[:on_click]}>
              <.icon name="arrow-turn-down-right" />{render_slot(follow_up)}
            </button>
          </li>
        </ul>
      </div>
    </div>
    """
  end

  defp thumbs do
    [
      {"up", Shared.translate("Good answer"), "hand-thumb-up"},
      {"down", Shared.translate("Bad answer"), "hand-thumb-down"}
    ]
  end

  defp sources(1), do: Shared.translate("1 source")
  defp sources(count), do: Shared.translate("%{count} sources", count: count)

  defp host(nil), do: nil
  defp host(href), do: String.replace_prefix(URI.parse(href).host || href, "www.", "")

  attr(:source, :map, required: true)

  defp mark(assigns) do
    ~H"""
    <.site :if={@source[:image] && !@source[:number]} image={@source.image} />
    <span
      :if={@source[:number] || !@source[:image]}
      class="lui-agent-site"
      data-long={(@source[:number] || 0) > 9}
      aria-hidden={!@source[:number] && "true"}
    >{@source[:number] || letter(@source.title)}</span>
    """
  end

  # A letter is only a mark: the title is beside it.
  defp letter(title), do: title |> to_string() |> String.trim() |> String.first() |> to_string()

  attr(:image, :string, default: nil)

  defp site(assigns) do
    ~H"""
    <img :if={@image} src={@image} alt="" class="lui-agent-site" />
    <.icon :if={!@image} name="globe-alt" class="lui-agent-site" />
    """
  end

  @doc """
  Names a source right where the text uses it.

      <p>
        Sales are up 23%.
        <.citation href="https://scoopdata.io/2026" image={~p"/images/scoop.svg"} />
      </p>
  """
  attr(:href, :string, default: nil, doc: "Address of the page. It opens in a new tab.")
  attr(:navigate, :string, default: nil, doc: "A page of your app instead of `href`.")
  attr(:patch, :string, default: nil, doc: "As `navigate`, within the same LiveView.")
  attr(:image, :string, default: nil, doc: "URL of the site's icon. A globe without it.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")
  slot(:inner_block, doc: "The name to show. The site without it, such as `scoopdata.io`.")

  def citation(assigns) do
    assigns = assign(assigns, :site, host(assigns.href || assigns.navigate || assigns.patch))

    ~H"""
    <Parts.source_link
      :if={@site || @inner_block != []}
      from={assigns}
      class={Class.merge(["lui-agent-citation", @class])}
      {@rest}
    ><.site image={@image} />{render_slot(@inner_block) || @site}</Parts.source_link>
    """
  end

  @doc """
  What the person wrote, with buttons to copy it and to change it and send it again. They appear
  on hover and focus, and are always there on touch.

      <.sent_message
        id={"message-\#{@message.id}"}
        text={@message.text}
        on_edit={JS.push("resend", value: %{id: @message.id})}
      />

  Your event gets the new text as `%{"text" => text}`. Set the message to it and stream a new
  answer. Enter sends, Shift+Enter starts a new line and Escape gives up. What the person types
  stays when the server sends an update. It has a form, so do not put it inside another one.
  """
  attr(:id, :string, default: nil, doc: "Element id. One is generated without it.")
  attr(:text, :string, required: true, doc: "The message. Its line breaks are kept.")

  attr(:on_edit, :any,
    default: nil,
    doc: "Event or `JS` command that gets the changed text. Without it there is no edit button."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")

  def sent_message(assigns) do
    assigns = Shared.put_id(assigns, assigns.id, "sent")

    ~H"""
    <div
      id={@id}
      class={Class.merge(["lui-agent-sent", @class])}
      phx-hook="LanternAgentSent"
      phx-mounted={JS.ignore_attributes("data-editing")}
      {@rest}
    >
      <p id={"#{@id}-text"} class="lui-agent-sent-text" phx-no-format>{@text}</p>
      <div class="lui-agent-answer-row">
        <Parts.copy id={"#{@id}-copy"} label={Shared.translate("Copy")} from={"#{@id}-text"} />
        <Button.button
          :if={@on_edit}
          type="button"
          size="icon-xs"
          variant="ghost"
          aria-label={Shared.translate("Edit")}
          title={Shared.translate("Edit")}
          data-edit
        >
          <.icon name="pencil-square" />
        </Button.button>
      </div>
      <form :if={@on_edit} id={"#{@id}-form"} phx-submit={@on_edit}>
        <textarea
          id={"#{@id}-input"}
          name="text"
          rows="1"
          required
          aria-label={Shared.translate("Edit your message")}
          phx-update="ignore"
        ></textarea>
        <div class="lui-agent-answer-row">
          <Button.button type="reset" size="sm" variant="ghost" class="lui-agent-btn">{Shared.translate(
            "Cancel"
          )}</Button.button>
          <Button.button size="sm" variant="solid" class="lui-agent-btn">{Shared.translate("Send")}</Button.button>
        </div>
      </form>
    </div>
    """
  end
end
