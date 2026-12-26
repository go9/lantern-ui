defmodule LanternUI.Components.ListRow do
  @moduledoc """
  `list_rows/1` is a framed box of rows with lines between them, or with `flush` only the rows.
  `list_row/1` is one row: leading glyph, muted id, title, meta, trailing column and buttons.
  `show_more/1` folds the rest.

  The whole row can be a link, a button, or open to what is below it. For rows that people
  sort, filter or page through, use `data_table`; for columns, `table`.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Components.Icon
  alias LanternUI.Shared
  alias Phoenix.LiveView.JS

  @link_attrs ~w(download target rel)a

  @doc """
  The box around the rows. `:empty` shows while there are none, also in a stream:

      <.list_rows id="keys" label="Keys">
        <.list_row :for={key <- @keys} title={key.name}>
          <:note><code>{key.prefix}</code></:note>
          <:actions><.button size="xs" variant="ghost" phx-click="revoke">Revoke</.button></:actions>
        </.list_row>
        <:empty>No keys yet.</:empty>
      </.list_rows>

  A list with one row is a box with text at the left and a control at the right:

      <.list_rows color="danger">
        <.list_row title="Delete the project">
          <:line>Its files go with it.</:line>
          <:actions><.button color="danger">Delete</.button></:actions>
        </.list_row>
      </.list_rows>

  With `flush` the rows stand on the page itself, without a border or a fill, and line up with the
  heading above them. Under the pointer a row gets a fill, which goes out 0.75rem at both sides.
  `columns={2}` puts two beside each other where there is room:

      <.list_rows flush columns={2} label="Integrations">
        <.list_row :for={app <- @apps} title={app.name} description={app.text} navigate={app.path}>
          <:leading><.avatar flush size="sm"><img src={app.logo_url} alt="" /></.avatar></:leading>
        </.list_row>
      </.list_rows>
  """
  attr(:id, :string, default: nil, doc: "DOM id.")
  attr(:label, :string, default: nil, doc: "Name for screen readers, without a heading above it.")

  attr(:size, :string,
    default: "md",
    values: ~w(sm md lg),
    doc: "Least height of a row: 36px, 40px or 44px."
  )

  attr(:wrap, :boolean,
    default: false,
    doc: "Titles and the lines under them go on to a next line, instead of ending in …."
  )

  attr(:color, :string,
    default: "neutral",
    values: ~w(neutral danger),
    doc: "`danger` for a box with what destroys things."
  )

  attr(:flush, :boolean,
    default: false,
    doc:
      "No border and no fill, only the lines between rows. A row gets a fill under the pointer."
  )

  attr(:columns, :integer,
    default: 1,
    values: [1, 2],
    doc: "With `flush`: rows beside each other, in a list of at least 48rem."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")

  attr(:rest, :global,
    include: ~w(phx-update),
    doc: "HTML attributes for the element that holds the rows."
  )

  slot(:inner_block, required: true, doc: "`list_row/1`s, or `div`s of your own.")
  slot(:empty, doc: "One quiet line while there are no rows.")
  slot(:footer, doc: "Under the rows, such as a button that loads more. It takes the full width.")

  def list_rows(assigns) do
    ~H"""
    <div
      class={Class.merge(["lui-list", @class])}
      data-size={@size || "md"}
      data-wrap={@wrap}
      data-color={@color || "neutral"}
      data-flush={@flush}
      data-columns={@columns}
    >
      <div id={@id} class="lui-list-rows" role={@label && "group"} aria-label={@label} {@rest}>
        {render_slot(@inner_block)}
      </div>
      <div :if={@empty != []} class="lui-list-empty">{render_slot(@empty)}</div>
      <div :if={@footer != []} class="lui-list-footer">{render_slot(@footer)}</div>
    </div>
    """
  end

  @doc """
  A row is a link with `navigate`, `patch` or `href`, a button with `phx-click`, and a plain
  `div` without them.

      <.list_row identifier="#241" title="Export times out" navigate="/tickets/241">
        <:leading><.status_glyph status="in_progress" /></:leading>
        <:meta><.badge size="sm">api</.badge></:meta>
        <:trailing>24 Dec</:trailing>
      </.list_row>

  Buttons, links and switches go in `:actions`. They work beside the link of the row, which still
  covers all the rest of it:

      <.list_row title="Priya Shah" description="priya@example.com" navigate="/people/1">
        <:actions><.button size="icon-xs" variant="ghost" label="Remove"><.icon name="trash" /></.button></:actions>
      </.list_row>

  With `:content` the row opens to it. It stays as people left it when the page changes. Give each
  one an `id`, or a new row above takes its place. A link is then on the title only:

      <.list_row :for={q <- @questions} id={"question-\#{q.id}"} title={q.text} open={q.new?}>
        <:trailing>3 h</:trailing>
        <:content>{q.answer}</:content>
      </.list_row>

  `pressed` is for picking: a box in front shows whether the row is taken.

      <.list_row title="Frankfurt" pressed={true} phx-click="pick" phx-value-id="fra" />

  `selected` marks the row whose record is open beside the list, `parent` says where the item
  belongs, and `inactive` is for what is over, such as a key that no longer works:

      <.list_row parent="Billing" title="Retry failed refunds" selected />
      <.list_row title="Old key" inactive />
  """
  attr(:title, :string,
    required: true,
    doc: "Primary line. It ends in … when too long, unless the list has `wrap`."
  )

  attr(:identifier, :string, default: nil, doc: "Muted mono id before the title, such as `#241`.")
  attr(:parent, :string, default: nil, doc: "Shown muted before the title, followed by ›.")
  attr(:description, :string, default: nil, doc: "Second line under the title.")
  attr(:selected, :boolean, default: false, doc: "Tints the row and sets `aria-current`.")

  attr(:pressed, :boolean,
    default: nil,
    doc: "Whether the row is picked, with `phx-click`. Leave it out otherwise."
  )

  attr(:inactive, :boolean, default: false, doc: "Greys the row and strikes the title through.")

  attr(:color, :string,
    default: "neutral",
    values: ~w(neutral danger),
    doc: "Color of the title. The text has to say what is wrong."
  )

  attr(:open, :boolean,
    default: false,
    doc: "Start open, with `:content`. After that it belongs to the reader."
  )

  attr(:navigate, :string, default: nil, doc: "Go to another LiveView.")
  attr(:patch, :string, default: nil, doc: "Change the URL of this LiveView.")
  attr(:href, :string, default: nil, doc: "Load a page, here or on another site.")
  attr(:class, :any, default: nil, doc: "Extra classes.")

  attr(:rest, :global,
    include: ~w(download target rel name value disabled),
    doc: "HTML and `phx-*` attributes for the row."
  )

  slot(:leading, doc: "Glyph or avatar before the id.")
  slot(:note, doc: "Muted text after the title on the same line.")
  slot(:line, doc: "A muted line under the title that can hold markup.")
  slot(:meta, doc: "Tags or counts before the trailing column.")
  slot(:trailing, doc: "Last column, such as a date or an assignee.")
  slot(:actions, doc: "Buttons, links or a switch at the end.")
  slot(:content, doc: "What the row opens to.")

  def list_row(assigns) do
    link? = !!(assigns.navigate || assigns.patch || assigns.href)

    assigns =
      assign(assigns,
        link?: link?,
        button?: !link? && !!assigns.rest[:"phx-click"],
        class: Class.merge(["lui-list-row", assigns.class]),
        state: [
          "data-selected": assigns.selected || nil,
          "data-lines": (assigns.description || assigns.line != []) && "2",
          "data-inactive": assigns.inactive || nil,
          "data-color": assigns.color == "danger" && "danger"
        ]
      )

    row(assigns)
  end

  # What can be pressed may not be inside a `<summary>`, so that lies behind the row here.
  defp row(%{content: [_ | _]} = assigns) when assigns.link? or assigns.actions != [] do
    {link, around} = Map.split(assigns.rest, if(assigns.link?, do: @link_attrs, else: []))
    assigns = assign(assigns, control: link, around: around)

    ~H"""
    <div class="lui-list-fold" {@around}>
      <div class={@class} aria-current={@selected && !@link? && "true"} {@state}>
        {content(assigns)}
        <span :if={@actions != []} class="lui-list-row-action">{render_slot(@actions)}</span>
        <Icon.icon name="chevron-down" class="lui-list-row-chevron" />
      </div>
      <details open={@open} phx-mounted={JS.ignore_attributes("open")}>
        <summary aria-label={@title}></summary>
        <div class="lui-list-row-body">{render_slot(@content)}</div>
      </details>
    </div>
    """
  end

  defp row(%{content: [_ | _]} = assigns) do
    ~H"""
    <details
      class="lui-list-fold"
      open={@open}
      phx-mounted={JS.ignore_attributes("open")}
      {@rest}
    >
      <summary class={@class} aria-current={@selected && "true"} {@state}>
        {content(assigns)}
        <Icon.icon name="chevron-down" class="lui-list-row-chevron" />
      </summary>
      <div class="lui-list-row-body">{render_slot(@content)}</div>
    </details>
    """
  end

  # The link or button lies over the row, so other controls can stand beside it.
  defp row(%{actions: [_ | _]} = assigns) do
    {control, around} =
      Map.split_with(assigns.rest, fn {name, _} ->
        name in @link_attrs or name in [:name, :value, :disabled] or
          String.starts_with?(to_string(name), "phx-")
      end)

    assigns = assign(assigns, control: control, around: around)

    ~H"""
    <div
      class={@class}
      aria-current={@selected && !@link? && !@button? && "true"}
      {@state}
      {if @link? or @button?, do: @around, else: @rest}
    >
      {content(assigns)}
      <span class="lui-list-row-action">{render_slot(@actions)}</span>
    </div>
    """
  end

  defp row(assigns) do
    ~H"""
    <.link
      :if={@link?}
      class={@class}
      aria-current={@selected && "true"}
      navigate={@navigate}
      patch={@patch}
      href={@href}
      {@state}
      {@rest}
    >
      {content(assigns)}
    </.link>
    <button
      :if={@button?}
      type="button"
      class={@class}
      aria-current={@selected && "true"}
      aria-pressed={pressed(@pressed)}
      {@state}
      {@rest}
    >
      {content(assigns)}
    </button>
    <div
      :if={!@link? && !@button?}
      class={@class}
      aria-current={@selected && "true"}
      {@state}
      {@rest}
    >
      {content(assigns)}
    </div>
    """
  end

  defp content(assigns) do
    ~H"""
    <span :if={@pressed != nil} class="lui-list-row-check" data-checked={@pressed} aria-hidden="true">
      <Icon.icon name="check" />
    </span>
    <span :if={@leading != []} class="lui-list-row-leading">{render_slot(@leading)}</span>
    <span :if={@identifier} class="lui-list-row-id">{@identifier}</span>
    <span class="lui-list-row-title">
      <span class="lui-list-row-line">
        <span :if={@parent} class="lui-list-row-parent">{@parent} ›</span>
        {name(assigns)}
        <span :if={@note != []} class="lui-list-row-note">{render_slot(@note)}</span>
      </span>
      <span :if={@description} class="lui-list-row-subtitle">{@description}</span>
      <span :if={@line != []} class="lui-list-row-subtitle">{render_slot(@line)}</span>
    </span>
    <span :if={@meta != []} class="lui-list-row-meta">{render_slot(@meta)}</span>
    <span :if={@trailing != []} class="lui-list-row-trailing">{render_slot(@trailing)}</span>
    """
  end

  defp name(%{control: control, link?: true} = assigns) when is_map(control) do
    ~H"""
    <.link
      class={["lui-list-row-name", @content == [] && "lui-list-row-cover"]}
      aria-current={@selected && "true"}
      navigate={@navigate}
      patch={@patch}
      href={@href}
      {@control}
    >{@title}</.link>
    """
  end

  defp name(%{control: control, button?: true, content: []} = assigns) when is_map(control) do
    ~H"""
    <button
      type="button"
      class="lui-list-row-name lui-list-row-cover"
      aria-current={@selected && "true"}
      aria-pressed={pressed(@pressed)}
      {@control}
    >{@title}</button>
    """
  end

  defp name(assigns), do: ~H|<span class="lui-list-row-name">{@title}</span>|

  defp pressed(nil), do: nil
  defp pressed(on), do: to_string(on)

  @doc """
  The rest of a list behind one press. The server sends all of it, the browser opens it:

      <.list_rows label="Regions">
        <.list_row :for={name <- Enum.take(@regions, 5)} title={name} />
        <.show_more :if={length(@regions) > 5} label={"\#{length(@regions) - 5} more"}>
          <.list_row :for={name <- Enum.drop(@regions, 5)} title={name} />
        </.show_more>
      </.list_rows>

  It works around any content. When the server has to fetch more, put a button in the `:footer`
  of the list instead.
  """
  attr(:label, :string, required: true, doc: "What is hidden, such as \"5 more\".")

  attr(:less_label, :string,
    default: nil,
    doc: "The same button while all is shown. Without it: `Show less`."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML attributes.")
  slot(:inner_block, required: true, doc: "What it shows.")

  def show_more(assigns) do
    ~H"""
    <details
      class={Class.merge(["lui-show-more", @class])}
      phx-mounted={JS.ignore_attributes("open")}
      {@rest}
    >
      <summary>
        <span>{@label}</span><span>{@less_label || Shared.translate("Show less")}</span>
      </summary>
      {render_slot(@inner_block)}
    </details>
    """
  end
end
