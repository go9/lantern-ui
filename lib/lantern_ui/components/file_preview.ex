defmodule LanternUI.Components.FilePreview do
  @moduledoc """
  `file_preview/1` shows what is in a file, on the page of that file: a picture, the first page of
  a PDF, a CSV file as a table, Markdown, or text. Any other kind says that there is no preview.

  Many pictures beside each other are `LanternUI.Components.MediaTile`.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Components.EmptyState
  alias LanternUI.Components.Prose
  alias LanternUI.Components.Table
  alias LanternUI.Shared

  @pictures ~w(avif gif jpeg jpg png svg webp)
  @rows 100

  @doc """
  The end of `name` says what it is. Pictures and PDFs need the address in `src`:

      <.file_preview name="tents.png" src={~p"/files/tents.png"} />
      <.file_preview name="catalogue.pdf" src={@signed_url} />

  Everything else needs the `text`. The start of the file is enough, also when it stops in the
  middle of a line:

      <.file_preview name="prices.csv" text={@start} />

  The first line of a CSV file is its titles, and the table shows the first 100 rows.

  Markdown needs the HTML your app made of it, cleaned, as `prose/1` does. Without it the text
  shows as it is:

      <.file_preview name="guide.md">{Phoenix.HTML.raw(@html)}</.file_preview>

  A PDF is shown by the browser's own viewer. Its address must not answer with
  `content-disposition: attachment`, or the browser downloads it. A browser without a viewer says
  that there is no preview.
  """
  attr(:name, :string, required: true, doc: "Name of the file, such as `guide.md`.")
  attr(:src, :string, default: nil, doc: "Address of a picture or a PDF.")
  attr(:text, :string, default: nil, doc: "The start of the file, for text, CSV and Markdown.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")
  slot(:inner_block, doc: "HTML of a Markdown file.")

  def file_preview(assigns) do
    assigns = assign(assigns, :src, address(assigns.src))
    assigns = assign(assigns, :kind, kind(assigns))

    ~H"""
    <section
      class={Class.merge(["lui-file-preview", @class])}
      data-kind={@kind}
      aria-label={Shared.translate("Preview of %{file}", file: @name)}
      {@rest}
    >
      <img :if={@kind == "picture"} src={@src} alt={@name} />
      <object
        :if={@kind == "pdf"}
        data={"#{@src}#page=1&view=Fit&toolbar=0&navpanes=0"}
        type="application/pdf"
        aria-label={@name}
      >
        <.none name={@name} />
      </object>
      <Prose.prose :if={@kind == "markdown"}>{render_slot(@inner_block)}</Prose.prose>
      <.csv :if={@kind == "csv"} text={@text} />
      <.plain :if={@kind == "text"} text={@text} />
      <.none :if={@kind == "none"} name={@name} />
    </section>
    """
  end

  defp kind(%{name: name, src: src, text: text, inner_block: html}) do
    case ending(name) do
      type when type in @pictures and is_binary(src) -> "picture"
      "pdf" when is_binary(src) -> "pdf"
      type when type in ~w(md markdown) and html != [] -> "markdown"
      type when type in ~w(csv tsv) and is_binary(text) -> "csv"
      _type when is_binary(text) -> "text"
      _type -> "none"
    end
  end

  # A picture may be in its address. Nothing else that is not a link gets through.
  defp address("data:image/" <> _ = src), do: src
  defp address(src), do: Shared.safe_href(src)

  defp ending(name),
    do: (name || "") |> Path.extname() |> String.trim_leading(".") |> String.downcase()

  defp plain(assigns), do: ~H"<pre phx-no-format>{readable(@text)}</pre>"

  defp csv(assigns) do
    {rows, more?} = assigns.text |> readable() |> rows()
    width = rows |> Enum.map(&length/1) |> Enum.max(fn -> 0 end)
    [titles | rows] = for row <- if(rows == [], do: [[]], else: rows), do: pad(row, width)
    assigns = assign(assigns, titles: titles, rows: rows, more?: more?, limit: @rows)

    ~H"""
    <Table.table flush narrow="scroll">
      <Table.table_head>
        <:col :for={title <- @titles}>{title}</:col>
      </Table.table_head>
      <Table.table_body>
        <Table.table_row :for={row <- @rows}>
          <:cell :for={cell <- row}>{cell}</:cell>
        </Table.table_row>
      </Table.table_body>
    </Table.table>
    <p :if={@more?} class="lui-help">{Shared.translate("The first %{count} rows.", count: @limit)}</p>
    """
  end

  defp none(assigns) do
    ~H"""
    <EmptyState.empty_state
      icon="document"
      title={
        if (type = ending(@name)) == "",
          do: Shared.translate("No preview for this file"),
          else: Shared.translate("No preview for %{type} files", type: String.upcase(type))
      }
    >
      {Shared.translate("Download it to open it.")}
    </EmptyState.empty_state>
    """
  end

  # A start that was cut in the middle of a letter, or a file in an old encoding, would close the
  # LiveView: its messages are UTF-8.
  defp readable("\uFEFF" <> text), do: readable(text)

  defp readable(text) do
    case :unicode.characters_to_binary(text) do
      {:incomplete, whole, _rest} -> whole
      {:error, _whole, _rest} -> :unicode.characters_to_binary(text, :latin1)
      whole -> whole
    end
  end

  defp pad(row, width), do: row ++ List.duplicate("", width - length(row))

  # The titles and the first rows, and whether there are more.
  defp rows(text) do
    # What is in quotes says nothing about what is between the fields.
    [first | _] =
      ~r/(\A|[,;\t])"[^"]*+(?:""[^"]*+)*+/
      |> Regex.replace(text, "\\1")
      |> String.split(["\r", "\n"], parts: 2)

    mark = Enum.max_by([",", ";", "\t"], &length(String.split(first, &1)))

    text
    |> read(mark, "", [], [])
    |> Enum.reverse()
    |> Enum.split(@rows + 1)
    |> then(fn {rows, more} -> {rows, more != []} end)
  end

  # `field` is what was read of a field, `row` its fields and `rows` the rows, both last first.
  defp read(_text, _mark, _field, _row, rows) when length(rows) > @rows + 1, do: rows
  defp read("", _mark, "", [], rows), do: rows
  defp read("", _mark, field, row, rows), do: [Enum.reverse([field | row]) | rows]

  defp read("\r\n" <> text, mark, field, row, rows),
    do: read("\n" <> text, mark, field, row, rows)

  defp read(<<end_of_line, text::binary>>, mark, field, row, rows) when end_of_line in ~c"\r\n",
    do:
      read(
        text,
        mark,
        "",
        [],
        if(row == [] and field == "", do: rows, else: [Enum.reverse([field | row]) | rows])
      )

  defp read(<<mark, text::binary>>, <<mark>> = own, field, row, rows),
    do: read(text, own, "", [field | row], rows)

  defp read("\"" <> text, mark, "", row, rows) do
    {field, text} = quoted(text, "")
    read(text, mark, field, row, rows)
  end

  defp read(<<byte, text::binary>>, mark, field, row, rows),
    do: read(text, mark, <<field::binary, byte>>, row, rows)

  defp quoted("\"\"" <> text, field), do: quoted(text, field <> "\"")
  defp quoted("\"" <> text, field), do: {field, text}
  defp quoted("", field), do: {field, ""}
  defp quoted(<<byte, text::binary>>, field), do: quoted(text, <<field::binary, byte>>)
end
