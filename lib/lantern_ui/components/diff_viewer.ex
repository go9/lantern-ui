defmodule LanternUI.Components.DiffViewer do
  @moduledoc """
  `diff_viewer/1` shows what changed between two texts, line by line.

  Buttons to accept or restore a version belong beside it. It shows exactly what it gets, so
  leave secrets out: for a file of environment variables, compare the names only.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Deprecated
  alias LanternUI.Diff
  alias LanternUI.Shared
  alias Phoenix.LiveView.JS

  defp unchanged(1), do: Shared.translate("1 unchanged line")
  defp unchanged(n), do: Shared.translate("%{count} unchanged lines", count: n)

  defp summary(rows, old, new) do
    count = fn kind -> Enum.count(rows, &(&1.kind == kind)) end

    Shared.translate("Changes from %{old} to %{new}: %{added} added, %{removed} removed",
      old: old,
      new: new,
      added: lines(count.(:add)),
      removed: lines(count.(:del))
    )
  end

  defp more(1), do: Shared.translate("1 more changed line")
  defp more(n), do: Shared.translate("%{count} more changed lines", count: n)

  defp lines(1), do: Shared.translate("1 line")
  defp lines(n), do: Shared.translate("%{count} lines", count: n)

  # A longer unchanged part does not open, because its lines are not in the page.
  @max_fold 500

  # People do not read further, and the page would get heavy.
  @max_changed 1000

  @doc """
  The changes from `old` to `new`.

      <.diff_viewer old={@saved} new={@draft} old_label="Saved" new_label="Draft" />

  A part without changes is folded, and people can open it when it has up to #{@max_fold} lines.
  In a line that changed a little, the words that changed are marked. Lines are plain text.
  After #{@max_changed} changed lines it stops, and says how many there are more.

  When you have the changes of a file as a patch, as Git writes them, give that instead of the
  two texts. With a height it scrolls below the name of the file:

      <.diff_viewer filename="lib/shop.ex" patch={@file.patch} class="max-h-64" />
  """
  attr(:old, :string, default: nil, doc: "The text before.")
  attr(:new, :string, default: nil, doc: "The text after.")
  attr(:patch, :string, default: nil, doc: "Or the changes of one file in the unified format.")

  attr(:filename, :string,
    default: nil,
    doc: "Name of the file, above the changes with how many lines there are."
  )

  attr(:old_label, :string, default: nil, doc: "Name of the old text. Without it: `Before`.")
  attr(:new_label, :string, default: nil, doc: "Name of the new text. Without it: `After`.")

  attr(:mode, :string,
    default: "unified",
    values: ~w(unified split),
    doc: "One column, or `split`: the old text beside the new one, for a wide page."
  )

  attr(:context, :integer, default: 3, doc: "Unchanged lines to show around a change.")
  attr(:id, :string, default: nil, doc: "DOM id. Generated when left out.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")

  def diff_viewer(assigns) do
    if assigns.patch && (assigns.old || assigns.new),
      do: raise(ArgumentError, "diff_viewer: `patch`, or `old` and `new`, not both")

    parts =
      if assigns.patch,
        do: patch_parts(assigns.patch),
        else: parts(assigns.old, assigns.new, max(assigns.context || 3, 0))

    mode = Deprecated.string(assigns.mode, "diff_viewer mode") || "unified"
    old_label = assigns.old_label || Shared.translate("Before")
    new_label = assigns.new_label || Shared.translate("After")
    rows = Enum.flat_map(parts, & &1.rows)
    changed = Enum.count(rows, &(&1.kind != :eq))
    parts = if changed > @max_changed, do: limit(parts), else: parts

    assigns =
      assigns
      |> Shared.put_id(assigns.id, "diff")
      |> assign(mode: mode, old_label: old_label, new_label: new_label)
      |> assign(
        summary: summary(rows, old_label, new_label),
        added: Enum.count(rows, &(&1.kind == :add)),
        removed: Enum.count(rows, &(&1.kind == :del)),
        changed?: changed > 0,
        more: changed - @max_changed
      )
      |> assign(
        parts: if(mode == "split", do: Enum.map(parts, &%{&1 | rows: pair(&1.rows)}), else: parts)
      )

    ~H"""
    <div
      id={@id}
      class={Class.merge(["lui-diff", @class])}
      data-mode={@mode}
      role="region"
      aria-label={if @filename, do: "#{@filename}: #{@summary}", else: @summary}
      tabindex="0"
      {@rest}
    >
      <div :if={@filename} class="lui-diff-head">
        <span>{@filename}</span>
        <span aria-hidden="true"><ins>+{@added}</ins> <del>−{@removed}</del></span>
      </div>
      <p :if={!@changed?} class="lui-diff-empty">{Shared.translate("No differences")}</p>
      <table :if={@changed?} class="lui-diff-table">
        <thead class="lui-sr-only">
          <tr :if={@mode == "unified"}>
            <th scope="col">{Shared.translate("%{name} line", name: @old_label)}</th>
            <th scope="col">{Shared.translate("%{name} line", name: @new_label)}</th>
            <th scope="col">{Shared.translate("Change")}</th>
            <th scope="col">{Shared.translate("Text")}</th>
          </tr>
          <tr :if={@mode == "split"}>
            <th scope="col">{Shared.translate("%{name} line", name: @old_label)}</th>
            <th scope="col">{@old_label}</th>
            <th scope="col">{Shared.translate("%{name} line", name: @new_label)}</th>
            <th scope="col">{@new_label}</th>
          </tr>
        </thead>
        <tbody :for={part <- @parts} id={part.fold && "#{@id}-#{part.fold}"}>
          <tr :if={part.fold} class="lui-diff-gap">
            <td colspan="4">
              <button
                :if={part.rows != []}
                type="button"
                aria-expanded="false"
                phx-click={JS.toggle_attribute({"aria-expanded", "true", "false"})}
              >{unchanged(part.count)}</button>
              <span :if={part.rows == []}>{unchanged(part.count)}</span>
            </td>
          </tr>
          <.row :for={row <- part.rows} split={@mode == "split"} row={row} />
        </tbody>
        <tbody :if={@more > 0}>
          <tr class="lui-diff-gap">
            <td colspan="4">{more(@more)}</td>
          </tr>
        </tbody>
      </table>
    </div>
    """
  end

  defp row(%{split: false} = assigns) do
    ~H"""
    <tr class="lui-diff-row" data-kind={@row.kind}>
      <td class="lui-diff-no">{@row.old_no}</td>
      <td class="lui-diff-no">{@row.new_no}</td>
      <td class="lui-diff-sign"><.sign kind={@row.kind} /></td>
      <td class="lui-diff-text"><.line text={@row.text} /></td>
    </tr>
    """
  end

  defp row(assigns) do
    ~H"""
    <tr class="lui-diff-row">
      <td class="lui-diff-no">{@row.left && @row.left.old_no}</td>
      <td class="lui-diff-text" data-kind={@row.left && @row.left.kind}>
        <.cell :if={@row.left} row={@row.left} />
      </td>
      <td class="lui-diff-no">{@row.right && @row.right.new_no}</td>
      <td class="lui-diff-text" data-kind={@row.right && @row.right.kind}>
        <.cell :if={@row.right} row={@row.right} />
      </td>
    </tr>
    """
  end

  defp cell(assigns) do
    ~H"""
    <.sign kind={@row.kind} /><.line text={@row.text} />
    """
  end

  defp sign(assigns) do
    ~H"""
    <span :if={@kind != :eq} aria-hidden="true">{if @kind == :add, do: "+", else: "−"}</span><span
      :if={@kind != :eq}
      class="lui-sr-only"
    >{Shared.translate(if @kind == :add, do: "Added", else: "Removed")}: </span>
    """
  end

  attr(:text, :any, required: true)

  defp line(assigns) do
    ~H"""
    <span class="lui-diff-line" phx-no-format><%= for {kind, text} <- pieces(@text) do %><mark :if={kind != :eq}>{text}</mark>{if kind == :eq, do: text}<% end %></span>
    """
  end

  defp pieces(text) when is_binary(text), do: [eq: text]
  defp pieces(pieces), do: pieces

  # The rows in parts. `fold` is the number of its first old line, and nil for a part that shows.
  defp parts(old, new, context) do
    {old, new} = drop_final_newline(split_lines(old), split_lines(new))
    changes = Diff.lines(old, new)
    last = length(changes) - 1

    {parts, _} =
      changes
      |> Enum.with_index()
      |> Enum.flat_map_reduce({1, 1}, fn
        {{:changed, dels, adds}, _}, {old_no, new_no} ->
          {dels_marked, adds_marked} = mark(dels, adds)
          rows = rows(:del, dels_marked, old_no, nil) ++ rows(:add, adds_marked, nil, new_no)
          {[%{fold: nil, rows: rows}], {old_no + length(dels), new_no + length(adds)}}

        {{:same, lines}, i}, {old_no, new_no} ->
          count = length(lines)
          before = if i == 0, do: 0, else: context
          behind = if i == last, do: 0, else: context
          rows = rows(:eq, lines, old_no, new_no)
          {fold(rows, count, before, behind), {old_no + count, new_no + count}}
      end)

    parts
  end

  # What a patch leaves out between two hunks shows as a fold that does not open.
  defp patch_parts(patch) do
    {parts, _} =
      ~r/^@@ -(\d+)(?:,\d+)? \+(\d+)(?:,\d+)? @@.*(?:\r?\n|\z)/m
      |> Regex.split(patch, include_captures: true)
      |> Enum.drop(1)
      |> Enum.chunk_every(2)
      |> Enum.flat_map_reduce(1, fn [head | body], next ->
        [_, old_no, new_no] = Regex.run(~r/-(\d+)\S* \+(\d+)/, head)
        old_no = String.to_integer(old_no)
        {parts, last} = body |> Enum.join() |> hunk(old_no, String.to_integer(new_no))
        gap = if old_no > next, do: [%{fold: next, count: old_no - next, rows: []}], else: []
        {gap ++ parts, last}
      end)

    parts
  end

  defp hunk(body, old_no, new_no) do
    {parts, {old_no, _}} =
      body
      |> String.split(~r/\r?\n/)
      |> Enum.take_while(&(not String.starts_with?(&1, "diff --git ")))
      |> Enum.reject(&(&1 == "" or String.starts_with?(&1, "\\")))
      |> Enum.map(&String.split_at(&1, 1))
      |> Enum.chunk_by(fn {sign, _} -> sign in ["+", "-"] end)
      |> Enum.flat_map_reduce({old_no, new_no}, fn [{sign, _} | _] = lines, {old_no, new_no} ->
        text = fn sign -> for {^sign, text} <- lines, do: text end

        if sign in ["+", "-"] do
          {dels, adds} = {text.("-"), text.("+")}
          {dels_marked, adds_marked} = mark(dels, adds)
          rows = rows(:del, dels_marked, old_no, nil) ++ rows(:add, adds_marked, nil, new_no)
          {[%{fold: nil, rows: rows}], {old_no + length(dels), new_no + length(adds)}}
        else
          count = length(lines)
          rows = rows(:eq, Enum.map(lines, &elem(&1, 1)), old_no, new_no)
          {[%{fold: nil, rows: rows}], {old_no + count, new_no + count}}
        end
      end)

    {parts, old_no}
  end

  # The part where it stops keeps removed and added lines, not only the removed ones.
  defp limit(parts) do
    {parts, _} =
      Enum.flat_map_reduce(parts, @max_changed, fn
        _, 0 ->
          {[], 0}

        %{rows: [%{kind: kind} | _] = rows} = part, left when kind != :eq ->
          {dels, adds} = Enum.split_with(rows, &(&1.kind == :del))
          dels = Enum.take(dels, max(div(left, 2), left - length(adds)))
          rows = dels ++ Enum.take(adds, left - length(dels))
          {[%{part | rows: rows}], left - length(rows)}

        part, left ->
          {[part], left}
      end)

    parts
  end

  defp rows(kind, lines, old_no, new_no) do
    for {text, i} <- Enum.with_index(lines),
        do: %{kind: kind, old_no: old_no && old_no + i, new_no: new_no && new_no + i, text: text}
  end

  defp fold(rows, count, before, behind) when count <= before + behind + 1,
    do: [%{fold: nil, rows: rows}]

  defp fold(rows, count, before, behind) do
    {start, rows} = Enum.split(rows, before)
    {[first | _] = hidden, ending} = Enum.split(rows, count - before - behind)
    count = length(hidden)

    [
      %{fold: nil, rows: start},
      %{fold: first.old_no, count: count, rows: if(count <= @max_fold, do: hidden, else: [])},
      %{fold: nil, rows: ending}
    ]
    |> Enum.reject(&(&1.fold == nil and &1.rows == []))
  end

  # Each removed line goes with the added line in the same place.
  defp mark(dels, adds) do
    count = min(length(dels), length(adds))
    {dels, more_dels} = Enum.split(dels, count)
    {adds, more_adds} = Enum.split(adds, count)
    {dels, adds} = dels |> Enum.zip_with(adds, &Diff.words/2) |> Enum.unzip()
    {dels ++ more_dels, adds ++ more_adds}
  end

  defp split_lines(text) when text in [nil, ""], do: []
  defp split_lines(text), do: String.split(text, ~r/\r?\n/)

  # A newline that ends both texts is not an empty last line.
  defp drop_final_newline(old, new) do
    if List.last(old) in [nil, ""] and List.last(new) in [nil, ""],
      do: {Enum.drop(old, -1), Enum.drop(new, -1)},
      else: {old, new}
  end

  # Side by side: an unchanged line on both sides, a removed line beside the added one.
  defp pair([%{kind: :eq} | _] = rows), do: Enum.map(rows, &%{left: &1, right: &1})

  defp pair(rows) do
    {dels, adds} = Enum.split_with(rows, &(&1.kind == :del))
    zip(dels, adds)
  end

  defp zip([], []), do: []

  defp zip(dels, adds),
    do: [
      %{left: List.first(dels), right: List.first(adds)}
      | zip(Enum.drop(dels, 1), Enum.drop(adds, 1))
    ]
end
