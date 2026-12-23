defmodule LanternUI.SharedTest do
  use ExUnit.Case, async: true

  use LanternUI
  import Phoenix.Component
  import Phoenix.LiveViewTest

  test "no component reaches outside its own root on mount" do
    assigns = %{}

    html =
      rendered_to_string(~H"""
      <.select id="select" name="s" options={["a"]} />
      <.switch id="switch" name="w" />
      <.radio id="radio" name="r"><:radio value="a" label="A" /></.radio>
      <.slider id="slider" name="l" />
      <.tooltip id="tooltip" value="Tip">T</.tooltip>
      <.popover id="popover"><:content>P</:content>P</.popover>
      <.dropdown id="dropdown" label="D"><.dropdown_button>1</.dropdown_button></.dropdown>
      <.menu id="menu" label="M">
        <.menu_item>1</.menu_item>
      </.menu>
      <.modal id="modal">M</.modal>
      <.sheet id="sheet" title="S">S</.sheet>
      <.tabs id="tabs">
        <.tabs_list id="tabs-list" active_tab="a">
          <:tab name="a">A</:tab>
        </.tabs_list>
      </.tabs>
      <.accordion id="accordion">
        <.accordion_item id="a">
          <:header>A</:header><:panel>A</:panel>
        </.accordion_item>
      </.accordion>
      <.pagination id="pager" meta={%{total_pages: 2}} patch_fn={fn _ -> "/" end} />
      <.tree :let={t} id="tree" label="Tree"><.tree_item tree={t} id="tree-a" label="A" /></.tree>
      """)

    mounted = html |> Floki.parse_fragment!() |> Floki.attribute("[phx-mounted]", "phx-mounted")
    assert length(mounted) >= 14

    for command <- mounted, [_kind, args] <- Jason.decode!(command), args["to"] do
      assert %{"to" => %{"inner" => _}} = args
    end
  end
end
