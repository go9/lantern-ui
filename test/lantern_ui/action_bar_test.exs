defmodule LanternUI.ActionBarTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  alias LanternUI.Components.ActionBar

  defp render(fun, assigns \\ %{}) do
    fun.(Map.put(assigns, :__changed__, nil)) |> rendered_to_string()
  end

  describe "action_bar/1" do
    test "an action is a button and an item of the menu" do
      html =
        render(fn assigns ->
          ~H"""
          <ActionBar.action_bar
            id="page-actions"
            more_actions_label="More"
            actions={[
              %{
                :"phx-click" => "save",
                :"phx-value-record-id" => "r-1",
                id: "save",
                label: "Save",
                icon: "check",
                priority: 10
              },
              %{id: "export", label: "Export", navigate: "/export"},
              %{:"phx-click" => "delete", id: "delete", label: "Delete", destructive: true}
            ]}
          />
          """
        end)

      doc = Floki.parse_fragment!(html)
      assert Floki.find(doc, "[phx-hook='LanternActionBar']") == []
      assert Floki.find(doc, "#page-actions-action-c2F2ZQ-inline") != []
      assert Floki.find(doc, "#page-actions-action-c2F2ZQ-menu") != []

      assert Floki.attribute(
               Floki.find(doc, "#page-actions-action-c2F2ZQ-inline"),
               "phx-value-record-id"
             ) ==
               ["r-1"]

      assert Floki.attribute(
               Floki.find(doc, "#page-actions-action-c2F2ZQ-menu"),
               "phx-value-record-id"
             ) ==
               ["r-1"]

      assert Floki.find(doc, "#page-actions-action-ZXhwb3J0-inline") != []
      assert Floki.find(doc, "#page-actions-action-ZXhwb3J0-menu[href='/export']") != []
      assert Floki.find(doc, "#page-actions-action-ZGVsZXRl-inline") != []
      assert Floki.find(doc, "#page-actions-action-ZGVsZXRl-menu[data-danger]") != []
      assert Floki.find(doc, "[role='menu']") != []
      assert Floki.find(doc, "[data-part='trigger'] > button[aria-label='More']") != []
    end

    test "scopes duplicate action ids to their own bars" do
      html =
        render(fn assigns ->
          ~H"""
          <div>
            <ActionBar.action_bar
              id="left"
              actions={[%{id: "edit", label: "Edit"}, %{id: "copy", label: "Copy"}]}
            />
            <ActionBar.action_bar
              id="right"
              actions={[%{id: "edit", label: "Edit"}, %{id: "copy", label: "Copy"}]}
            />
          </div>
          """
        end)

      doc = Floki.parse_fragment!(html)
      assert length(Floki.find(doc, "#left-action-ZWRpdA-inline")) == 1
      assert length(Floki.find(doc, "#left-action-ZWRpdA-menu")) == 1
      assert length(Floki.find(doc, "#right-action-ZWRpdA-inline")) == 1
      assert length(Floki.find(doc, "#right-action-ZWRpdA-menu")) == 1
    end

    test "one action has no menu that repeats it, unless it is only in the menu" do
      html =
        render(fn assigns ->
          ~H"""
          <div>
            <ActionBar.action_bar id="one" actions={[%{id: "edit", label: "Edit"}]} />
            <ActionBar.action_bar
              id="hidden"
              actions={[%{id: "edit", label: "Edit", promotable: false}]}
            />
          </div>
          """
        end)

      doc = Floki.parse_fragment!(html)
      assert length(Floki.find(doc, "#one-action-ZWRpdA-inline")) == 1
      assert Floki.find(doc, "#one [role='menu']") == []
      assert length(Floki.find(doc, "#hidden [role='menuitem']")) == 1
    end

    test "encodes unusual descriptor ids in the bar-prefixed DOM ids" do
      html =
        render(fn assigns ->
          ~H"""
          <ActionBar.action_bar
            id="safe-actions"
            actions={[%{id: "delete:item", label: "Delete"}, %{id: "copy", label: "Copy"}]}
          />
          """
        end)

      doc = Floki.parse_fragment!(html)
      [inline] = Floki.find(doc, ".lui-action-bar-action[data-action-id='delete:item'] button")
      [menu_item] = Floki.find(doc, "[role='menuitem'][data-action-id='delete:item']")
      [inline_id] = Floki.attribute(inline, "id")
      [menu_id] = Floki.attribute(menu_item, "id")

      assert inline_id == "safe-actions-action-ZGVsZXRlOml0ZW0-inline"
      assert menu_id == "safe-actions-action-ZGVsZXRlOml0ZW0-menu"
      refute inline_id =~ ~r/[\s:]/
      refute menu_id =~ ~r/[\s:]/
    end

    test "rejects repeated action ids within the same bar" do
      assert_raise ArgumentError, ~r/action ids must be unique within an action bar/, fn ->
        render(fn assigns ->
          ~H"""
          <ActionBar.action_bar
            id="duplicate-actions"
            actions={[
              %{id: "edit", label: "Edit"},
              %{id: "edit", label: "Edit again"}
            ]}
          />
          """
        end)
      end
    end

    # CSS hides an item while its button shows, and the menu when all have one.
    test "the menu knows which button an action has" do
      menu = fn actions ->
        doc =
          Floki.parse_fragment!(
            render(fn assigns -> ~H|<ActionBar.action_bar id="bar" actions={@actions} />| end, %{
              actions: actions
            })
          )

        {Floki.attribute(doc, ".lui-action-bar-menu", "data-fits"),
         for item <- Floki.find(doc, "[role='menuitem']") do
           {hd(Floki.attribute(item, "data-action-id")), Floki.attribute(item, "data-button")}
         end}
      end

      send = %{id: "send", label: "Send", priority: 2}
      edit = %{id: "edit", label: "Edit", priority: 1}

      assert menu.([edit, send]) == {["2"], [{"edit", ["2"]}, {"send", ["1"]}]}

      assert menu.([edit, send, %{id: "refund", label: "Refund", enabled: false}]) ==
               {[], [{"edit", ["2"]}, {"send", ["1"]}, {"refund", []}]}
    end

    test "promotion order follows priority then source order and leaves destructive menu items last" do
      html =
        render(fn assigns ->
          ~H"""
          <ActionBar.action_bar
            id="ordered"
            actions={[
              %{id: "low", label: "Low", priority: 1},
              %{id: "high", label: "High", priority: 30},
              %{id: "tie-first", label: "First tie", priority: 20},
              %{id: "locked", label: "Locked", priority: 100, enabled: false},
              %{id: "disabled", label: "Disabled", priority: 95, disabled: true},
              %{id: "background", label: "Background", priority: 90, promotable: false},
              %{id: "tie-second", label: "Second tie", priority: 20},
              %{id: "middle", label: "Middle", priority: 10},
              %{id: "delete", label: "Delete", priority: 0, destructive: true}
            ]}
          />
          """
        end)

      doc = Floki.parse_fragment!(html)

      inline_actions = Floki.find(doc, "#ordered .lui-action-bar-action")

      inline_order =
        Enum.map(inline_actions, fn action ->
          [id] = Floki.attribute(action, "data-action-id")
          id
        end)

      assert inline_order == ["high", "tie-first", "tie-second"]

      menu_order =
        doc
        |> Floki.find("#ordered [role='menuitem']")
        |> Enum.map(fn item -> Floki.attribute(item, "data-action-id") |> hd() end)

      assert menu_order == [
               "low",
               "high",
               "tie-first",
               "locked",
               "disabled",
               "background",
               "tie-second",
               "middle",
               "delete"
             ]
    end

    test "keeps disabled actions in More with their reason and renders a dismissible notice" do
      html =
        render(fn assigns ->
          ~H"""
          <ActionBar.action_bar
            id="page-actions"
            notice={%{id: "sync-4", tone: "promo", title: "Update", body: "Ready"}}
            on_dismiss="dismiss_notice"
            dismiss_label="Hide update"
            actions={[
              %{id: "locked", label: "Locked", enabled: false, disabled_reason: "Requires access"},
              %{id: "disabled", label: "Disabled", disabled: true, disabled_reason: "Unavailable"}
            ]}
          />
          """
        end)

      doc = Floki.parse_fragment!(html)
      assert [notice] = Floki.find(doc, "[data-action-bar-notice][data-color='promo']")
      assert Floki.attribute(notice, "data-notice-id") == ["sync-4"]
      assert Floki.attribute(notice, "data-tone-slots") == ["data-tone-slots"]
      assert Floki.attribute(notice, "role") == ["status"]

      assert Floki.find(doc, "[phx-hook='LanternActionBar']") == []
      assert [click] = doc |> Floki.find("[data-part='dismiss']") |> Floki.attribute("phx-click")
      assert click =~ "dismiss_notice"
      assert click =~ "sync-4"

      assert Floki.attribute(Floki.find(doc, "[data-part='dismiss']"), "aria-label") == [
               "Hide update"
             ]

      assert Floki.find(doc, "button#page-actions-action-bG9ja2Vk-menu[aria-disabled]") != []

      assert Floki.text(Floki.find(doc, "#page-actions-action-bG9ja2Vk-menu")) =~
               "Requires access"

      assert Floki.find(doc, "button#page-actions-action-ZGlzYWJsZWQ-menu[aria-disabled]") != []
      assert Floki.text(Floki.find(doc, "#page-actions-action-ZGlzYWJsZWQ-menu")) =~ "Unavailable"
      assert Floki.attribute(notice, "data-server-dismissed") == ["false"]
      assert Floki.attribute(notice, "aria-label") == ["Update. Ready"]
    end

    test "server dismissal is rendered as hidden state" do
      html =
        render(fn assigns ->
          ~H"""
          <ActionBar.action_bar
            id="page-actions"
            dismissed
            notice={%{id: "sync-4", title: "Update", body: "Ready"}}
          />
          """
        end)

      doc = Floki.parse_fragment!(html)

      assert [notice] =
               Floki.find(doc, "[data-action-bar-notice][hidden][phx-hook='LanternActionBar']")

      assert Floki.attribute(notice, "data-dismissal-key") == ["page-actions:sync-4"]
      assert Floki.attribute(notice, "data-server-dismissed") == ["true"]
    end

    test "danger notices use alert semantics on first render" do
      html =
        render(fn assigns ->
          ~H"""
          <ActionBar.action_bar id="danger" notice={%{id: "incident", tone: "danger", title: "Failed"}} />
          """
        end)

      assert [notice] =
               Floki.parse_fragment!(html) |> Floki.find("[data-action-bar-notice][role='alert']")

      assert Floki.text(notice) =~ "Failed"
    end
  end
end
