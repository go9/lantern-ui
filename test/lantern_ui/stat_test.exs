defmodule LanternUI.StatTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  alias LanternUI.Components.Stat

  defp render(fun, assigns \\ %{}) do
    fun.(Map.put(assigns, :__changed__, nil)) |> rendered_to_string()
  end

  test "stat_card renders a minimal unlinked metric without optional content" do
    html =
      render(fn assigns ->
        ~H"""
        <Stat.stat_card label="Open orders" value="42" />
        """
      end)

    assert [{"div", [{"class", "lui-dt-stat lui-dt-stat-static"}], children}] =
             Floki.parse_fragment!(html)

    assert Floki.find(Floki.parse_fragment!(html), ".lui-dt-stat-label") ==
             [{"span", [{"class", "lui-dt-stat-label"}], ["Open orders"]}]

    assert {"span", [{"class", "lui-dt-stat-value"}], ["42"]} in children
    refute html =~ "<a"
    refute html =~ "href="
    refute html =~ "lui-dt-stat-icon"
    refute html =~ "lui-dt-stat-sub"
    assert :binary.match(html, "Open orders") < :binary.match(html, "42")
  end

  test "stat_card renders a linked metric with icon, subtitle, and merged class" do
    html =
      render(fn assigns ->
        ~H"""
        <Stat.stat_card
          label="Shipped"
          value={128}
          description="Last 24 hours"
          icon="hero-truck"
          navigate="/orders?status=shipped"
          class="dashboard-stat"
        />
        """
      end)

    assert [{"a", attributes, _children}] = Floki.parse_fragment!(html)
    assert {"href", "/orders?status=shipped"} in attributes
    assert {"class", "lui-dt-stat dashboard-stat"} in attributes
    refute html =~ "lui-dt-stat-static"
    assert html =~ ~s(class="lui-dt-stat-icon hero-truck")
    assert html =~ ~s(aria-hidden="true")
    assert html =~ ~s(<span class="lui-dt-stat-sub">Last 24 hours</span>)
  end

  test "stat_grid requires slot labels and accepts values from attributes or inner content" do
    html =
      render(
        fn assigns ->
          ~H"""
          <Stat.stat_grid id="order-stats" class="dashboard-grid" aria-label="Order summary">
            <:stat label="Open" value={42} />
            <:stat label="Packed">{@packed}</:stat>
            <:stat label="Shipped" value={128} href="/orders?status=shipped" />
          </Stat.stat_grid>
          """
        end,
        %{packed: 17}
      )

    assert html =~ ~s(id="order-stats")
    assert html =~ ~s(class="lui-dt-stats lui-stat-grid dashboard-grid")
    assert html =~ ~s(aria-label="Order summary")
    assert length(Regex.scan(~r/class="lui-dt-stat(?: |")/, html)) == 3
    assert html =~ ">42<"
    assert html =~ ">17<"
    assert html =~ ">128<"

    [stat_slot] = Stat.__components__().stat_grid.slots
    label_attr = Enum.find(stat_slot.attrs, &(&1.name == :label))
    value_attr = Enum.find(stat_slot.attrs, &(&1.name == :value))
    assert label_attr.required
    refute value_attr.required
  end

  test "long unbroken values retain their content and have narrow-width wrapping styles" do
    value = String.duplicate("LONGUNBROKENVALUE", 20)

    html =
      render(
        fn assigns ->
          ~H"""
          <Stat.stat_grid><:stat label="Identifier" value={@value} /></Stat.stat_grid>
          """
        end,
        %{value: value}
      )

    assert Floki.text(Floki.parse_fragment!(html)) =~ value

    css = File.read!("assets/css/lantern_ui.css")
    assert css =~ ~r/\.lui-dt-stat \{[^}]*max-width: 100%;[^}]*overflow-wrap: break-word;/
    assert css =~ ~r/\.lui-dt-stat-label \{ min-width: 0;/
  end

  test "stat_grid emits no wrapper when it has no stat slots" do
    html =
      render(fn assigns ->
        ~H"""
        <Stat.stat_grid id="empty-stats" />
        """
      end)

    refute html =~ "empty-stats"
    refute html =~ "lui-stat-grid"
  end

  test "stat_card renders a sparkline slot" do
    html =
      render(fn assigns ->
        ~H"""
        <Stat.stat_card id="stat-spark" label="Revenue" value="$42,500" color="success">
          <:sparkline>
            <LanternUI.Charts.sparkline id="spark-rev" series={[10, 15, 20, 25, 30]} />
          </:sparkline>
        </Stat.stat_card>
        """
      end)

    assert html =~ ~s(data-color="success")
    assert html =~ ~s(class="lui-dt-stat-sparkline")
    assert html =~ ~s(id="spark-rev")
    assert html =~ "<svg"
  end

  test "stat_card renders a sparkline from sparkline_series attribute with currentColor tone" do
    html =
      render(fn assigns ->
        ~H"""
        <Stat.stat_card
          id="stat-series"
          label="Conversion"
          value="4.2%"
          color="promo"
          sparkline_series={[1, 3, 2, 5, 4]}
        />
        """
      end)

    assert html =~ ~s(data-color="promo")
    assert html =~ ~s(class="lui-dt-stat-sparkline")
    assert html =~ ~r/<svg class="lui-sparkline"[^>]*style="color: inherit"/
    assert html =~ ~s(aria-hidden="true")
  end

  test "sparkline is decorative by default and can be named when informative" do
    decorative =
      render(fn assigns ->
        ~H"""
        <Stat.stat_card label="Revenue" value="42" sparkline_series={[1, 2, 3]} />
        """
      end)

    assert decorative =~ ~s(class="lui-dt-stat-sparkline" aria-hidden="true")

    informative =
      render(fn assigns ->
        ~H"""
        <Stat.stat_card
          label="Revenue"
          value="42"
          sparkline_series={[1, 2, 3]}
          sparkline_label="Revenue trend over three months"
        />
        """
      end)

    assert informative =~ ~s(role="img" aria-label="Revenue trend over three months")
    refute informative =~ ~s(class="lui-dt-stat-sparkline" aria-hidden)
  end

  test "every color reaches the card, and neutral or nil is a plain card" do
    for color <- ~w(info success warning danger promo) do
      html =
        render(
          fn assigns ->
            ~H"""
            <Stat.stat_card label="Metric" value="100" color={@color} />
            """
          end,
          %{color: color}
        )

      assert html =~ ~s(data-color="#{color}")
    end

    plain =
      render(fn assigns ->
        ~H"""
        <Stat.stat_card label="Metric" value="100" color={nil} sparkline_series={[]} />
        <Stat.stat_card label="Metric" value="100" color="neutral" />
        """
      end)

    refute plain =~ "data-color"
    refute plain =~ "lui-dt-stat-sparkline"
  end

  test "navigate, patch and href are each their own kind of link" do
    html =
      render(fn assigns ->
        ~H"""
        <Stat.stat_grid>
          <:stat label="A" value="1" navigate="/a" />
          <:stat label="B" value="2" patch="/b" />
          <:stat label="C" value="3" href="https://example.com" />
          <:stat label="D" value="4" href="#later" />
        </Stat.stat_grid>
        """
      end)

    links = html |> Floki.parse_fragment!() |> Floki.find("a")

    assert Enum.map(links, &{Floki.attribute(&1, "href"), Floki.attribute(&1, "data-phx-link")}) ==
             [
               {["/a"], ["redirect"]},
               {["/b"], ["patch"]},
               {["https://example.com"], []},
               {["#later"], []}
             ]

    refute html =~ "lui-dt-stat-static"
  end

  test "an app path in href still navigates, and says to use navigate" do
    :persistent_term.erase({LanternUI.Deprecated, {:href, "stat_card"}})

    log =
      ExUnit.CaptureLog.capture_log(fn ->
        html =
          render(fn assigns ->
            ~H"""
            <Stat.stat_card label="A" value="1" href="/orders" />
            <Stat.stat_card label="B" value="2" href="//example.com/x" />
            """
          end)

        assert [["redirect"], []] =
                 html
                 |> Floki.parse_fragment!()
                 |> Floki.find("a")
                 |> Enum.map(&Floki.attribute(&1, "data-phx-link"))
      end)

    assert log =~ "use navigate instead"
  end

  test "a download or another tab stays a plain link" do
    :persistent_term.erase({LanternUI.Deprecated, {:href, "stat_card"}})

    log =
      ExUnit.CaptureLog.capture_log(fn ->
        html =
          render(fn assigns ->
            ~H"""
            <Stat.stat_card label="A" value="1" href="/export.csv" download />
            <Stat.stat_card label="B" value="2" href="/report" target="_blank" />
            """
          end)

        assert html |> Floki.parse_fragment!() |> Floki.attribute("data-phx-link") == []
        assert html =~ " download"
      end)

    refute log =~ "navigate"
  end

  test "id and color reach the card, linked or not" do
    html =
      render(fn assigns ->
        ~H"""
        <Stat.stat_card id="plain" color="info" label="A" value="1" />
        <Stat.stat_card id="linked" color="danger" label="B" value="2" patch="/b" />
        """
      end)

    doc = Floki.parse_fragment!(html)
    assert Floki.find(doc, "div#plain[data-color=info]") != []
    assert Floki.find(doc, "a#linked[data-color=danger]") != []
  end

  test "global attributes reach the card, linked or not" do
    html =
      render(fn assigns ->
        ~H"""
        <Stat.stat_card label="A" value="1" aria-describedby="x" />
        <Stat.stat_card label="B" value="2" href="https://example.com" target="_blank" />
        """
      end)

    assert html =~ ~s(aria-describedby="x")
    assert html =~ ~s(target="_blank")
  end

  test "tone accents use theme tokens while text keeps contrast-safe foreground tokens" do
    css = File.read!("assets/css/lantern_ui.css")
    assert css =~ ~r/\.lui-dt-stat-value[^}]*color: var\(--lantern-fg\)/
    assert css =~ ~r/\.lui-dt-stat-sub[^}]*color: var\(--lantern-fg-muted\)/
    refute css =~ ~r/\.lui-dt-stat\[data-color\] \.lui-dt-stat-sub/

    tone_rules =
      Regex.scan(~r/\.lui-dt-stat\[data-color="[^"]+"\]\s*\{([^}]+)\}/, css,
        capture: :all_but_first
      )
      |> List.flatten()
      |> Enum.join(" ")

    refute tone_rules =~ ~r/#[0-9a-f]{3,8}/i
    assert tone_rules =~ "--lantern-info"
    assert tone_rules =~ "--lantern-success"
    assert tone_rules =~ "--lantern-warning"
    assert tone_rules =~ "--lantern-danger"
    assert tone_rules =~ "--lantern-accent"
  end

  test "stat_grid slot forwards tone and sparkline_series" do
    html =
      render(fn assigns ->
        ~H"""
        <Stat.stat_grid id="slotted-grid">
          <:stat label="Slotted" value="99" color="warning" sparkline_series={[1, 2, 3]} />
        </Stat.stat_grid>
        """
      end)

    assert html =~ ~s(data-color="warning")
    assert html =~ ~s(class="lui-dt-stat-sparkline")
    assert html =~ "<svg"
  end

  test "a hint and more under the number, and no button inside a link" do
    assigns = %{}

    doc =
      ~H"""
      <LanternUI.Components.Stat.stat_card id="plain" label="On time" value="93%" hint="Before 6 pm.">
        On target
      </LanternUI.Components.Stat.stat_card>
      <LanternUI.Components.Stat.stat_card id="link" label="On time" value="93%" hint="x" href="/" />
      """
      |> Phoenix.LiveViewTest.rendered_to_string()
      |> Floki.parse_fragment!()

    assert Floki.attribute(doc, "#plain button", "aria-label") == ["About On time"]
    assert doc |> Floki.find("#plain > .lui-dt-stat-more") |> Floki.text() =~ "On target"
    assert Floki.find(doc, "#link button, #link .lui-dt-stat-more") == []
  end

  describe "a card that is pressed" do
    test "on_click makes it a button that sends its label and says if it is chosen" do
      html = fn pressed ->
        render(
          fn assigns ->
            ~H"""
            <Stat.stat_card label="Late" value={3} on_click="filter" pressed={@pressed} hint="Why" />
            """
          end,
          %{pressed: pressed}
        )
        |> Floki.parse_fragment!()
      end

      button = html.(true)
      assert Floki.attribute(button, "button", "type") == ["button"]
      assert Floki.attribute(button, "button", "phx-click") == ["filter"]
      assert Floki.attribute(button, "button", "phx-value-label") == ["Late"]
      assert Floki.attribute(button, "button", "aria-pressed") == ["true"]
      assert length(Floki.find(button, "button")) == 1, "no button in a button"
      assert Floki.attribute(html.(false), "button", "aria-pressed") == ["false"]
      assert Floki.attribute(html.(nil), "button", "aria-pressed") == []
    end

    test "a chosen link is the current one" do
      html =
        render(fn assigns ->
          ~H|<Stat.stat_card label="Late" value={3} patch="/late" pressed />|
        end)

      assert Floki.parse_fragment!(html) |> Floki.attribute("a", "aria-current") == ["true"]
    end
  end

  describe "a strip" do
    defp strip do
      render(fn assigns ->
        ~H"""
        <Stat.stat_grid variant="strip" id="s" aria-label="Readings">
          <:stat label="Late" value={2} color="danger" />
          <:stat label="Stuck" value={0} color="danger" />
          <:stat label="None" value={0} color="danger" muted={false} />
          <:stat label="Spent" value="$0" muted progress={40} navigate="/spend" />
        </Stat.stat_grid>
        """
      end)
      |> Floki.parse_fragment!()
    end

    test "is a named group, in which a 0 is quiet by itself" do
      doc = strip()
      assert Floki.attribute(doc, "#s", "role") == ["group"]
      assert Floki.attribute(doc, "#s", "aria-label") == ["Readings"]
      cards = Floki.find(doc, ".lui-dt-stat")

      assert Enum.map(cards, &Floki.attribute(&1, "data-color")) == [
               ["danger"],
               [],
               ["danger"],
               []
             ]

      assert Enum.map(cards, &(Floki.attribute(&1, "data-muted") != [])) == [
               false,
               true,
               false,
               true
             ]
    end

    test "progress is a short bar that screen readers do not hear" do
      assert [bar] = strip() |> Floki.find(".lui-dt-stat-bar")
      assert Floki.attribute(bar, "aria-hidden") == ["true"]
      assert Floki.raw_html(bar) =~ "40"
    end

    test "a 0 in ordinary cards keeps its color" do
      html =
        render(fn assigns ->
          ~H"""
          <Stat.stat_grid><:stat label="Late" value={0} color="danger" /></Stat.stat_grid>
          """
        end)

      assert html =~ ~s(data-color="danger")
      refute html =~ "data-muted"
    end
  end
end
