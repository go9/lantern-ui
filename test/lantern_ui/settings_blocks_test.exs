defmodule LanternUI.SettingsBlocksTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  alias LanternUI.ARIAConformance
  alias LanternUI.Components.Settings

  defp render(fun, assigns \\ %{}),
    do: fun.(Map.put(assigns, :__changed__, nil)) |> rendered_to_string()

  defp page(assigns) do
    ~H"""
    <Settings.settings_page title="Account" layout="stacked">
      <:nav patch="/s" active>General</:nav>
      <:nav patch="/s/members">Members</:nav>
      <Settings.settings_form for={%{}} id="profile" title="Profile" dirty={@dirty}>
        fields
      </Settings.settings_form>
      <Settings.settings_section id="plan" title="Plan">Team</Settings.settings_section>
      <Settings.danger_zone id="danger" title="Careful">
        <Settings.danger_zone_item title="Delete account">
          <:actions><button type="button">Delete</button></:actions>
        </Settings.danger_zone_item>
      </Settings.danger_zone>
    </Settings.settings_page>
    """
  end

  defp text(doc, selector), do: doc |> Floki.find(selector) |> Floki.text() |> String.trim()

  test "every block shows the title it was given, and each section is named by it" do
    doc = render(&page/1, %{dirty: false}) |> Floki.parse_fragment!()

    assert text(doc, ".lui-settings-page-title") == "Account"
    assert text(doc, "form#profile #profile-section-title") == "Profile"
    assert text(doc, "#plan-title") == "Plan"
    assert text(doc, "#danger-title") == "Careful"
    assert text(doc, ".lui-danger-zone-item-title") == "Delete account"
    assert Floki.attribute(doc, "#plan", "aria-labelledby") == ["plan-title"]
    assert text(doc, "[aria-current=page]") == "General"
  end

  test "Save is off until the form is dirty, and the status says why it is on" do
    clean = render(&page/1, %{dirty: false}) |> Floki.parse_fragment!()
    dirty = render(&page/1, %{dirty: true}) |> Floki.parse_fragment!()

    assert Floki.attribute(clean, "button[type=submit]", "disabled") == ["disabled"]
    assert Floki.attribute(dirty, "button[type=submit]", "disabled") == []
    assert Floki.attribute(clean, "button:not([hidden])", "aria-disabled") == ["true"]
    assert Floki.attribute(clean, "button:not([hidden])", "data-saved") == ["true"]
    assert Floki.attribute(dirty, "button", "data-saved") == ["false"]
    assert text(clean, "[role=status]") == ""
    assert text(dirty, "[role=status]") == "Unsaved changes"
  end

  # LiveView finds a form by its id after a reconnect; the browser part is in test/qa/navigation.mjs.
  test "a form has the id it is given, and without one it does not compile quietly" do
    doc = render(&page/1, %{dirty: false}) |> Floki.parse_fragment!()
    assert Floki.attribute(doc, "form", "id") == ["profile"]

    id = Enum.find(Settings.__components__().settings_form.attrs, &(&1.name == :id))
    assert id.required
  end

  test "optional attributes accept nil" do
    html =
      render(fn assigns ->
        ~H"""
        <Settings.settings_page
          title="A"
          description={nil}
          layout={nil}
          panel={nil}
          nav_label={nil}
          class={nil}
        >
          <:nav>General</:nav>
          <Settings.settings_form
            for={%{}}
            title="B"
            description={nil}
            id="b"
            dirty={nil}
            save_label={nil}
            dirty_label={nil}
            class={nil}
          >
            x
          </Settings.settings_form>
          <Settings.danger_zone title={nil} description={nil} id={nil}>
            <Settings.danger_zone_item title="C" description={nil}>
              <:actions>a</:actions>
            </Settings.danger_zone_item>
          </Settings.danger_zone>
        </Settings.settings_page>
        """
      end)

    assert html =~ ~s(data-layout="split")
    assert html =~ ~s(data-panel="narrow")
    assert html =~ ~s(aria-label="Settings sections")
    assert html =~ "Danger zone"
    assert html =~ ~r/>\s*Save\s*</
  end

  test "passes the structural ARIA conformance gate" do
    assert ARIAConformance.audit(render(&page/1, %{dirty: true})) == []
  end

  test "an area is a link of any kind, and text without a target" do
    doc =
      render(fn assigns ->
        ~H"""
        <Settings.settings_page title="A" layout="stacked">
          <:nav href="/billing">Billing</:nav>
          <:nav active>General</:nav>
          x
        </Settings.settings_page>
        """
      end)
      |> Floki.parse_fragment!()

    assert Floki.attribute(doc, "a.lui-settings-nav-item", "href") == ["/billing"]
    assert text(doc, "span.lui-settings-nav-item[aria-current=page]") == "General"
  end

  test "layout and panel reach the page" do
    html =
      render(fn assigns ->
        ~H|<Settings.settings_page title="A" layout="stacked" panel="wide">x</Settings.settings_page>|
      end)

    assert html =~ ~s(data-layout="stacked")
    assert html =~ ~s(data-panel="wide")
  end
end
