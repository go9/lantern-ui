defmodule LanternUI.BadgeTest do
  use ExUnit.Case, async: true

  use Phoenix.Component
  import LanternUI.Components.Badge
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  defp parse(rendered), do: rendered |> rendered_to_string() |> Floki.parse_fragment!()
  defp css, do: File.read!("assets/css/lantern_ui.css")

  test "defaults to a neutral, soft, md badge around its content" do
    assigns = %{}
    [badge] = parse(~H"<.badge>Archived</.badge>")

    assert Floki.attribute(badge, "class") == ["lui-badge"]
    assert Floki.attribute(badge, "data-color") == ["neutral"]
    assert Floki.attribute(badge, "data-variant") == ["soft"]
    assert Floki.attribute(badge, "data-size") == ["md"]
    assert Floki.text(badge) =~ "Archived"
  end

  test "a count is marked, and nothing else is" do
    assigns = %{}
    [count, word] = parse(~H"<.badge count>3</.badge><.badge>New</.badge>")
    assert Floki.attribute(count, "data-count") != []
    assert Floki.attribute(word, "data-count") == []
  end

  test "color, variant, size, class and global attributes reach the element" do
    assigns = %{}

    [badge] =
      parse(~H"""
      <.badge color="info" variant="outline" size="lg" class="wide" id="b" title="Invited">
        Invited
      </.badge>
      """)

    for {name, value} <- [
          {"data-color", "info"},
          {"data-variant", "outline"},
          {"data-size", "lg"},
          {"class", "lui-badge wide"},
          {"id", "b"},
          {"title", "Invited"}
        ] do
      assert Floki.attribute(badge, name) == [value]
    end
  end

  test "info is the info colour, not the accent, as on button" do
    assert css() =~
             ~r/\.lui-badge\[data-color="info"\] \{[^}]*--lui-badge-c: var\(--lantern-info\)/

    refute css() =~ ~r/\.lui-badge\[data-color="info"\] \{[^}]*--lantern-accent/
  end

  test "the outline variant keeps the colour" do
    assert css() =~
             ~r/\.lui-badge\[data-variant="outline"\] \{ border-color: color-mix\(in oklab, var\(--lui-badge-c\)/

    assert css() =~
             ~r/\.lui-badge\[data-variant="outline"\] \{ color: color-mix\(in oklab, var\(--lui-badge-c\)/
  end

  test "text in a span ends in an ellipsis instead of overflowing" do
    assert css() =~ ~r/\.lui-badge > span \{[^}]*text-overflow: ellipsis/
  end

  test "neutral, primary and promo each have a soft fill of their own" do
    fill = fn color ->
      ~r/\.lui-badge\[data-color="#{color}"\] \{[^}]*--lui-badge-c-soft: ([^;]+);/
      |> Regex.run(css(), capture: :all_but_first)
      |> hd()
    end

    assert fill.("primary") =~ "--lantern-primary"
    assert fill.("promo") =~ "--lui-badge-c"
    refute fill.("promo") =~ "--lantern-surface-sunken"
  end

  test "promo is one color on a badge, an alert and a stat card" do
    for component <- ~w(badge alert dt-stat) do
      assert css() =~
               ~r/\.lui-#{component}\[data-color="promo"\] \{[^}]*var\(--lantern-accent-text, var\(--lantern-promo\)\)/
    end
  end
end
