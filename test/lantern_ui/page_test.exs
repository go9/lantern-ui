defmodule LanternUI.PageTest do
  use ExUnit.Case, async: true

  import ExUnit.CaptureLog
  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [render_component: 2, rendered_to_string: 1]

  use LanternUI, only: [:page]

  defp parse(rendered), do: rendered |> rendered_to_string() |> Floki.parse_fragment!()
  defp text(doc, selector), do: doc |> Floki.find(selector) |> Floki.text() |> String.trim()

  test "a container has the width of its name" do
    assigns = %{}
    doc = parse(~H|<.page_container class="mine" data-x="1">Body</.page_container>|)
    assert text(doc, ".lui-page-container.mine[data-page-width=default][data-x]") == "Body"
    narrow = parse(~H|<.page_container width="narrow">Body</.page_container>|)
    assert Floki.attribute(narrow, "data-page-width") == ["narrow"]
  end

  test "a page without the app has one main and one h1" do
    assigns = %{}

    doc =
      parse(~H"""
      <.auth_shell title="Sign in" description="Your work email" class="mine" data-x="1">
        <:logo>Acme</:logo>
        Form
        <:footer>New here?</:footer>
      </.auth_shell>
      """)

    assert text(doc, "main.mine[data-x] h1") == "Sign in"
    assert text(doc, ".lui-auth-shell-logo") == "Acme"
    assert text(doc, ".lui-auth-shell-foot") == "New here?"

    bare = parse(~H|<.auth_shell title="Not found">Go home</.auth_shell>|)
    assert Floki.find(bare, "p, .lui-auth-shell-logo, .lui-auth-shell-foot") == []
  end

  test "a section at the top of a page has a logo before its large title" do
    assigns = %{}

    doc =
      parse(~H"""
      <.page_section size="lg" title="Acme">
        <:leading><b>logo</b></:leading>
      </.page_section>
      """)

    assert Floki.attribute(doc, "data-size") == ["lg"]

    assert [_] =
             Floki.find(doc, ".lui-page-section-head > .lui-page-section-leading:first-child b")

    assert text(doc, "h3") == "Acme"
  end

  test "a small section counts what it holds" do
    assigns = %{}
    doc = parse(~H|<.page_section size="sm" title="Waiting" count={0}>None</.page_section>|)
    assert [_] = Floki.find(doc, "section[data-size=sm]")
    assert text(doc, "h3 .lui-page-section-count") == "0"

    assert parse(~H|<.page_section title="A">B</.page_section>|) |> Floki.attribute("data-size") ==
             []
  end

  test "a section is named by its heading when it has an id" do
    assigns = %{}

    doc =
      parse(~H"""
      <.page_section id="people" title="People" description="Who sees it" class="mine" data-x="1">
        <:actions>Invite</:actions>
        Ada
      </.page_section>
      """)

    assert [_] = Floki.find(doc, "section#people.mine[data-x][aria-labelledby=people-title]")
    assert text(doc, "h3#people-title") == "People"
    assert text(doc, ".lui-page-section-desc") == "Who sees it"
    assert text(doc, ".lui-page-section-actions") == "Invite"
    assert Floki.text(doc) =~ "Ada"

    bare = parse(~H|<.page_section title="People">Ada</.page_section>|)
    assert Floki.attribute(bare, "section", "aria-labelledby") == []
    assert Floki.attribute(bare, "h3", "id") == []
    assert Floki.find(bare, ".lui-page-section-desc, .lui-page-section-actions") == []
  end

  test "a toolbar has only the places that are used" do
    assigns = %{}

    doc =
      parse(~H"""
      <.index_toolbar class="mine" data-x="1">
        <:search>S</:search>
        <:views>V</:views>
        <:filters>F</:filters>
        <:actions>A</:actions>
      </.index_toolbar>
      """)

    assert [_] = Floki.find(doc, ".lui-index-toolbar.mine[data-x]")

    for {part, letter} <- [search: "S", views: "V", filters: "F", actions: "A"],
        do: assert(text(doc, ".lui-index-toolbar-#{part}") == letter)

    assert [{"div", _, inside}] = parse(~H|<.index_toolbar />|)
    assert Floki.find(inside, "div") == []
  end

  test "a layout has a second column only with a rail" do
    assigns = %{}

    doc =
      parse(~H"""
      <.detail_layout class="mine" data-x="1">
        Main<:rail>Side</:rail>
      </.detail_layout>
      """)

    assert [_] = Floki.find(doc, ".lui-detail-layout.lui-detail-layout-rail.mine[data-x]")
    assert text(doc, ".lui-detail-main") == "Main"
    assert text(doc, "aside.lui-detail-rail") == "Side"

    alone = parse(~H|<.detail_layout>Main</.detail_layout>|)
    assert Floki.find(alone, "aside, .lui-detail-layout-rail") == []
  end

  test "page_heading still works, with a warning" do
    :persistent_term.erase({LanternUI.Deprecated, :page_heading})

    heading = &apply(LanternUI.Components.Page, :page_heading, [&1])

    log =
      capture_log(fn ->
        doc =
          heading
          |> render_component(title: "Orders", lead: "All of them", class: "mine", "data-x": "1")
          |> Floki.parse_fragment!()

        assert text(doc, "header.mine[data-page-heading][data-x] h2") == "Orders"
        assert text(doc, ".lui-page-heading-lead") == "All of them"
        assert Floki.find(doc, ".lui-page-heading-actions") == []
      end)

    assert log =~ "page_shell"
    refute render_component(heading, title: "Orders") =~ "lui-page-heading-lead"
  end
end
