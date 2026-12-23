defmodule LanternUI.Agent.AutomationSentence do
  @moduledoc """
  `automation_sentence/1` is an automation written the way you would say it. The parts it knows
  become tags that can be changed or taken out.
  """
  use Phoenix.Component

  import LanternUI.Components.Button
  import LanternUI.Components.Dropdown
  import LanternUI.Components.Icon
  import LanternUI.Components.Switch

  alias LanternUI.Class
  alias LanternUI.Shared

  @kinds ~w(trigger filter action channel schedule)

  @doc """
  The sentence is one string. A tag in it is the `value` of its option in braces:

      <.automation_sentence value="When {review}, {summarize} every {monday}." on_change="write">
        <:option value="review" label="a review comes in" kind="trigger" after="when" />
        <:option value="summarize" label="summarize it" kind="action" after="," />
        <:option value="monday" label="Monday at 9 am" kind="schedule" after="every" />
      </.automation_sentence>

  As the person writes, it offers the options that go on from there: Tab takes one, the arrows
  go through several, Escape puts them away. `after` is the word that has to come before an
  option. Without it, three letters are enough, or its first sign, as in `#shop`.

  `on_change` gets the new sentence as `%{"value" => value}`. It is yours to check and keep:

      def handle_event("write", %{"value" => value}, socket),
        do: {:noreply, assign(socket, sentence: value)}

  With `on_toggle` there is a button to turn it on, for when it is `ready`, and a switch from then
  on. The event has `%{"enabled" => true}` or `false`:

      <.automation_sentence
        value={@sentence}
        ready={@sentence =~ "{review}"}
        enabled={@enabled}
        on_change="write"
        on_toggle="toggle"
      >
        <:option value="review" label="a review comes in" kind="trigger" after="when">
          <img src={~p"/images/reviews.svg"} alt="" />
        </:option>
      </.automation_sentence>

  When an agent writes it, set `writing` and let `value` grow. What the person has typed stays.
  """
  attr(:id, :string, default: nil, doc: "Element id. One is generated without it.")
  attr(:value, :string, default: nil, doc: "The sentence, with tags as `{value}`.")

  attr(:on_change, :string,
    required: true,
    doc: "Event for every edit, with the new sentence as `value`."
  )

  attr(:title, :string,
    default: nil,
    doc: "Text above the sentence. `New automation` without it."
  )

  attr(:placeholder, :string,
    default: nil,
    doc: "Text while there is no sentence. An example of the form helps most."
  )

  attr(:writing, :boolean,
    default: false,
    doc: "An agent is writing: shows the caret and the options without focus."
  )

  attr(:on_toggle, :string,
    default: nil,
    doc: "Event for on and off, with `enabled`. No button and no switch without it."
  )

  attr(:ready, :boolean, default: true, doc: "Whether it says enough to be turned on.")

  attr(:enabled, :boolean,
    default: nil,
    doc: "Whether it runs. `nil` as long as it has never been turned on."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes. Events go to `phx-target`.")

  slot :option,
    doc: "What can become a tag. A block replaces the icon, with a logo for instance." do
    attr(:value, :string, required: true, doc: "What stands in the sentence, without braces.")
    attr(:label, :string, required: true, doc: "The words the person writes and reads.")

    attr(:kind, :string,
      required: true,
      values: @kinds,
      doc: "What it does. Gives the color and the icon. A tag can change to another of its kind."
    )

    attr(:after, :string, doc: "The word or sign that has to come before it.")
    attr(:description, :string, doc: "A few words at the end of its row. Its kind without them.")
  end

  def automation_sentence(assigns) do
    {parts, tail} = parse(assigns.value || "", assigns.option)

    assigns =
      assigns
      # `id` stays what was given: a menu with an id made from a generated one would be a new one.
      |> Shared.put_id(:root_id, assigns.id, "sentence")
      |> assign(:parts, parts)
      |> assign(:tail, tail)
      |> assign(:title, assigns.title || Shared.translate("New automation"))
      |> assign(
        :placeholder,
        assigns.placeholder || Shared.translate("When something happens, do something…")
      )

    ~H"""
    <div
      id={@root_id}
      class={Class.merge(["lui-agent-card lui-agent-sentence", @class])}
      phx-hook="LanternAgentAutomationSentence"
      data-value={@value}
      data-on-change={@on_change}
      data-on-toggle={@on_toggle}
      data-writing={@writing}
      {@rest}
    >
      <div class="lui-agent-sentence-title">{@title}</div>
      <div class="lui-agent-sentence-line" role="group" aria-label={@title} phx-no-format><span
        class="lui-agent-sentence-parts"
      ><.part
        :for={{part, i} <- Enum.with_index(@parts)}
        :key={part[:key] || i}
        id={part[:key] && @id && "#{@id}-#{part.key}"}
        part={part}
        options={@option}
      /></span><span
        id={"#{@root_id}-editor"}
        class="lui-agent-sentence-editor"
        data-tail={@tail}
        contenteditable="plaintext-only"
        spellcheck="false"
        autocapitalize="off"
        role="combobox"
        aria-label={@title}
        aria-description={@placeholder}
        aria-autocomplete="both"
        aria-expanded="false"
        aria-controls={"#{@root_id}-options"}
        tabindex="0"
        phx-update="ignore"
      >{@tail}</span><i class="lui-agent-sentence-caret"></i><span
        id={"#{@root_id}-ghost"}
        class="lui-agent-sentence-ghost"
        aria-hidden="true"
        phx-update="ignore"
      ></span><span
        :if={@parts == []}
        class="lui-agent-sentence-placeholder"
        aria-hidden="true"
      >{@placeholder}</span></div>
      <div
        id={"#{@root_id}-options"}
        class="lui-agent-sentence-options"
        role="listbox"
        aria-label={Shared.translate("Suggestions")}
        hidden
      >
        <span class="lui-agent-glide-mark"></span>
        <.row :for={{option, i} <- Enum.with_index(@option)} id={@root_id} i={i} option={option} />
      </div>
      <div :if={@on_toggle} class="lui-agent-sentence-foot">
        <span class="lui-agent-sentence-hint" aria-hidden="true">
          {Shared.translate("Tab to complete")}
        </span>
        <%!-- Both are there from the start, so that turning it on sends only what changes. --%>
        <.button
          hidden={@enabled != nil}
          type="button"
          size="sm"
          variant="solid"
          class="lui-agent-btn"
          disabled={@ready == false}
        >
          {Shared.translate("Turn on")}
        </.button>
        <span hidden={@enabled == nil} class="lui-agent-sentence-switch" data-on={@enabled}>
          {Shared.translate(if @enabled, do: "On", else: "Off")}
          <.switch id={@id && "#{@id}-switch"} form="" checked={@enabled} aria-label={@title} />
        </span>
      </div>
    </div>
    """
  end

  attr(:id, :string, required: true)
  attr(:i, :integer, required: true)
  attr(:option, :map, required: true)

  # Of its own, so that a generated id is not sent again with the words.
  defp row(assigns) do
    ~H"""
    <div
      id={"#{@id}-#{@i}"}
      role="option"
      aria-selected="false"
      data-value={@option.value}
      data-after={@option[:after]}
    >
      <.glyph option={@option} />
      <span phx-no-format><b></b>{@option.label}</span>
      <small>{@option[:description] || kind(@option)}</small>
    </div>
    """
  end

  attr(:id, :string, required: true)
  attr(:part, :map, required: true)
  attr(:options, :list, required: true)

  defp part(%{part: %{text: _}} = assigns), do: ~H"<span>{@part.text}</span>"

  defp part(%{part: %{option: option}} = assigns) do
    assigns = assign(assigns, :option, option)

    ~H"""
    <.dropdown id={@id} class="lui-agent-menu lui-agent-sentence-menu">
      <:toggle>
        <button
          type="button"
          class="lui-agent-sentence-tag"
          data-kind={to_string(@option.kind)}
          aria-label={if @option.kind, do: "#{kind(@option)}: #{@option.label}", else: @option.label}
        ><.glyph option={@option} /><span>{@option.label}</span></button>
      </:toggle>
      <.dropdown_header :if={@option.kind}>{kind(@option)}</.dropdown_header>
      <.dropdown_button
        :for={other <- @options}
        :if={other.kind == @option.kind}
        radio
        checked={other.value == @option.value}
        data-tag={@part.n}
        data-to={other.value}
      >
        {other.label}
      </.dropdown_button>
      <.dropdown_separator />
      <.dropdown_button data-tag={@part.n}><.icon name="x-mark" />{Shared.translate("Remove")}</.dropdown_button>
    </.dropdown>
    """
  end

  attr(:option, :map, required: true)

  defp glyph(assigns) do
    ~H"""
    <i data-kind={to_string(@option.kind)}>{if @option[:inner_block], do: render_slot(@option)}</i>
    """
  end

  # Texts and tags, and the text after the last tag, which is the part to write in.
  defp parse(value, options) do
    options = Map.new(options, &{"{#{&1.value}}", &1})

    {parts, _} =
      ~r/\{[^{}]*\}/
      |> Regex.split(value, include_captures: true, trim: true)
      |> Enum.map_reduce(%{}, fn part, seen ->
        case options do
          %{^part => option} -> tag_part(option, seen)
          _ -> {%{text: part}, if(part =~ ~r/^{.*}$/, do: count(seen, :all), else: seen)}
        end
      end)

    {tail, parts} = parts |> Enum.reverse() |> Enum.split_while(& &1[:text])
    {Enum.reverse(parts), tail |> Enum.reverse() |> Enum.map_join(& &1.text)}
  end

  # The key is of its value, so that a tag and its open menu stay when others come and go.
  defp tag_part(%{value: value} = option, seen) do
    key = "tag-#{:erlang.phash2({value, seen[value]})}"
    {%{option: option, n: seen[:all] || 0, key: key}, seen |> count(:all) |> count(value)}
  end

  defp kind(option), do: option.kind |> to_string() |> String.capitalize() |> Shared.translate()

  defp count(seen, key), do: Map.update(seen, key, 1, &(&1 + 1))
end
