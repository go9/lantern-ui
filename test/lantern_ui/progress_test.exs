defmodule LanternUI.ProgressTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  alias LanternUI.ARIAConformance
  alias LanternUI.Components.Progress

  defp render(fun, assigns \\ %{}) do
    fun.(Map.put(assigns, :__changed__, nil)) |> rendered_to_string()
  end

  describe "progress/1" do
    test "determinate value sets aria-valuenow, fill width, size and color data attrs" do
      html =
        render(fn assigns ->
          ~H"""
          <Progress.progress value={40} />
          """
        end)

      assert html =~ ~s(class="lui-progress")
      assert html =~ ~s(role="progressbar")
      assert html =~ ~s(data-state="determinate")
      assert html =~ ~s(aria-valuenow="40")
      assert html =~ ~s(aria-valuemin="0")
      assert html =~ ~s(aria-valuemax="100")
      assert html =~ ~s(style="width: 40%")
      assert html =~ ~s(data-size="md")
      assert html =~ ~s(data-color="accent")
      assert html =~ ~s(aria-label="Progress")
      assert html =~ "lui-progress-fill"
    end

    test "nil value is indeterminate and omits aria-valuenow" do
      html =
        render(fn assigns ->
          ~H"""
          <Progress.progress value={nil} />
          """
        end)

      assert html =~ ~s(data-state="indeterminate")
      refute html =~ "aria-valuenow"
    end

    test "indeterminate attr forces indeterminate state" do
      html =
        render(fn assigns ->
          ~H"""
          <Progress.progress value={50} indeterminate />
          """
        end)

      assert html =~ ~s(data-state="indeterminate")
      refute html =~ "aria-valuenow"
    end

    test "default with no value is indeterminate" do
      html =
        render(fn assigns ->
          ~H"""
          <Progress.progress />
          """
        end)

      assert html =~ ~s(data-state="indeterminate")
      refute html =~ "aria-valuenow"
    end

    test "size color shimmer and label reflected as data attrs and aria-label" do
      html =
        render(fn assigns ->
          ~H"""
          <Progress.progress value={72} size="lg" color="success" shimmer label="Uploading" />
          """
        end)

      assert html =~ ~s(data-size="lg")
      assert html =~ ~s(data-color="success")
      assert html =~ ~s(data-shimmer="true")
      assert html =~ ~s(aria-label="Uploading")
      assert html =~ ~s(data-state="determinate")
      assert html =~ ~s(aria-valuenow="72")
    end

    test "shimmer is not set when indeterminate" do
      html =
        render(fn assigns ->
          ~H"""
          <Progress.progress indeterminate shimmer />
          """
        end)

      assert html =~ ~s(data-state="indeterminate")
      refute html =~ ~s(data-shimmer="true")
    end

    test "ARIA gate: progressbar with label is conformant" do
      html =
        render(fn assigns ->
          ~H"""
          <Progress.progress value={50} label="Uploading" />
          """
        end)

      assert ARIAConformance.audit(html, []) == []
    end

    test "shape=ring uses value/max, with a caption" do
      generic =
        render(fn assigns ->
          ~H"""
          <Progress.progress shape="ring" value={7} max={19} label="Completion">7 / 19</Progress.progress>
          """
        end)

      assert generic =~ "lui-progress-ring-track"
      assert generic =~ "lui-progress-ring-value"
      assert generic =~ "stroke-dasharray"
      assert generic =~ ~s(role="progressbar")
      assert generic =~ ~s(aria-valuenow="7")
      assert generic =~ ~s(aria-valuemax="19")
      assert generic =~ "7 / 19"
    end

    test "an unlabeled ring with no caption is decorative" do
      html =
        render(fn assigns ->
          ~H"""
          <Progress.progress shape="ring" max={0} value={0} />
          """
        end)

      assert html =~ ~s(aria-hidden="true")
      refute html =~ "progressbar"
    end
  end

  describe "parts" do
    test "share the bar, and the legend says and links what they are" do
      doc =
        render(fn assigns ->
          ~H"""
          <Progress.progress label="Import" size="lg">
            <:part label="Imported" value={75} color="success" />
            <:part label="Failed" value={25} color="danger" navigate="/failed" />
            <:part label="Waiting" value={0} />
          </Progress.progress>
          """
        end)
        |> Floki.parse_fragment!()

      assert Floki.attribute(doc, "[role=group]", "aria-label") == ["Import"]
      assert Floki.attribute(doc, ".lui-progress", "aria-hidden") == ["true"]

      assert Floki.attribute(doc, ".lui-progress > div", "style") == [
               "width: 75.0%",
               "width: 25.0%"
             ]

      assert Floki.attribute(doc, "li", "data-color") == ["success", "danger", "accent"]

      assert doc |> Floki.find("li") |> Enum.map(&(&1 |> Floki.text() |> String.split())) ==
               [["Imported", "75"], ["Failed", "25"], ["Waiting", "0"]]

      assert Floki.attribute(doc, "li a", "href") == ["/failed"]
    end

    test "each fill as far as they are done, and are buttons or links without a legend" do
      doc =
        render(fn assigns ->
          ~H"""
          <Progress.progress label="Folders" legend="none" size="sm">
            <:part label="Photos" value={80} done={60} failed={4} on_click="open" />
            <:part label="Notes" value={20} done={20} href="/notes" />
            <:part label="Empty" value={0} />
          </Progress.progress>
          """
        end)
        |> Floki.parse_fragment!()

      assert Floki.attribute(doc, "li", "title") == [
               "Photos: 60 / 80, 4 failed",
               "Notes: 20 / 20"
             ]

      assert Floki.attribute(doc, "li", "style") == ["width: 80.0%", "width: 20.0%"]
      assert Floki.attribute(doc, "li:first-child i", "style") == ["width: 75.0%", "width: 5.0%"]
      assert Floki.attribute(doc, "button", "phx-value-label") == ["Photos"]

      assert doc |> Floki.find("button .lui-sr-only") |> Floki.text() =~
               "Photos: 60 / 80, 4 failed"

      assert Floki.attribute(doc, "li a", "href") == ["/notes"]
    end

    test "have a word under each" do
      doc =
        render(fn assigns ->
          ~H"""
          <Progress.progress label="Order" legend="below">
            <:part label="Pick" value={1} color="success" />
            <:part label="Pack" value={1} done={0} />
          </Progress.progress>
          """
        end)
        |> Floki.parse_fragment!()

      assert Floki.attribute(doc, "li:last-child i", "style") == ["width: 0.0%", "width: 0.0%"]
      assert Floki.attribute(doc, "li", "title") == []
      assert doc |> Floki.find("li[data-started]") |> Floki.text() |> String.trim() == "Pick"
      assert doc |> Floki.find("li:first-child") |> Floki.text() |> String.trim() == "Pick"
    end

    test "leave room up to max, and take nil" do
      html =
        render(
          fn assigns ->
            ~H"""
            <Progress.progress max={@max} label={@nothing}>
              <:part label="Done" value={5} color={@nothing} href={@nothing} />
              <:part label="Broken" value={@nothing} />
            </Progress.progress>
            """
          end,
          %{max: 20, nothing: nil}
        )

      assert html =~ "width: 25.0%"
      assert html =~ ~s(aria-label="Progress")
      refute html =~ "<a"
    end
  end
end
