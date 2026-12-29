defmodule LanternUI.ChatListTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  use LanternUI

  defp parse(fun, assigns \\ %{}),
    do:
      fun.(Map.put(assigns, :__changed__, nil))
      |> rendered_to_string()
      |> Floki.parse_fragment!()

  defp text(doc, selector),
    do: doc |> Floki.find(selector) |> Floki.text() |> String.split() |> Enum.join(" ")

  describe "chat_ring" do
    defp ring(assigns), do: parse(&chat_ring/1, Map.merge(%{rest: %{}}, assigns))

    test "fills with what is done, and shows letters only when it is given some" do
      doc = ring(%{status: "waiting", done: 7, total: 14})
      assert Floki.attribute(doc, ".lui-chat-ring", "data-status") == ["waiting"]

      [dash] = Floki.attribute(doc, ".lui-progress-ring-value", "stroke-dasharray")
      [filled, whole] = dash |> String.split() |> Enum.map(&String.to_float/1)
      assert_in_delta filled / whole, 0.5, 0.01
    end

    test "no total, no tasks at all and nil are an empty ring, not a crash" do
      for given <- [%{}, %{done: nil, total: nil}, %{done: 0, total: 0}, %{status: nil}] do
        [dash] = Floki.attribute(ring(given), ".lui-progress-ring-value", "stroke-dasharray")
        assert dash =~ ~r/^0(\.0)? /, "#{inspect(given)} gave #{dash}"
      end
    end

    test "a screen reader hears it only when it has a name" do
      assert Floki.attribute(ring(%{}), ".lui-progress-ring", "aria-hidden") == ["true"]

      named = ring(%{label: "Website, needs you"})
      assert Floki.attribute(named, ".lui-progress-ring", "aria-hidden") == []
      assert Floki.raw_html(named) =~ "Website, needs you"
    end
  end

  describe "chat_item" do
    defp item(assigns) do
      ~H"""
      <.chat_item
        id="c"
        label={@label}
        status={@status}
        done={@done}
        total={@total}
        description={@description}
        navigate="/c"
      />
      """
    end

    defp row(given) do
      parse(
        &item/1,
        Map.merge(
          %{label: "Website", status: "idle", done: nil, total: nil, description: nil},
          given
        )
      )
    end

    test "says its state in words, because the ring is hidden for screen readers" do
      assert text(row(%{status: "waiting", done: 11, total: 28}), ".lui-nav-item-subtitle") ==
               "needs you, 11 of 28 tasks done"

      assert text(
               row(%{description: "your assistant", status: "working"}),
               ".lui-nav-item-subtitle"
             ) ==
               "your assistant, working"

      assert Floki.find(row(%{}), ".lui-nav-item-subtitle") == []
    end

    test "open shows the workers, and active marks the page" do
      for value <- [true, false] do
        doc =
          parse(
            fn assigns ->
              ~H"""
              <.chat_item id="c" label="Website" navigate="/c" open={@on} active={@on}>
                <:subnav><.chat_item label="Table" navigate="/t" /></:subnav>
              </.chat_item>
              """
            end,
            %{on: value}
          )

        assert Floki.attribute(doc, "[data-part=nav-disclosure]", "aria-expanded") == ["#{value}"]

        assert Floki.attribute(doc, "a[href='/c']", "aria-current") ==
                 if(value, do: ["page"], else: [])
      end
    end

    test "many tasks are a percentage, and a chat without tasks has no number" do
      assert text(row(%{done: 11, total: 28}), ".lui-nav-item-trailing") == "11/28"
      assert text(row(%{done: 1204, total: 12_480}), ".lui-nav-item-trailing") == "10%"
      assert text(row(%{done: nil, total: 5}), ".lui-nav-item-trailing") == "0/5"
      assert Floki.find(row(%{}), ".lui-nav-item-trailing") == []
    end

    test "the strip has the first letters of any name" do
      for {label, letters} <- [
            {"Beta app shell", "BA"},
            {"dot", "D"},
            {"“How” does it work?", "HD"},
            {"élan vital", "ÉV"},
            {"???", "?"},
            {"", "?"}
          ] do
        assert text(row(%{label: label}), ".lui-chat-ring > b") == letters
      end
    end

    test "your own icon replaces the ring, and the letters stay for the strip" do
      doc =
        parse(fn assigns ->
          ~H"""
          <.chat_item id="q" label="How does login work?" phx-click="open">
            <:leading><.icon name="chat-bubble-left" /></:leading>
            <:action label="Rename" icon="pencil-square" phx-click="rename" />
            <:action label="Delete" icon="trash" phx-click="delete" phx-value-id="q" />
          </.chat_item>
          """
        end)

      assert Floki.find(doc, ".lui-progress-ring") == []
      assert Floki.find(doc, ".lui-chat-ring[data-plain] svg") != []
      assert text(doc, ".lui-chat-ring > b") == "HD"

      assert Floki.attribute(doc, ".lui-nav-action", "aria-label") == ["Rename", "Delete"]
      assert Floki.attribute(doc, ".lui-nav-action[aria-label=Delete]", "phx-value-id") == ["q"]
    end
  end

  describe "chat_list" do
    defp list(assigns) do
      ~H"""
      <.chat_list id="chats" on_search={@on_search} count={3} no_results_text={@none}>
        <:actions><button id="settings">Settings</button></:actions>
        <:new label="New chat" navigate="/new" active />
        <:pinned><.nav_item label="Home" navigate="/" /></:pinned>
        <.chat_item label="Website" navigate="/1" />
        <:footer><.nav_link label="Log" navigate="/log" /></:footer>
      </.chat_list>
      """
    end

    test "the head has the heading, search, your buttons and the one for a new chat, in this order" do
      doc = parse(&list/1, %{on_search: "find", none: nil})

      assert text(doc, "h2") == "Chats"

      assert Floki.find(doc, ".lui-chat-list-head > button, .lui-chat-list-head > a")
             |> Enum.map(&(Floki.attribute(&1, "aria-label") ++ Floki.attribute(&1, "id"))) ==
               [["Search chats", "chats-find"], ["settings"], ["New chat"]]
    end

    test "both buttons for a new chat, in the head and on the strip, go to one place" do
      doc = parse(&list/1, %{on_search: "find", none: nil})
      assert Floki.attribute(doc, ".lui-chat-list-new", "href") == ["/new", "/new"]
      assert Floki.attribute(doc, ".lui-chat-list-new", "aria-current") == ["page", "page"]
    end

    test "the search sends the query, and closing it is a reset of the form" do
      doc = parse(&list/1, %{on_search: "find", none: "Nothing here"})
      assert Floki.attribute(doc, "form", "phx-change") == ["find"]
      assert Floki.attribute(doc, "form", "phx-submit") == ["find"]
      assert Floki.attribute(doc, "#chats-query", "name") == ["query"]
      assert Floki.attribute(doc, "#chats-close", "type") == ["reset"]
      assert Floki.attribute(doc, ".lui-chat-list-none button", "form") == ["chats-search"]
      assert text(doc, ".lui-chat-list-none") =~ "Nothing here"

      # LiveView debounces every event of a field, so Escape would be lost.
      assert Floki.attribute(doc, "#chats-query", "phx-debounce") == []
    end

    test "without on_search there is no search" do
      doc = parse(&list/1, %{on_search: nil, none: nil})
      assert Floki.find(doc, "form, #chats-find, .lui-chat-list-none") == []
    end

    test "the button for a phone says how many there are" do
      assert text(parse(&list/1, %{on_search: nil, none: nil}), ".lui-chat-list-more") ==
               "Show all 3 chats"
    end
  end

  describe "app_shell with a second bar" do
    defp shell(assigns) do
      ~H"""
      <.app_shell id="app" toggle_key="b" collapsed={@collapsed}>
        <:brand></:brand>
        <:sidebar><.nav_item label="Home" navigate="/" /></:sidebar>
        <:sidebar><.nav_item label="Settings" navigate="/settings" /></:sidebar>
        <:second_sidebar label="Chats">
          <.chat_list id="chats" on_search="find">
            <.chat_item id="c1" label="Website" navigate="/1" status="working">
              <:subnav><.chat_item label="Table" navigate="/2" status="working" /></:subnav>
            </.chat_item>
          </.chat_list>
        </:second_sidebar>
        Page
      </.app_shell>
      """
    end

    test "both bars are in the drawer, each with its name and a button that opens it" do
      doc = parse(&shell/1, %{collapsed: false})
      drawer = Floki.find(doc, "#app-sidebar[data-part=sidebar][role=group]")

      assert Floki.attribute(doc, "#app", "data-bars") == ["data-bars"]
      assert Floki.attribute(drawer, "aside", "aria-label") == ["Navigation", "Chats"]

      assert Floki.attribute(drawer, "[data-part=sidebar-collapse]", "aria-label") ==
               ["Open navigation", "Open chats"]

      # It opens a bar; it is not a pressed or unpressed button.
      assert Floki.attribute(drawer, "[data-part=sidebar-collapse]", "aria-pressed") == []

      assert drawer
             |> Floki.find(".lui-app-nav-part")
             |> Enum.map(&text([&1], ".lui-nav-item-label")) ==
               ["Home", "Settings"]
    end

    test "`collapsed` is the second bar open" do
      assert Floki.attribute(parse(&shell/1, %{collapsed: true}), "#app", "data-collapsed") ==
               ["data-collapsed"]
    end

    test "a shell with one bar has nothing of the second" do
      html =
        parse(fn assigns ->
          ~H"""
          <.app_shell id="app">
            <:brand>Acme</:brand>
            <:sidebar><.nav_item label="Home" navigate="/" /></:sidebar>
            Page
          </.app_shell>
          """
        end)
        |> Floki.raw_html()

      refute html =~ "data-bars"
      refute html =~ "lui-app-swap"
      refute html =~ "lui-app-nav-part"
    end
  end
end
