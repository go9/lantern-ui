defmodule LanternUI.SettingsTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  alias LanternUI.Components.Navlist
  alias LanternUI.Components.Settings
  alias LanternUI.Components.Tabs

  defp render(fun, assigns \\ %{}) do
    fun.(Map.put(assigns, :__changed__, nil)) |> rendered_to_string()
  end

  defp parse(html), do: Floki.parse_fragment!(html)
  defp q(doc, selector), do: Floki.find(doc, selector)
  defp text(nodes), do: nodes |> Floki.text() |> String.trim()

  describe "settings_page/1" do
    test "renders title, subtitle, actions and patch tabs" do
      html =
        render(
          fn assigns ->
            ~H"""
            <Settings.settings_page title="Account" description="Manage your account.">
              <:actions><button>Export</button></:actions>
              <:tabs>
                <Tabs.tabs_list active_tab={@tab} aria-label="Settings">
                  <:tab name="general" patch="/settings">General</:tab>
                  <:tab name="connection" patch="/settings?tab=connection">Connection</:tab>
                </Tabs.tabs_list>
              </:tabs>
              <p>body</p>
            </Settings.settings_page>
            """
          end,
          %{tab: "connection"}
        )

      doc = parse(html)
      assert text(q(doc, "h2.lui-settings-page-title")) == "Account"
      assert text(q(doc, "p.lui-settings-page-subtitle")) == "Manage your account."
      assert html =~ "Export"

      active = q(doc, ".lui-settings-page-tabs [aria-selected=true]")
      assert Floki.attribute(active, "href") == ["/settings?tab=connection"]
      assert Floki.attribute(active, "data-phx-link") == ["patch"]
    end

    test "omits subtitle, actions and tabs wrappers when not given" do
      html =
        render(fn assigns ->
          ~H"""
          <Settings.settings_page title="Account">
            <p>body</p>
          </Settings.settings_page>
          """
        end)

      refute html =~ "lui-settings-page-subtitle"
      refute html =~ "lui-settings-page-actions"
      refute html =~ "lui-settings-page-tabs"
    end
  end

  describe "settings_page/1 nav_headings" do
    test "marks the page only when the headings are strong" do
      page = fn assigns ->
        ~H"""
        <Settings.settings_page nav_headings={@headings}>
          <:nav group="Project" href="/s" active>General</:nav>
          <p>body</p>
        </Settings.settings_page>
        """
      end

      assert render(page, %{headings: "strong"}) =~ ~s(data-nav-headings="strong")
      refute render(page, %{headings: "muted"}) =~ "data-nav-headings"
    end
  end

  describe "settings_section/1" do
    test "renders label column, fields and right-aligned actions, labelled by its title" do
      html =
        render(fn assigns ->
          ~H"""
          <Settings.settings_section id="profile" title="Profile" description="Your name.">
            <input name="name" />
            <:actions><button type="submit">Save</button></:actions>
          </Settings.settings_section>
          """
        end)

      doc = parse(html)
      section = q(doc, "section.lui-settings-section#profile")
      assert Floki.attribute(section, "aria-labelledby") == ["profile-title"]
      assert text(q(doc, "h3#profile-title")) == "Profile"
      assert text(q(doc, ".lui-settings-section-desc")) == "Your name."

      assert Enum.count(q(doc, ".lui-settings-section-body > input")) == 1

      assert text(q(doc, ".lui-settings-section-body > .lui-settings-section-actions")) =~ "Save"
    end

    test "without id or actions renders no label wiring or footer" do
      html =
        render(fn assigns ->
          ~H"""
          <Settings.settings_section title="Profile"><input /></Settings.settings_section>
          """
        end)

      refute html =~ "aria-labelledby"
      refute html =~ "lui-settings-section-actions"
      refute html =~ "lui-settings-section-desc"
    end
  end

  describe "section dividers" do
    @css File.read!("assets/css/lantern_ui.css")

    test "draw between bare sections and between sections each wrapped in a form" do
      assert @css =~
               ":is(.lui-settings-section, :has(> .lui-settings-section)) + .lui-settings-section,"

      assert @css =~
               ":is(.lui-settings-section, :has(> .lui-settings-section)) + :has(> .lui-settings-section) > .lui-settings-section {\n  border-top: 1px solid var(--lantern-border);"

      html =
        render(fn assigns ->
          ~H"""
          <div>
            <.form for={%{}} as={:a}>
              <Settings.settings_section title="A"><input /></Settings.settings_section>
            </.form>
            <.form for={%{}} as={:b}>
              <Settings.settings_section title="B"><input /></Settings.settings_section>
            </.form>
          </div>
          """
        end)

      assert Enum.count(q(parse(html), "form + form > section.lui-settings-section")) == 1
    end

    test "native select reserves caret room at every size, after the size rules" do
      [_, after_sizes] =
        String.split(
          @css,
          ".lui-select-native, .lui-select-toggle, .lui-autocomplete-control { height: var(--lui-control-h-md);",
          parts: 2
        )

      assert after_sizes =~
               ".lui-field[data-size] .lui-select-native-wrap { --lui-select-px: var(--lui-px);"

      assert after_sizes =~
               ".lui-select-native, .lui-field[data-size] .lui-select-native {\n  padding-right: calc(var(--lui-select-px) + var(--lui-select-icon) + var(--lui-gap-8));"

      assert after_sizes =~
               ".lui-select-native-wrap .lui-select-caret { width: var(--lui-select-icon);"
    end
  end

  describe "danger_zone/1" do
    test "is a settings section with a bordered list of items" do
      html =
        render(fn assigns ->
          ~H"""
          <Settings.danger_zone id="danger">
            <Settings.danger_zone_item title="Delete account" description="Cannot be undone.">
              <:actions><button>Delete</button></:actions>
            </Settings.danger_zone_item>
            <Settings.danger_zone_item title="Transfer">
              <:actions><button>Transfer</button></:actions>
            </Settings.danger_zone_item>
          </Settings.danger_zone>
          """
        end)

      doc = parse(html)
      assert Enum.count(q(doc, "section.lui-settings-section.lui-danger-zone")) == 1
      assert text(q(doc, "h3#danger-title")) == "Danger zone"

      items = q(doc, ".lui-danger-zone-list > .lui-danger-zone-item")
      assert Enum.count(items) == 2
      assert html =~ "Cannot be undone."
      assert Enum.count(q(doc, ".lui-danger-zone-item-desc")) == 1
      assert text(q(doc, ".lui-danger-zone-item-action")) =~ "Delete"
    end
  end

  describe "navlink/1 with :item children" do
    defp group(assigns) do
      ~H"""
      <Navlist.navlink icon="adjustments-horizontal" open={@expanded}>
        Settings
        <:item navigate="/settings" active={@page == :general}>General</:item>
        <:item patch="/settings/workspace" active={@page == :workspace}>Workspace</:item>
      </Navlist.navlink>
      """
    end

    test "renders a details group, open when a child is active" do
      html = render(&group/1, %{page: :workspace, expanded: false})
      doc = parse(html)

      details = q(doc, "details.lui-navlink-group")
      assert Floki.attribute(details, "open") != []
      assert html =~ "ignore_attrs"
      assert text(q(doc, "summary.lui-navlink")) =~ "Settings"

      active = q(doc, ".lui-navlink-items > a[aria-current=page]")
      assert text(active) =~ "Workspace"
      assert Floki.attribute(active, "href") == ["/settings/workspace"]
      assert Enum.count(q(doc, ".lui-navlink-items > a")) == 2
    end

    test "renders closed when no child is active, open when expanded" do
      closed = parse(render(&group/1, %{page: :other, expanded: false}))
      assert Floki.attribute(q(closed, "details"), "open") == []
      assert Enum.count(q(closed, "[aria-current]")) == 0

      open = parse(render(&group/1, %{page: :other, expanded: true}))
      assert Floki.attribute(q(open, "details"), "open") != []
    end

    test "a navlink without items still renders a plain link" do
      html =
        render(fn assigns ->
          ~H"""
          <Navlist.navlink navigate="/x">X</Navlist.navlink>
          """
        end)

      refute html =~ "<details"
      assert html =~ ~s(href="/x")
    end
  end

  test "use LanternUI imports the settings components" do
    imports = LanternUI.__component_imports__(Settings)

    assert {:settings_page, 1} in imports
    assert {:settings_section, 1} in imports
    assert {:danger_zone, 1} in imports
    assert {:danger_zone_item, 1} in imports
  end

  describe "setting/1" do
    defp setting(assigns) do
      defaults = %{
        description: nil,
        saved: false,
        error: nil,
        disabled: false,
        disabled_reason: nil
      }

      render(
        fn assigns ->
          ~H"""
          <Settings.setting
            for="digest"
            label="Weekly digest"
            on_change="save"
            description={@description}
            saved={@saved}
            error={@error}
            disabled={@disabled}
            disabled_reason={@disabled_reason}
            class={nil}
          >
            <input id="digest" name="digest" />
          </Settings.setting>
          """
        end,
        Map.merge(defaults, assigns)
      )
      |> parse()
    end

    test "is its own form, with a label for the control, and does not save on a reconnect" do
      doc = setting(%{description: "Every Monday."})
      [form] = q(doc, "form#digest-setting")
      assert Floki.attribute(form, "phx-change") == ["save"]
      assert Floki.attribute(form, "phx-submit") == ["save"]
      assert Floki.attribute(form, "phx-auto-recover") == ["ignore"]
      assert text(q(doc, "label[for=digest]")) == "Weekly digest"
      assert text(q(doc, "#digest-setting-help")) == "Every Monday."
      assert Floki.attribute(doc, "fieldset", "aria-describedby") == ["digest-setting-help"]
      assert text(q(doc, "[role=status]")) == ""
    end

    test "says what happened, and an error wins" do
      assert text(q(setting(%{saved: true}), "[role=status]")) == "Saved"
      assert text(q(setting(%{saved: true, error: "No."}), "[role=status]")) == "No."
    end

    test "locked: the control is off, and the reason shows only then" do
      doc = setting(%{disabled: true, disabled_reason: "Set by Acme."})
      assert Floki.attribute(doc, "fieldset", "disabled") != []
      assert text(q(doc, "#digest-setting-help")) == "Set by Acme."
      assert q(setting(%{disabled_reason: "Set by Acme."}), "#digest-setting-help") == []
    end

    test "every optional attribute can be nil" do
      nothing = Map.new(~w(description saved error disabled disabled_reason)a, &{&1, nil})
      assert Floki.attribute(setting(nothing), "fieldset", "disabled") == []
    end
  end
end
