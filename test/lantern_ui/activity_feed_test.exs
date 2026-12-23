defmodule LanternUI.ActivityFeedTest do
  use ExUnit.Case, async: true
  use Phoenix.Component
  use LanternUI

  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  defp feed(extra) do
    assigns = %{extra: extra, at: DateTime.add(DateTime.utc_now(), -200), __changed__: nil}

    ~H"""
    <.activity_feed id="f" label="Activity" {@extra}>
      <.activity_section label="Pack">
        <:trailing>2m so far</:trailing>
        <.activity_item id="a" icon="document" at={@at}>Read</.activity_item>
        <.activity_item color="danger" icon="x-mark" code="mix test" at="now">Failed</.activity_item>
        <.activity_item id="said" muted highlighted>
          {"Said <this>\n\nand that"}
        </.activity_item>
      </.activity_section>
      <:empty>Nothing yet</:empty>
    </.activity_feed>
    """
    |> rendered_to_string()
    |> Floki.parse_document!()
  end

  test "speaks and follows only while new lines come in" do
    doc = feed(follow: true)
    assert Floki.attribute(doc, "#f", "aria-live") == ["polite"]
    assert Floki.attribute(doc, "#f", "data-follow") == ["data-follow"]
    assert Floki.attribute(feed([]), "#f", "aria-live") == ["off"]
    assert Floki.attribute(feed([]), "#f", "data-follow") == []
    assert Floki.attribute(doc, "#f", "aria-label") == ["Activity"]
    assert LanternUI.ARIAConformance.audit(Floki.raw_html(doc)) == []
  end

  test "a line has its words, its command and its time" do
    doc = feed([])
    assert doc |> Floki.find(".lui-activity-heading h3") |> Floki.text() == "Pack"
    assert doc |> Floki.find(".lui-activity-heading span") |> Floki.text() == "2m so far"
    assert Floki.attribute(doc, ".lui-activity-section > ol", "aria-label") == ["Pack"]
    assert doc |> Floki.find("#a-at") |> Floki.text() =~ "3m ago"
    assert Floki.attribute(doc, "[data-color=danger] code", "title") == ["mix test"]
    assert doc |> Floki.find("[data-color=danger] .lui-sr-only") |> Floki.text() == "Error:"
    assert doc |> Floki.find("[data-color=danger] > time") |> Floki.text() == "now"
    assert [_] = Floki.find(doc, "[data-muted][data-highlighted]")

    assert doc |> Floki.find("#said .lui-activity-text > div") |> Floki.text() ==
             "Said <this>\n\nand that"
  end

  test "a line takes an icon of the app" do
    assigns = %{}

    doc =
      ~H"""
      <.activity_feed id="a" label="Activity">
        <.activity_item color="success"><:leading><svg id="robot" /></:leading>Done</.activity_item>
        <.activity_item>No icon</.activity_item>
      </.activity_feed>
      """
      |> Phoenix.LiveViewTest.rendered_to_string()
      |> Floki.parse_fragment!()

    assert [_] = Floki.find(doc, "[data-color=success] > .lui-activity-icon > #robot")
    assert [_] = Floki.find(doc, ".lui-activity-icon")
  end

  test "an icon of the app takes the place of `icon`, and comments of the template are no text" do
    assigns = %{}

    doc =
      ~H"""
      <.activity_item icon="check"><:leading><i id="robot" /></:leading>Done</.activity_item>
      <.activity_item id="quiet" muted>
        <!-- where it comes from -->
        Quiet
      </.activity_item>
      """
      |> rendered_to_string()
      |> Floki.parse_fragment!()

    assert length(Floki.find(doc, ".lui-activity-icon")) == 1
    html = doc |> Floki.find("#quiet .lui-activity-text > div") |> Floki.raw_html()
    assert html == "<div>Quiet</div>"
  end
end
