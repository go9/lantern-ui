defmodule LanternUI.TabsTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]
  import LanternUI.Components.Tabs

  defp parse(rendered), do: rendered |> rendered_to_string() |> Floki.parse_fragment!()

  describe "panels that are all on the page" do
    test "each tab names its panel, and only the first is in sight" do
      assigns = %{nothing: nil}

      doc =
        parse(~H"""
        <.tabs id="i" label="Install" class={@nothing}>
          <:panel label="mix">one</:panel>
          <:panel label="Igniter">two</:panel>
        </.tabs>
        """)

      assert Floki.attribute(doc, "[role=tablist]", "aria-label") == ["Install"]
      assert Floki.attribute(doc, "[role=tab]", "aria-selected") == ["true", "false"]
      assert Floki.attribute(doc, "[role=tab]", "tabindex") == ["0", "-1"]
      ids = Floki.attribute(doc, "[role=tabpanel]", "id")
      assert Floki.attribute(doc, "[role=tab]", "aria-controls") == ids

      assert Floki.attribute(doc, "[role=tabpanel]", "aria-labelledby") ==
               Floki.attribute(doc, "[role=tab]", "id")

      assert [hidden] = Floki.find(doc, "[role=tabpanel][hidden]")
      assert Floki.text(hidden) =~ "two"
      assert LanternUI.ARIAConformance.audit(Floki.raw_html(doc)) == []
    end

    test "underline, nil and a missing id" do
      assigns = %{nothing: nil}

      doc =
        parse(~H|<.tabs id="i" label={@nothing} variant="underline">
  <:panel label="a">x</:panel>
</.tabs>|)

      assert Floki.attribute(doc, "[role=tab]", "class") == ["lui-tab lui-tab-active"]
      doc = parse(~H|<.tabs id="i" variant={@nothing}>
  <:panel label="a">x</:panel>
</.tabs>|)
      assert Floki.attribute(doc, "[role=tablist]", "data-variant") == ["segmented"]

      assert_raise ArgumentError, ~r/needs an id/, fn ->
        rendered_to_string(~H|<.tabs>
  <:panel label="a">x</:panel>
</.tabs>|)
      end
    end
  end

  test "on_close adds a cross beside the tab, for the mouse, and says that Delete works" do
    assigns = %{nothing: nil}

    doc =
      parse(~H"""
      <.tabs_list id="files" active_tab="a" aria-label="Files">
        <:tab name="a" phx-click="show" on_close="close">A</:tab>
        <:tab name="b" on_close={@nothing}>B</:tab>
      </.tabs_list>
      """)

    assert [{"button", _, _}] = cross = Floki.find(doc, ".lui-tab-close")
    assert Floki.attribute(cross, "phx-click") == ["close"]
    assert Floki.attribute(cross, "phx-value-tab") == ["a"]
    assert Floki.attribute(cross, "tabindex") == ["-1"]
    assert Floki.attribute(cross, "aria-hidden") == ["true"]
    assert Floki.attribute(doc, "[role=tab]", "aria-keyshortcuts") == ["Delete"]
    assert Floki.find(doc, "[role=tab] button") == []
  end
end
