defmodule LanternUI.ListRowTest do
  use ExUnit.Case, async: true
  use Phoenix.Component
  use LanternUI

  import Phoenix.LiveViewTest

  defp doc(assigns, fun),
    do:
      fun
      |> render_component(assigns)
      |> Floki.parse_fragment!()

  defp row(assigns) do
    ~H"""
    <.list_row
      title={@title}
      identifier={assigns[:identifier]}
      parent={assigns[:parent]}
      subtitle={assigns[:subtitle]}
      selected={assigns[:selected]}
      navigate={assigns[:navigate]}
      patch={assigns[:patch]}
      href={assigns[:href]}
      class={assigns[:class]}
      phx-click={assigns[:click]}
      data-x="1"
    />
    """
  end

  defp render_row(extra), do: doc(Map.new([title: "Export"] ++ extra), &row/1)
  defp tag(doc), do: doc |> Floki.find(".lui-list-row") |> Enum.map(&elem(&1, 0))
  defp att(doc, name), do: doc |> Floki.find(".lui-list-row") |> Floki.attribute(name)

  defp text(doc, part),
    do: doc |> Floki.find(".lui-list-row-#{part}") |> Floki.text() |> String.trim()

  test "without a target or an event it is plain content, with every optional attribute nil" do
    doc = render_row([])
    assert tag(doc) == ["div"]
    assert att(doc, "aria-current") == []
    assert att(doc, "data-selected") == []
    assert att(doc, "data-lines") == []
    assert att(doc, "data-x") == ["1"]
    assert Floki.find(doc, ".lui-list-row-id, .lui-list-row-parent, .lui-list-row-subtitle") == []
    assert text(doc, "name") == "Export"
  end

  test "navigate, patch and href make it one link" do
    for key <- [:navigate, :patch, :href] do
      doc = render_row([{key, "/t/1"}])
      assert tag(doc) == ["a"], "#{key}"
      assert att(doc, "href") == ["/t/1"]
    end

    assert render_row(navigate: "/a") |> att("data-phx-link") == ["redirect"]
    assert render_row(patch: "/a") |> att("data-phx-link") == ["patch"]
    assert render_row(href: "/a") |> att("data-phx-link") == []
  end

  test "phx-click makes it a button that does not submit a form" do
    doc = render_row(click: "open")
    assert tag(doc) == ["button"]
    assert att(doc, "type") == ["button"]
    assert att(doc, "phx-click") == ["open"]
  end

  test "selected, the text parts and class" do
    doc =
      render_row(
        selected: true,
        patch: "/t/1",
        identifier: "#1",
        parent: "Billing",
        subtitle: "mail",
        class: "mine"
      )

    assert att(doc, "aria-current") == ["true"]
    assert att(doc, "data-selected") != []
    assert att(doc, "data-lines") == ["2"]
    assert att(doc, "class") == ["lui-list-row mine"]
    assert text(doc, "id") == "#1"
    assert text(doc, "parent") == "Billing ›"
    assert text(doc, "subtitle") == "mail"
  end

  test "a link, a button and plain content all show selected and a second line" do
    for as <- [[href: "/a"], [click: "open"], []] do
      doc = render_row([selected: true, subtitle: "mail"] ++ as)
      assert att(doc, "aria-current") == ["true"], inspect(as)
      assert att(doc, "data-selected") == ["data-selected"], inspect(as)
      assert att(doc, "data-lines") == ["2"], inspect(as)
      doc = render_row(as)
      assert att(doc, "aria-current") == [], inspect(as)
      assert att(doc, "data-selected") == [], inspect(as)
      assert att(doc, "data-lines") == [], inspect(as)
    end
  end

  test "a long title, parent, second line or id ends in … and keeps its whole text" do
    long = String.duplicate("very long ", 30)
    doc = render_row(title: long, parent: long, subtitle: long, identifier: long)
    assert Floki.text(Floki.find(doc, ".lui-list-row-line > .lui-list-row-name")) == long
    assert Floki.find(doc, ".lui-list-row-line > .lui-list-row-parent") != []

    css = File.read!("priv/static/lantern_ui.css")
    ellipsis = "overflow: hidden; text-overflow: ellipsis;"
    assert css =~ ".lui-list-row-line > span { #{ellipsis} }"
    assert css =~ ".lui-list-row-subtitle { #{ellipsis} white-space: nowrap; }"
    assert css =~ ~r/\.lui-list-row-title \{\s*min-width: 0;/
    assert css =~ ~r/\.lui-list-row-id \{[^}]*max-width: 35%;[^}]*text-overflow: ellipsis;/
  end

  test "slots land in their columns" do
    assigns = %{}

    html =
      rendered_to_string(~H"""
      <.list_row title="T">
        <:leading>L</:leading>
        <:meta>M</:meta>
        <:trailing>R</:trailing>
      </.list_row>
      """)

    doc = Floki.parse_fragment!(html)
    assert text(doc, "leading") == "L"
    assert text(doc, "meta") == "M"
    assert text(doc, "trailing") == "R"
  end
end
