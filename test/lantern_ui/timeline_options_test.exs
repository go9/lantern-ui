defmodule LanternUI.TimelineOptionsTest do
  use ExUnit.Case, async: true
  use Phoenix.Component
  use LanternUI

  import Phoenix.LiveViewTest

  defp html(fun, assigns), do: render_component(fun, Map.new(assigns))
  defp doc(fun, assigns \\ []), do: fun |> html(assigns) |> Floki.parse_fragment!()
  defp has(doc, selector), do: Floki.find(doc, selector) != []
  defp at(doc, selector, name), do: doc |> Floki.find(selector) |> Floki.attribute(name)

  defp item(assigns) do
    ~H"""
    <.timeline label_position={assigns[:position]} class={assigns[:list_class]}>
      <.timeline_item
        title={assigns[:title]}
        label={assigns[:label]}
        at={assigns[:at]}
        status={assigns[:status]}
        icon={assigns[:icon]}
        open={assigns[:open]}
        class={assigns[:class]}
        data-x="1"
      />
    </.timeline>
    """
  end

  test "every optional attribute may be nil" do
    doc = doc(&item/1)
    assert at(doc, "li", "data-status") == ["neutral"]
    assert at(doc, "ol", "data-label-position") == []
    assert has(doc, "li > .lui-timeline-marker > .lui-timeline-dot")

    refute has(
             doc,
             ".lui-timeline-title, .lui-timeline-label, .lui-timeline-at, .lui-timeline-body, details"
           )
  end

  test "title, label, at, status, classes and rest land where they belong" do
    doc =
      doc(&item/1,
        title: "Build",
        label: "Done",
        at: "14:02",
        status: "done",
        class: "mine",
        list_class: "rail"
      )

    assert at(doc, "ol", "class") == ["lui-timeline rail"]
    assert at(doc, "li", "class") == ["lui-timeline-item mine"]
    assert at(doc, "li", "data-x") == ["1"]
    assert at(doc, "li", "data-status") == ["done"]
    assert Floki.text(Floki.find(doc, ".lui-timeline-content .lui-timeline-title")) == "Build"
    assert Floki.text(Floki.find(doc, ".lui-timeline-content .lui-timeline-label")) == "Done"
    assert Floki.text(Floki.find(doc, "li > .lui-timeline-at")) == "14:02"
  end

  test "the list carries the position of the time" do
    assert at(doc(&item/1, position: "leading"), "ol", "data-label-position") == ["leading"]
    assert at(doc(&item/1, position: "inline"), "ol", "data-label-position") == []
  end

  defp detail(assigns) do
    ~H"""
    <.timeline>
      <.timeline_item title={@title} at="10:32" open={@open}>
        Body text.
        <:detail>Stack</:detail>
      </.timeline_item>
    </.timeline>
    """
  end

  test "detail folds under the title, and the time stays in the same place as without it" do
    closed = doc(&detail/1, title: "Deploy", open: false)
    assert Floki.text(Floki.find(closed, "summary .lui-timeline-title")) == "Deploy"
    assert Floki.text(Floki.find(closed, "details > .lui-timeline-detail")) =~ "Stack"
    assert Floki.text(Floki.find(closed, ".lui-timeline-body")) =~ "Body text."
    assert has(closed, "li > .lui-timeline-at")
    refute has(closed, "details .lui-timeline-at")
    assert at(closed, "details", "open") == []
    assert at(doc(&detail/1, title: "Deploy", open: true), "details", "open") == ["open"]
    # the browser owns `open` after mount
    assert html(&detail/1, title: "Deploy", open: false) =~ "ignore_attrs"
  end

  test "a summary without title and label still has words" do
    text =
      doc(&detail/1, title: nil, open: false) |> Floki.find("summary") |> Floki.text()

    assert String.trim(text) == "Details"
  end

  test "marker wins over icon, and icon over the dot" do
    assigns = %{}

    doc =
      rendered_to_string(~H"""
      <.timeline>
        <.timeline_item icon="check-circle">
          <:marker>MK</:marker>
        </.timeline_item>
        <.timeline_item icon="check-circle" />
      </.timeline>
      """)
      |> Floki.parse_fragment!()

    [marker, icon] = Floki.find(doc, "li")
    assert has(marker, ".lui-timeline-dot[data-slot=marker]")
    assert Floki.text(Floki.find(marker, ".lui-timeline-dot")) =~ "MK"
    refute has(marker, "svg")
    assert has(icon, ".lui-timeline-dot > svg.lui-icon")
    refute has(icon, "[data-slot=marker]")
  end

  test "atoms, the old form, render as the strings do" do
    assert at(doc(&item/1, status: :pending, position: :leading), "li", "data-status") ==
             ["pending"]

    assert at(doc(&item/1, position: :leading), "ol", "data-label-position") == ["leading"]
  end
end
