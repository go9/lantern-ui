defmodule LanternUI.ZagWidgetsTest do
  @moduledoc """
  Zag-driven widget rollout A (flicker #3416, step 2, PR A + PR B).

  Switch, radio, menu, accordion, slider, tabs and pagination render Zag anatomy (`data-scope` + `data-part`) under the
  unchanged public attrs and `lui-*` styling, with `data-zag` marking roots
  the owning hook lazily upgrades to a `@zag-js/*` machine. Native inputs
  stay the form surface for switch/radio.
  """
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  alias LanternUI.Components.Accordion
  alias LanternUI.Components.Radio
  alias LanternUI.Components.Slider
  alias LanternUI.Components.Switch
  alias LanternUI.Components.Tabs

  defp render(fun, assigns \\ %{}) do
    fun.(Map.put(assigns, :__changed__, nil)) |> rendered_to_string()
  end

  describe "switch/1 zag markup" do
    test "hook root carries data-zag and the native form contract is intact" do
      html =
        render(fn assigns ->
          ~H"""
          <Switch.switch id="s1" name="notify" checked label="Notifications" />
          """
        end)

      assert html =~ ~s(phx-hook="LanternSwitch")
      assert html =~ ~s(data-zag)
      assert html =~ ~s(id="s1-switch")
      assert html =~ ~s(data-input-id="s1")
      assert html =~ ~s(data-default-value="true")
      assert html =~ ~s(data-scope="switch" data-part="root")
      assert html =~ ~s(data-scope="switch" data-part="control")
      assert html =~ ~s(data-scope="switch" data-part="thumb")
      # native form contract: hidden unchecked value + named checkbox
      assert html =~ ~s(type="hidden" name="notify" value="false")
      assert html =~ ~s(type="checkbox")
      assert html =~ ~s(id="s1")
      assert html =~ ~s(class="lui-switch-input")
    end

    test "controlled mode renders the server value" do
      html =
        render(fn assigns ->
          ~H"""
          <Switch.switch id="s1" name="notify" controlled checked={false} />
          """
        end)

      assert html =~ ~s(data-controlled)
      assert html =~ ~s(data-value="false")
    end
  end

  describe "radio/1 zag markup" do
    test "fieldset root carries data-zag and native inputs stay the form surface" do
      html =
        render(fn assigns ->
          ~H"""
          <Radio.radio name="plan" value="pro" label="Plan">
            <:radio value="basic" label="Basic" />
            <:radio value="pro" label="Pro" />
          </Radio.radio>
          """
        end)

      assert html =~ ~s(phx-hook="LanternRadio")
      assert html =~ ~s(data-zag)
      assert html =~ ~s(data-scope="radio-group" data-part="root")
      assert html =~ ~s(data-name="plan")
      assert html =~ ~s(data-default-value="pro")
      assert html =~ ~s(data-scope="radio-group" data-part="item")
      assert html =~ ~s(data-scope="radio-group" data-part="item-control")
      assert html =~ ~s(type="radio")
      assert html =~ ~s(name="plan")
      assert html =~ ~r/value="pro"[^>]*checked/
    end

    test "controlled mode renders the server value" do
      html =
        render(fn assigns ->
          ~H"""
          <Radio.radio name="plan" value="basic" controlled>
            <:radio value="basic" label="Basic" />
            <:radio value="pro" label="Pro" />
          </Radio.radio>
          """
        end)

      assert html =~ ~s(data-controlled)
      assert html =~ ~s(data-value="basic")
    end
  end

  describe "accordion/1 zag markup" do
    test "hook root is the Zag root; items carry stable ids and anatomy" do
      html =
        render(fn assigns ->
          ~H"""
          <Accordion.accordion id="faq">
            <Accordion.accordion_item id="ship" expanded>
              <:header>Shipping</:header>
              <:panel>Worldwide.</:panel>
            </Accordion.accordion_item>
            <Accordion.accordion_item id="ret">
              <:header>Returns</:header>
              <:panel>Thirty days.</:panel>
            </Accordion.accordion_item>
          </Accordion.accordion>
          """
        end)

      assert html =~ ~s(phx-hook="LanternAccordion")
      assert html =~ ~s(data-zag)
      assert html =~ ~s(data-scope="accordion" data-part="root")
      assert html =~ ~s(data-scope="accordion" data-part="item")
      assert html =~ ~s(data-scope="accordion" data-part="item-trigger")
      assert html =~ ~s(data-scope="accordion" data-part="item-content")
      assert html =~ ~s(id="ship-trigger")
      assert html =~ ~s(id="ship-panel")
      assert html =~ ~s(data-value="ship")
    end

    test "controlled mode renders the server value" do
      html =
        render(fn assigns ->
          ~H"""
          <Accordion.accordion id="faq" value={["ret"]}>
            <Accordion.accordion_item id="ship">
              <:header>Shipping</:header>
              <:panel>Worldwide.</:panel>
            </Accordion.accordion_item>
            <Accordion.accordion_item id="ret">
              <:header>Returns</:header>
              <:panel>Thirty days.</:panel>
            </Accordion.accordion_item>
          </Accordion.accordion>
          """
        end)

      assert html =~ ~s(data-controlled)
      assert html =~ ~s(data-value="[&quot;ret&quot;]")
    end
  end

  describe "slider/1 zag markup" do
    test "hook root carries data-zag and the hidden input stays the form surface" do
      html =
        render(fn assigns ->
          ~H"""
          <Slider.slider id="vol" name="volume" value={40} label="Volume" />
          """
        end)

      assert html =~ ~s(phx-hook="LanternSlider")
      assert html =~ ~s(data-zag)
      assert html =~ ~s(id="vol-slider")
      assert html =~ ~s(data-scope="slider" data-part="root")
      assert html =~ ~s(data-scope="slider" data-part="control")
      assert html =~ ~s(data-scope="slider" data-part="range")
      assert html =~ ~s(data-scope="slider" data-part="thumb")
      assert html =~ ~s(type="hidden")
      assert html =~ ~s(name="volume" value="40")
      assert html =~ ~s(role="slider")
    end
  end

  describe "tabs_list/1 zag markup" do
    test "hooked tablists carry data-zag and trigger anatomy; links intact" do
      html =
        render(fn assigns ->
          ~H"""
          <Tabs.tabs_list id="scope" active_tab="all">
            <:tab name="all" patch="/tickets">All</:tab>
            <:tab name="active" patch="/tickets?scope=active">Active</:tab>
          </Tabs.tabs_list>
          """
        end)

      assert html =~ ~s(phx-hook="LanternTabs")
      assert html =~ ~s(data-zag)
      assert html =~ ~s(data-scope="tabs")
      assert html =~ ~s(data-active-tab="all")
      assert html =~ ~s(data-part="trigger")
      assert html =~ ~s(data-value="all")
      assert html =~ ~s(href="/tickets")
      assert html =~ ~s(role="tab")
    end

    test "radiogroup lists stay off Zag on the legacy keyboard path" do
      html =
        render(fn assigns ->
          ~H"""
          <Tabs.tabs_list id="scope" role="radiogroup">
            <:tab name="all">All</:tab>
          </Tabs.tabs_list>
          """
        end)

      assert html =~ ~s(phx-hook="LanternTabs")
      # The attribute; the mounted command's selector also spells it.
      refute html =~ ~r/\sdata-zag[\s>=]/
    end

    test "a panel is in the page only while active" do
      panel = fn active ->
        render(
          fn assigns ->
            ~H|<Tabs.tabs_panel name="files" active={@on}>report.pdf</Tabs.tabs_panel>|
          end,
          %{on: active}
        )
      end

      assert panel.(true) =~ "report.pdf"
      refute panel.(false) =~ "report.pdf"
    end
  end
end

defmodule LanternUI.TabsListStateTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  alias LanternUI.Components.Tabs

  test "the open tab and the look follow the attributes" do
    assigns = %{__changed__: nil}

    doc =
      ~H"""
      <Tabs.tabs_list id="t" active_tab="b" variant="underline" size="sm" on_change="pick">
        <:tab name="a">A</:tab>
        <:tab name="b">B</:tab>
      </Tabs.tabs_list>
      """
      |> rendered_to_string()
      |> Floki.parse_fragment!()

    read = &(doc |> Floki.find(&1) |> Floki.attribute(&2))

    assert read.("button", "aria-selected") == ["false", "true"]
    assert read.("button", "tabindex") == ["-1", "0"]
    assert read.(".lui-tab-active", "data-value") == ["b"]
    assert read.("#t", "data-active-tab") == ["b"]
    assert read.("#t", "data-variant") == ["underline"]
    assert read.("#t", "data-size") == ["sm"]
    assert read.("#t", "data-on-change") == ["pick"]
    assert read.("#t", "class") == ["lui-tabs-list"]
  end

  test "optional attributes accept nil" do
    assigns = %{__changed__: nil}

    html =
      rendered_to_string(~H"""
      <Tabs.tabs id={nil} class={nil}>
        <Tabs.tabs_list
          id={nil}
          active_tab={nil}
          on_change={nil}
          on_change_client={nil}
          variant={nil}
          size={nil}
          class={nil}
        >
          <:tab name="a" patch={nil} navigate={nil} href={nil} disabled={nil} class={nil}>A</:tab>
        </Tabs.tabs_list>
        <Tabs.tabs_panel name="a" active={nil} class={nil}>A</Tabs.tabs_panel>
      </Tabs.tabs>
      """)

    assert html =~ ~s(data-variant="segmented")
    assert html =~ ~s(data-size="md")
    assert html =~ ~s(tabindex="0")
    refute html =~ "tabpanel"
  end
end
