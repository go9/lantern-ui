defmodule LanternUI.EmptyStateTest do
  use ExUnit.Case, async: true

  use Phoenix.Component
  import LanternUI.Components.EmptyState
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  defp parse(rendered), do: rendered |> rendered_to_string() |> Floki.parse_fragment!()

  test "a title alone draws no icon, sentence or actions" do
    assigns = %{}
    html = parse(~H'<.empty_state title="Nothing yet" />')

    assert Floki.find(html, ".lui-empty-title") |> Floki.text() == "Nothing yet"
    assert Floki.find(html, ".lui-empty-icon, .lui-empty-desc, .lui-empty-actions") == []
    assert Floki.attribute(html, ".lui-empty", "role") == []
  end

  test "a hero-* icon from the app is drawn as its class, not dropped" do
    assigns = %{}
    html = parse(~H'<.empty_state icon="hero-sparkles" title="t" />')

    assert [icon] = Floki.find(html, "span.lui-empty-icon.hero-sparkles")
    assert Floki.attribute(icon, "aria-hidden") == ["true"]
  end

  test "the kind picks the icon and only an error is announced" do
    assigns = %{}
    html = parse(~H'<.empty_state kind="error" title="t" />')

    assert Floki.find(html, "svg.lui-empty-icon") != []
    assert Floki.attribute(html, ".lui-empty", "role") == ["alert"]
    assert parse(~H'<.empty_state kind="no_match" title="t" />') |> Floki.find("[role]") == []
  end

  test "the kind reaches the element, and an error's icon is red" do
    assigns = %{}
    html = parse(~H'<.empty_state kind="error" title="t" />')
    assert Floki.attribute(html, ".lui-empty", "data-kind") == ["error"]

    assert File.read!("priv/static/lantern_ui.css") =~
             ~s|.lui-empty[data-kind="error"] .lui-empty-icon { color: var(--lantern-danger); }|
  end

  test "the sentence may hold block content" do
    assigns = %{}
    html = parse(~H'<.empty_state title="t">
  <p>One.</p>
</.empty_state>')

    assert Floki.find(html, "div.lui-empty-desc > p") |> Floki.text() == "One."
  end
end
