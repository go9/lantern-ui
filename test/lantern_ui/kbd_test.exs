defmodule LanternUI.KbdTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  alias LanternUI.Components.Kbd

  defp render(fun, assigns \\ %{}) do
    fun.(Map.put(assigns, :__changed__, nil)) |> rendered_to_string()
  end

  describe "kbd/1" do
    test "renders default outline variant and md size with inner block" do
      html =
        render(fn assigns ->
          ~H"""
          <Kbd.kbd>⌘K</Kbd.kbd>
          """
        end)

      assert html =~ ~s(<kbd)
      assert html =~ ~s(class="lui-kbd")
      assert html =~ ~s(data-variant="outline")
      assert html =~ ~s(data-size="md")
      assert html =~ "⌘K"
    end

    test "renders custom size and variant" do
      for size <- ~w(xs sm md lg),
          variant <- ~w(outline ghost) do
        html =
          render(
            fn assigns ->
              ~H"""
              <Kbd.kbd size={@size} variant={@variant}>Esc</Kbd.kbd>
              """
            end,
            %{size: size, variant: variant}
          )

        assert html =~ ~s(data-size="#{size}")
        assert html =~ ~s(data-variant="#{variant}")
        assert html =~ "Esc"
      end
    end

    test "renders keys string attribute" do
      html =
        render(fn assigns ->
          ~H"""
          <Kbd.kbd keys="Shift+E" />
          """
        end)

      assert html =~ ~s(class="lui-kbd")
      assert html =~ "Shift+E"
    end

    test "a list draws one keycap per key inside the group" do
      html =
        render(fn assigns ->
          ~H"""
          <Kbd.kbd keys={[:command, "K"]} size="sm" variant="ghost" />
          """
        end)

      doc = Floki.parse_fragment!(html)
      assert [group] = Floki.find(doc, "span.lui-kbd-group")
      keys = Floki.find(group, "kbd.lui-kbd")

      assert Enum.map(keys, &Floki.attribute(&1, "data-size")) == [["sm"], ["sm"]]
      assert Enum.map(keys, &Floki.attribute(&1, "data-variant")) == [["ghost"], ["ghost"]]
      refute html =~ "role="
    end

    test "a glyph is hidden from screen readers, which get its name instead" do
      for keys <- [:command, [:command]] do
        doc =
          render(
            fn assigns ->
              ~H"""
              <Kbd.kbd keys={@keys} />
              """
            end,
            %{keys: keys}
          )
          |> Floki.parse_fragment!()

        assert Floki.find(doc, ~s(kbd > [aria-hidden="true"])) |> Floki.text() == "⌘"
        assert Floki.find(doc, "kbd > .lui-sr-only") |> Floki.text() == "Command"
      end
    end

    test "a plain key is read as written" do
      doc =
        render(fn assigns ->
          ~H"""
          <Kbd.kbd keys="K" />
          """
        end)
        |> Floki.parse_fragment!()

      assert Floki.find(doc, "[aria-hidden], .lui-sr-only") == []
      assert Floki.find(doc, "kbd") |> Floki.text() |> String.trim() == "K"
    end

    test "merges custom class and passes global rest attributes" do
      html =
        render(fn assigns ->
          ~H"""
          <Kbd.kbd class="custom-kbd" id="shortcut-esc" aria-label="Escape key">Esc</Kbd.kbd>
          """
        end)

      assert html =~ ~s(class="lui-kbd custom-kbd")
      assert html =~ ~s(id="shortcut-esc")
      assert html =~ ~s(aria-label="Escape key")
    end
  end

  describe "symbol/1" do
    test "maps common atom names to standard keyboard symbols" do
      assert Kbd.symbol(:command) == "⌘"
      assert Kbd.symbol(:cmd) == "⌘"
      assert Kbd.symbol(:shift) == "⇧"
      assert Kbd.symbol(:option) == "⌥"
      assert Kbd.symbol(:alt) == "⌥"
      assert Kbd.symbol(:control) == "⌃"
      assert Kbd.symbol(:ctrl) == "⌃"
      assert Kbd.symbol(:enter) == "↵"
      assert Kbd.symbol(:escape) == "Esc"
      assert Kbd.symbol(:tab) == "⇥"
      assert Kbd.symbol(:up) == "↑"
      assert Kbd.symbol(:down) == "↓"
      assert Kbd.symbol(:left) == "←"
      assert Kbd.symbol(:right) == "→"
      assert Kbd.symbol("custom") == "custom"
    end
  end

  describe "LanternUI registry" do
    test "registers :kbd pointing to LanternUI.Components.Kbd" do
      assert LanternUI.__components__()[:kbd] == LanternUI.Components.Kbd
    end
  end

  test "keys use the interface font: a mono font draws ⌘ and ⇧ too small to read" do
    assert File.read!("priv/static/lantern_ui.css") =~
             ~r/\.lui-kbd \{[^}]*font-family: var\(--lantern-font\);/
  end
end
