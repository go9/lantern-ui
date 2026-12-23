defmodule LanternUI.ComponentsTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  defp render(fun, assigns \\ %{}) do
    fun.(Map.put(assigns, :__changed__, nil)) |> rendered_to_string()
  end

  describe "icon/1" do
    test "renders an inline svg with the named path" do
      html =
        render(fn assigns ->
          ~H"""
          <LanternUI.Components.Icon.icon name="chevron-down" />
          """
        end)

      assert html =~ ~s(class="lui-icon")
      assert html =~ ~s(aria-hidden="true")
      assert html =~ "<path"
    end
  end

  describe "input/1" do
    test "renders label, help text, and the input" do
      html =
        render(fn assigns ->
          ~H"""
          <LanternUI.Components.Form.input
            id="email"
            name="email"
            value="a@b.c"
            label="Email"
            help_text="Billing."
          />
          """
        end)

      assert html =~ "lui-label"
      assert html =~ "Email"
      assert html =~ ~s(value="a@b.c")
      assert html =~ "Billing."
      refute html =~ "lui-error"
    end

    test "errors flip aria-invalid and suppress help text" do
      html =
        render(fn assigns ->
          ~H"""
          <LanternUI.Components.Form.input
            id="x"
            name="x"
            value=""
            errors={["is required"]}
            help_text="hint"
          />
          """
        end)

      assert html =~ ~s(aria-invalid="true")
      assert html =~ ~s(aria-describedby="x-error")
      assert html =~ "is required"
      refute html =~ "hint"
    end

    test "FormField clause extracts id/name/value" do
      form = Phoenix.Component.to_form(%{"title" => "hello"}, as: :post)

      html =
        render(
          fn assigns ->
            ~H"""
            <LanternUI.Components.Form.input field={@form[:title]} label="Title" />
            """
          end,
          %{form: form}
        )

      assert html =~ ~s(name="post[title]")
      assert html =~ ~s(id="post_title")
      assert html =~ ~s(value="hello")
    end

    test "prefix/suffix slots render inside the wrap" do
      html =
        render(fn assigns ->
          ~H"""
          <LanternUI.Components.Form.input id="q" name="q" value="">
            <:inner_prefix>PRE</:inner_prefix>
            <:inner_suffix>SUF</:inner_suffix>
          </LanternUI.Components.Form.input>
          """
        end)

      assert html =~ "PRE"
      assert html =~ "SUF"
      assert html =~ "lui-inner-affix"
    end

    test "hidden type renders a bare input" do
      html =
        render(fn assigns ->
          ~H"""
          <LanternUI.Components.Form.input type="hidden" id="h" name="h" value="v" />
          """
        end)

      assert html =~ ~s(type="hidden")
      refute html =~ "lui-field"
    end
  end

  describe "translate_error/1" do
    test "does not stringify opts the message never references (unique-constraint regression)" do
      # A unique-constraint error carries a non-stringifiable list in its opts.
      # Eagerly calling to_string(value) raised ArgumentError and crashed the
      # whole render of any "has already been taken" form.
      msg =
        LanternUI.Components.Form.translate_error(
          {"has already been taken", [constraint: :unique, fields: [:email]]}
        )

      assert msg == "has already been taken"
    end

    test "still interpolates bindings the message does reference" do
      assert LanternUI.Components.Form.translate_error(
               {"should be at least %{count} character(s)", [count: 8, fields: [:password]]}
             ) == "should be at least 8 character(s)"
    end
  end

  describe "popover/1" do
    test "renders trigger + content on the overlay runtime, panel hidden until opened" do
      html =
        render(fn assigns ->
          ~H"""
          <LanternUI.Components.Popover.popover placement="bottom-end">
            <button>Filters</button>
            <:content>
              <div id="panel-body">Body</div>
            </:content>
          </LanternUI.Components.Popover.popover>
          """
        end)

      assert html =~ ~s(phx-hook="LanternOverlay")
      assert html =~ ~s(data-placement="bottom-end")
      assert html =~ ~s(data-zag)
      assert html =~ ~s(data-scope="popover" data-part="trigger")
      assert html =~ ~s(data-scope="popover" data-part="positioner")
      assert html =~ ~s(data-scope="popover" data-part="content")
      assert html =~ "Filters"
      assert html =~ "Body"
      # a surface, not a menu — it holds inputs, so it must not be role=menu
      assert html =~ ~s(role="dialog")
      refute html =~ ~s(role="menu")
      assert html =~ "hidden"
    end

    test "auto-generates an id when omitted" do
      html =
        render(fn assigns ->
          ~H"""
          <LanternUI.Components.Popover.popover>
            <button>t</button>
            <:content>c</:content>
          </LanternUI.Components.Popover.popover>
          """
        end)

      assert html =~ ~s(id="lui-popover-)
    end

    test "solid text tokens newer than an app's own theme fall back to white" do
      css = File.read!("assets/css/lantern_ui.css")
      uses = Regex.scan(~r/var\(--lantern-(?:success|warning)-fg[^)]*\)/, css) |> List.flatten()
      assert length(uses) == 6
      assert Enum.reject(uses, &(&1 =~ "-fg, #ffffff)")) == []
    end

    test "panel fades and scales from the trigger over the duration token" do
      css = File.read!("assets/css/lantern_ui.css")

      assert css =~ "lui-popover-in"
      assert css =~ "lui-popover-out"

      assert css =~
               ~r/\.lui-popover-panel \{[^}]*animation: lui-popover-in var\(--lantern-duration\)/

      assert css =~ ~r/\.lui-popover\[data-closing\] \.lui-popover-panel \{[^}]*lui-popover-out/
      assert css =~ ~r/@media \(prefers-reduced-motion: reduce\) \{[^}]*\.lui-popover-panel/
    end
  end

  describe "use LanternUI registry" do
    test "exposes the new component groups" do
      keys = LanternUI.__components__() |> Map.keys() |> Enum.sort()

      assert keys == [
               :accordion,
               :action_bar,
               :activity_feed,
               :agent_rail,
               :alert,
               :alert_dialog,
               :autocomplete,
               :avatar,
               :badge,
               :breadcrumb,
               :button,
               :calendar,
               :card,
               :charts,
               :checkbox,
               :cite_chip,
               :cockpit_dock,
               :collapsible,
               :color_input,
               :command,
               :copy_button,
               :data_table,
               :date_picker,
               :date_range_popover,
               :datetime_field,
               :decision_row,
               :description_list,
               :diff_viewer,
               :dropdown,
               :editable,
               :empty_state,
               :evidence_badge,
               :file_upload,
               :filter_bar,
               :flow_canvas,
               :form,
               :funnel_line,
               :gantt,
               :host_badge,
               :icon,
               :icon_button,
               :info_tip,
               :inspector,
               :kbd,
               :layout,
               :list_row,
               :loading,
               :log_view,
               :matrix_table,
               :media_tile,
               :menu,
               :message,
               :message_scroller,
               :message_scroller_item,
               :meter,
               :modal,
               :navlist,
               :page,
               :pagination,
               :passage,
               :popover,
               :price_cell,
               :price_cell_group,
               :price_grid,
               :progress,
               :progress_ring,
               :prose,
               :provenance_badge,
               :radio,
               :relative_time,
               :resource_list,
               :scroll_area,
               :secret_dialog,
               :segmented,
               :select,
               :separator,
               :settings,
               :sheet,
               :shortcut,
               :side_panel,
               :skeleton,
               :slider,
               :sortable,
               :split_pane,
               :stage_strip,
               :stat,
               :state_glyph,
               :status_dot,
               :status_trail,
               :step_glyph,
               :steps,
               :switch,
               :table,
               :tabs,
               :tags_input,
               :textarea,
               :theme,
               :thumbnail,
               :timeline,
               :toast,
               :toggle_group,
               :tooltip,
               :top_shell,
               :topology_svg,
               :tree,
               :waterfall
             ]
    end
  end
end
