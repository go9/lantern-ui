defmodule LanternUI.Agent.CodeBlock do
  @moduledoc """
  `code_block/1` shows code with line numbers, or what changed in it line by line and word by
  word.
  """
  use Phoenix.Component

  import LanternUI.Components.Icon

  alias LanternUI.Agent.Parts
  alias LanternUI.Class
  alias LanternUI.Shared
  alias Phoenix.LiveView.JS

  @doc """
  Give it the code, and it draws the lines. `code` may grow while the agent writes.

      <.code_block filename="churn.ts" code={@code} />

  With `old` it shows the difference, and `old=""` is a new file. All lines are there, also those
  that stay the same. For a few changes in a long file use `diff_viewer/1`, which folds the rest
  up. When several hundred lines changed, you see the old block and then the new one.

      <.code_block filename="churn.ts" old={@before} code={@code} />

  Colors come from the server or not at all. `highlight` is a function that splits code into
  tokens, `{type, meta, text}`. Every [Makeup](https://hexdocs.pm/makeup) lexer is one, such as
  `&Makeup.Lexers.ElixirLexer.lex/1`. Keywords, strings, numbers, functions and comments get a
  color.

      <.code_block filename="order.ex" code={@code} highlight={@lexer} />

  A long text can start folded, and people can save it as a file:

      <.code_block filename="GUIDE.md" code={@text} numbers={false} open={false} download />
  """
  attr(:id, :string, default: nil, doc: "Element id. One is generated without it.")
  attr(:code, :string, required: true, doc: "The code, or the new code next to `old`.")
  attr(:old, :string, default: nil, doc: "The code before the change. It turns this into a diff.")
  attr(:filename, :string, default: nil, doc: "Name of the file. `Code` without it.")

  attr(:highlight, :any,
    default: nil,
    doc: "Function that takes code and returns `{type, meta, text}` tokens."
  )

  attr(:numbers, :boolean, default: true, doc: "`false` leaves out the line numbers, for text.")
  attr(:download, :boolean, default: false, doc: "A button that saves it as `filename`.")

  attr(:open, :boolean,
    default: true,
    doc: "`false` shows only the first lines of a long one, and a button for the rest."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")

  def code_block(assigns) do
    rows =
      if assigns.old,
        do: diff(assigns.old, assigns.code, assigns.highlight),
        else: assigns.code |> lines(assigns.highlight) |> numbered() |> take(nil)

    assigns =
      assigns
      |> Shared.put_id(assigns.id, "code")
      |> assign(rows: rows, digits: rows |> length() |> to_string() |> String.length())
      |> assign(added: Enum.count(rows, &(elem(&1, 0) == "add")))
      |> assign(removed: Enum.count(rows, &(elem(&1, 0) == "del")))
      # What does not fit in the 16rem of the style sheet.
      |> assign(
        long?: assigns.open == false && (length(rows) > 13 or byte_size(assigns.code) > 900)
      )

    ~H"""
    <figure
      id={@id}
      class={Class.merge(["lui-agent-card lui-agent-code", @class])}
      data-plain={@numbers == false}
      {@rest}
    >
      <figcaption>
        <.icon name="code-bracket" /><span>{@filename || Shared.translate("Code")}</span>
        <span :if={@old} class="lui-agent-code-count">
          <ins>+{@added}<span class="lui-sr-only">{" " <> Shared.translate("added")}</span></ins>
          <del>−{@removed}<span class="lui-sr-only">{" " <> Shared.translate("removed")}</span></del>
        </span>
        <Parts.copy
          :if={@download}
          id={"#{@id}-download"}
          label={Shared.translate("Download")}
          from={"#{@id}-lines"}
          download={@filename || "code.txt"}
        />
        <Parts.copy
          :if={!@old}
          id={"#{@id}-copy"}
          label={Shared.translate("Copy code")}
          from={"#{@id}-lines"}
        >
          <span>{Shared.translate("Copy")}</span><span>{Shared.translate("Copied")}</span>
        </Parts.copy>
      </figcaption>
      <pre id={"#{@id}-lines"} style={"--digits: #{@digits}"} phx-no-format><code
        :for={{kind, number, line} <- @rows}
        data-n={number}
        data-kind={kind}
      ><span :if={kind} class="lui-sr-only">{Shared.translate(if kind == "add", do: "Added", else: "Removed")}: </span><span
        :for={{type, changed?, text} <- line}
        data-type={type}
        data-changed={changed?}
      >{text}</span>{"\n"}</code></pre>
      <button
        :if={@long?}
        type="button"
        class="lui-agent-code-more"
        aria-expanded="false"
        aria-controls={"#{@id}-lines"}
        phx-click={JS.toggle_attribute({"aria-expanded", "true", "false"})}
        phx-mounted={JS.ignore_attributes("aria-expanded")}
      >
        <span>{Shared.translate("Show all")}</span><span>{Shared.translate("Show less")}</span>
      </button>
    </figure>
    """
  end

  # A line is a list of `{type, changed?, text}`.
  defp lines(code, highlight) do
    tokens =
      if highlight,
        do: for({type, _meta, text} <- highlight.(code), do: {type(type), to_text(text)}),
        else: [{nil, code}]

    {line, lines} =
      Enum.reduce(tokens, {[], []}, fn {type, text}, {line, lines} ->
        [first | rest] = String.split(text, ~r/\r?\n/)

        Enum.reduce(rest, {[{type, false, first} | line], lines}, fn part, {line, lines} ->
          {[{type, false, part}], [line | lines]}
        end)
      end)

    lines = Enum.map([line | lines], &(&1 |> Enum.reverse() |> merge()))
    # A file ends in a line break. That is not one more line.
    lines = if match?([[], _ | _], lines), do: tl(lines), else: lines
    Enum.reverse(lines)
  end

  defp to_text(text), do: IO.chardata_to_string(text)

  # Makeup has some 60 types, such as `:string_symbol` and `:number_integer`.
  defp type(type) do
    name = to_string(type)

    Enum.find_value(
      [
        {"keyword", ~w(keyword)},
        {"value", ~w(string number)},
        {"function", ~w(name_function function)},
        {"comment", ~w(comment)}
      ],
      fn {kind, prefixes} -> String.starts_with?(name, prefixes) && kind end
    )
  end

  # Joins neighbours that look the same, and drops empty ones.
  defp merge(parts) do
    parts
    |> Enum.reject(fn {_, _, text} -> text == "" end)
    |> Enum.chunk_by(fn {type, changed?, _} -> {type, changed?} end)
    |> Enum.map(fn [{type, changed?, _} | _] = same ->
      {type, changed?, Enum.map_join(same, &elem(&1, 2))}
    end)
  end

  # How long a comparison may take, as the square of the number of parts in it: about 20 ms.
  @limit 300_000

  # Compares the text only: a quote further up can change the type of a line that stays the same.
  defp diff(old, new, highlight) do
    [old, new] = for code <- [old, new], do: if(code == "", do: [], else: lines(code, highlight))

    [old_text, new_text] =
      for lines <- [old, new],
          do: Enum.map(lines, &Enum.map_join(&1, fn {_, _, text} -> text end))

    {runs, _, _} =
      old_text
      |> compare(new_text, @limit)
      |> Enum.reduce({[], numbered(old), numbered(new)}, fn {change, lines}, {runs, old, new} ->
        n = length(lines)
        {old_run, old_rest} = Enum.split(old, n)
        {new_run, new_rest} = Enum.split(new, n)

        case change do
          :eq -> {[take(new_run, nil) | runs], old_rest, new_rest}
          :del -> {[take(old_run, "del") | runs], old_rest, new}
          :ins -> {[take(new_run, "add") | runs], old, new_rest}
        end
      end)

    mark_words(Enum.reverse(runs), div(@limit, max(min(length(old), length(new)), 1)))
  end

  # The script of `List.myers_difference/2`. Between the first and the last difference it is only
  # "all of this became all of that" when a closer look would take too long.
  defp compare(old, new, limit) do
    {top, old, new} = same(old, new, [])
    {bottom, old, new} = same(Enum.reverse(old), Enum.reverse(new), [])
    [old, new] = [Enum.reverse(old), Enum.reverse(new)]
    size = length(old) + length(new)
    fine? = size * size <= limit
    middle = if fine?, do: List.myers_difference(old, new), else: [del: old, ins: new]
    [eq: Enum.reverse(top)] ++ middle ++ [eq: bottom]
  end

  defp same([part | old], [part | new], same), do: same(old, new, [part | same])
  defp same(old, new, same), do: {same, old, new}

  defp numbered(lines), do: Enum.with_index(lines, 1)
  defp take(lines, kind), do: for({line, i} <- lines, do: {kind, i, line})

  # A removed line and the added line in its place show which words changed.
  defp mark_words([[{"del", _, _} | _] = removed, [{"add", _, _} | _] = added | rest], limit) do
    pairs = Enum.zip_with(removed, added, fn {_, _, a}, {_, _, b} -> words(a, b, limit) end)

    mark(removed, Enum.map(pairs, &elem(&1, 0))) ++
      mark(added, Enum.map(pairs, &elem(&1, 1))) ++ mark_words(rest, limit)
  end

  defp mark_words([rows | rest], limit), do: rows ++ mark_words(rest, limit)
  defp mark_words([], _), do: []

  defp mark([{kind, n, _} | rows], [line | lines]), do: [{kind, n, line} | mark(rows, lines)]
  defp mark(rows, []), do: rows

  # Lines that have little in common are new, not changed.
  defp words(old, new, limit) do
    [a, b] = for line <- [old, new], do: Enum.flat_map(line, &split_words/1)
    script = compare(a, b, limit)
    same = for {:eq, words} <- script, {_, _, text} <- words, reduce: 0, do: (n -> n + size(text))
    all = for {_, _, text} <- a ++ b, reduce: 0, do: (n -> n + size(text))

    if same * 4 < all do
      {old, new}
    else
      {side(script, :del), side(script, :ins)}
    end
  end

  defp size(text), do: text |> String.trim() |> String.length()

  # A string or a number is one word, unless it is a sentence.
  defp split_words({type, _, text}) do
    words = if type == "value" and text =~ ~r/^\S+$/u, do: ~r/.+/u, else: ~r/\w+|\s+|[^\w\s]/u
    for [word] <- Regex.scan(words, text), do: {type, false, word}
  end

  defp side(script, kind) do
    script
    |> Enum.flat_map(fn
      {:eq, words} -> words
      {^kind, words} -> for {type, _, text} <- words, do: {type, true, text}
      _ -> []
    end)
    |> merge()
  end
end
