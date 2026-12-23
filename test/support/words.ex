defmodule LanternUI.Words do
  @moduledoc """
  Writes `priv/gettext/lantern_ui.pot`, which holds every text that Lantern gives to
  `Shared.translate`:

      MIX_ENV=test mix run -e "LanternUI.Words.write()"

  It reads the texts from the calls. Where a call has a variable, its texts are listed here.
  """

  @path "priv/gettext/lantern_ui.pot"

  # A call with its brackets. A bracket inside a text does not count.
  @call ~r/translate(\((?:[^()"]|"(?:[^"\\]|\\.)*"|(?1))*\))/
  @text ~r/"((?:[^"\\]|\\.)*[a-z](?:[^"\\]|\\.)*)"/i

  @listed %{
    "agent/agent_ask.ex" => ~w(Approve Decline Yes No Send),
    "agent/approval_expired.ex" => [
      "Expired",
      "Timed out",
      "Failed",
      "Approved",
      "Declined",
      "Ask again",
      "Resume",
      "Retry"
    ],
    "agent/automation_sentence.ex" => ~w(Trigger Filter Action Channel Schedule),
    "agent/diff_table.ex" => [
      {"1 removal", "%{count} removals"},
      {"1 addition", "%{count} additions"}
    ],
    "agent/sidebar_nav.ex" => ["Collapse sidebar", "Expand sidebar"],
    "agent/task_plan.ex" => [
      "To do",
      "Working",
      "Waiting for you",
      "Done",
      "Skipped",
      "Stopped",
      "Failed"
    ],
    "agent/task_rows.ex" => ["Running", "Failed, trying again", "Failed", "Completed"],
    "components/data_table.ex" =>
      ["Table", "List", "Min", "Max", "From", "To"] ++
        ["contains", "is", "does not contain", "is not"] ++
        for(text <- ["%{count} selected", "Select all %{count}"], do: {text, text}),
    "components/date_picker.ex" => [
      "Choose a date",
      "Choose the first and the last day",
      "First day",
      "Last day"
    ],
    "components/datetime_field.ex" => ~w(year month day hour minute second millisecond),
    "components/flow_canvas.ex" => [
      "Zoom in",
      "Zoom out",
      "Fit to view",
      "Nothing here can take %{from}.",
      "Connect %{from}: Tab goes through the boxes that can take it, Enter connects, Escape stops.",
      "Enter now makes a new one.",
      "Connect %{from} to…",
      "%{to}, %{at} of %{count}. Enter connects.",
      "%{from} cannot connect to %{to}.",
      "%{from} is already connected to %{to}.",
      "Not connected. Try again in a moment."
    ],
    "components/log_view.ex" => ~w(Info Success Warning Error),
    "dates.ex" =>
      ~w(January February March April May June July August September October November December) ++
        ~w(Sunday Monday Tuesday Wednesday Thursday Friday Saturday Su Mo Tu We Th Fr Sa) ++
        ["%B %Y", "%A, %B %-d, %Y", "Previous month", "Next month", "month", "year", "Today"] ++
        ["empty", "Fill in every part, or clear the field."]
  }

  def path, do: @path
  def write, do: File.write!(@path, pot())

  @doc "Each text with the files that use it. A text that counts is a pair, for one and for many."
  def all do
    calls =
      for path <- Path.wildcard("lib/lantern_ui/**/*.ex"),
          file = Path.relative_to(path, "lib/lantern_ui"),
          file != "shared.ex",
          [_, call] <- Regex.scan(@call, File.read!(path)),
          text <- texts(call, file),
          do: {text, file}

    listed = for {file, texts} <- @listed, text <- texts, do: {text, file}
    Enum.group_by(Enum.uniq(calls ++ listed), &elem(&1, 0), &elem(&1, 1))
  end

  defp texts(call, file) do
    texts =
      for [_, text] <- Regex.scan(@text, Regex.replace(~r/== "[^"]*"/, call, "")),
          not String.contains?(text, "\#{"),
          do: text

    literal? = call =~ ~r/^\(\s*"/

    cond do
      texts == [] and not Map.has_key?(@listed, file) ->
        raise "#{file}: list the texts of #{call}"

      texts == [] ->
        []

      call =~ ~r/^\(\s*\{"/ ->
        [texts |> Enum.take(2) |> List.to_tuple()]

      literal? and call =~ ~r/\bcount:/ ->
        [{hd(texts), hd(texts)}]

      literal? ->
        [hd(texts)]

      true ->
        texts
    end
  end

  def pot do
    entries =
      for {text, files} <- Enum.sort_by(all(), fn {text, _} -> id(text) end) do
        [
          "\n#: #{files |> Enum.sort() |> Enum.join(" ")}\n",
          case text do
            {one, many} ->
              ~s(msgid "#{one}"\nmsgid_plural "#{many}"\nmsgstr[0] ""\nmsgstr[1] ""\n)

            text ->
              ~s(msgid "#{text}"\nmsgstr ""\n)
          end
        ]
      end

    IO.iodata_to_binary([~s(# The words of Lantern UI.\nmsgid ""\nmsgstr ""\n) | entries])
  end

  def id({one, _many}), do: one
  def id(text), do: text
end
