defmodule LanternUI.Lint.PageRules do
  @moduledoc false
  # The rules of `mix lantern.lint` that look at how a page is put together: what
  # is inside what. They read tags, not Elixir, so what a function component of the
  # app draws is not seen.

  @token ~r/<!--.*?-->|<%!--.*?--%>|<%.*?%>|<\/[\w.:-]+\s*>|<(?=[.:A-Za-z])/s
  @name ~r/\A<([\w.:-]+)/
  @void ~w(area base br col embed hr img input link meta param source track wbr)
  @block "<%"

  # Drawn over the page or in place of it: a view of its own.
  @overlays ~w(.modal .sheet .alert_dialog .popover .dropdown .menu .command .empty_state)
  @cards ~w(.card .chart_card)
  @forms ~w(form .form .settings_form .simple_form)
  # Drawn once for each row.
  @repeated ~w(:col :row_action :card :list_item :item)

  @doc "`[{rule, offset, match}]` for one file."
  def findings(source, path) do
    pages =
      for {template, start} <- templates(source, path),
          elements = elements(template),
          {rule, element} <-
            title_twice(elements) ++
              card_in_card(elements) ++
              solid_buttons(elements) ++ form_without_id(elements, source) do
        {rule, start + element.offset, "<" <> element.tag_name}
      end

    pages ++ toggle_clicks(source)
  end

  defp templates(source, path) do
    if Path.extname(path) == ".heex" do
      [{source, 0}]
    else
      for [_, {start, length}] <- Regex.scan(~r/~H"""(.*?)"""/s, source, return: :index) do
        {binary_part(source, start, length), start}
      end
    end
  end

  # Every opening tag with the tags and `<%= if … do %>` blocks around it, nearest first.
  defp elements(template), do: elements(template, 0, [], [])

  defp elements(template, from, open, done) do
    case Regex.run(@token, template, return: :index, offset: from) do
      nil ->
        Enum.reverse(done)

      [{at, length}] ->
        token = binary_part(template, at, length)

        cond do
          String.starts_with?(token, ["<!--", "<%!--"]) ->
            elements(template, at + length, open, done)

          String.starts_with?(token, "<%") ->
            elements(template, at + length, code(token, open), done)

          String.starts_with?(token, "</") ->
            name = token |> String.slice(2..-2//1) |> String.trim()
            elements(template, at + length, close(open, name), done)

          true ->
            tag = LanternUI.Lint.open_tag(template, at)
            [_, name] = Regex.run(@name, tag)

            element = %{
              name: short(name),
              tag_name: name,
              tag: tag,
              offset: at,
              around: open
            }

            open =
              if String.ends_with?(tag, "/>") or name in @void, do: open, else: [element | open]

            elements(template, at + byte_size(tag), open, [element | done])
        end
    end
  end

  # `LanternUI.Components.Card.card` and `.card` are the same component.
  defp short(name) do
    if name =~ ~r/^[A-Z]/, do: "." <> (name |> String.split(".") |> List.last()), else: name
  end

  defp code(token, open) do
    cond do
      token =~ ~r/\bend\b[\s)}]*%>\z/ and token =~ ~r/\A<%\s*end\b/ ->
        close(open, @block)

      token =~ ~r/(\bdo|\bfn\b[^%]*->)\s*%>\z/ ->
        [%{name: @block, tag_name: @block, tag: ""} | open]

      true ->
        open
    end
  end

  defp close(open, name) do
    case Enum.split_while(open, &(&1.tag_name != name)) do
      {_, [_ | rest]} -> rest
      {_, []} -> open
    end
  end

  # What is around an element, up to the overlay it is in.
  defp in_view(element), do: Enum.take_while(element.around, &(&1.name not in @overlays))
  defp overlay(element), do: Enum.find(element.around, &(&1.name in @overlays))

  defp title_twice(elements) do
    for element <- elements,
        shell = Enum.find(in_view(element), &(&1.name == ".page_shell")),
        title = attr(shell.tag, "title"),
        element.name == "h1" or
          (element.name not in @overlays and attr(element.tag, "title") == title) do
      {:title_twice, element}
    end
  end

  defp card_in_card(elements) do
    for element <- elements,
        element.name in @cards,
        Enum.any?(in_view(element), &(&1.name in @cards)) do
      {:card_in_card, element}
    end
  end

  # Buttons that are always there together: a condition or a loop around one of
  # them, or a form or dialog of its own, makes it another view.
  defp solid_buttons(elements) do
    elements
    |> Enum.filter(fn element ->
      element.name == ".button" and attr(element.tag, "variant") == ~s("solid") and
        not Enum.any?([element | in_view(element)], &sometimes?/1)
    end)
    |> Enum.group_by(fn element ->
      {overlay(element)[:offset], Enum.find(element.around, &(&1.name in @forms))[:offset],
       attr(element.tag, "form")}
    end)
    |> Enum.flat_map(fn {_view, [_first | more]} -> Enum.map(more, &{:solid_buttons, &1}) end)
  end

  defp sometimes?(%{name: name, tag: tag}) do
    name == @block or name in @repeated or tag =~ ~r/\s:(if|for)=/
  end

  # LiveView restores a form after a reconnect only with `phx-change` and an id. An
  # id given to `to_form/2` reaches the tag as well.
  defp form_without_id(elements, source) do
    if source =~ ~r/to_form\([^\n]*\bid:/ do
      []
    else
      for %{name: name, tag: tag} = element when name in ["form", ".form"] <- elements,
          tag =~ ~r/\sphx-change=/,
          not (tag =~ ~r/\sid=|\s\{@?\w/) do
        {:form_without_id, element}
      end
    end
  end

  # A `handle_event` that does nothing but turn over an assign with a name like
  # `:show_details`. `:paused` is data, so it is left alone, and `side_panel` is the
  # one component whose open state is on the server.
  defp toggle_clicks(source) do
    flip =
      ~r/def handle_event\(\s*"[^"]*",[^\n]*\)\s*(?:do|,\s*do:)\s*\{:noreply,\s*(?:socket\s*\|>\s*)?(?:assign\(\s*(?:socket,\s*)?:?(\w+)[:,]\s*(?:!|not\s+)socket\.assigns\.\1|update\(\s*(?:socket,\s*)?:(\w+),\s*&(?:\(\s*(?:!|not\s+)&1\s*\)|!&1|not\/1))\s*\)\s*\}/

    if source =~ "side_panel" do
      []
    else
      for [{at, _} | names] <- Regex.scan(flip, source, return: :index),
          {start, length} = List.last(names),
          binary_part(source, start, length) =~
            ~r/open|show|hid|visib|expand|collaps|fold|menu|panel|drawer|modal|detail|form/ do
        {:toggle_click, at, "handle_event"}
      end
    end
  end

  defp attr(tag, name) do
    case Regex.run(~r/\s#{name}=("[^"]*"|\{(?:[^{}]|\{[^{}]*\})*\})/, tag) do
      [_, value] -> value
      nil -> nil
    end
  end
end
