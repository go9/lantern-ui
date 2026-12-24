defmodule LanternUI.DiagramTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]
  import LanternUI.Components.Diagram

  defp parse(rendered), do: rendered |> rendered_to_string() |> Floki.parse_fragment!()

  test "the text is in the page as code, with the label, in a box the hook draws into" do
    assigns = %{source: "flowchart LR\n  A-->B"}
    html = parse(~H|<.diagram id="d" label="Order flow" source={@source} />|)

    assert Floki.attribute(html, "#d", "phx-hook") == ["LanternDiagram"]
    assert Floki.attribute(html, "#d", "style") == ["--lui-diagram-aspect: 16/9"]
    assert Floki.attribute(html, "#d-picture", "phx-update") == ["ignore"]

    assert rendered_to_string(~H|<.diagram id="d" label="L" source="a" />|) =~
             ~s(phx-update="ignore"></div>)

    assert Floki.find(html, "pre code") |> Floki.text() == "flowchart LR\n  A-->B"
    assert Floki.find(html, ".lui-sr-only") |> Floki.text() == "Order flow"
  end

  test "HTML labels, javascript: links and click lines stay text" do
    source = """
    flowchart LR
      A["<img src=x onerror=alert(1)>"] --> B["<script>alert(2)</script>"]
      click A "javascript:alert(3)"
      click B call alert(4)
    """

    assigns = %{source: source}
    out = rendered_to_string(~H|<.diagram label="<b>x</b>" source={@source} />|)

    refute out =~ "<img"
    refute out =~ "<script"
    refute out =~ "<b>"
    assert out =~ "&lt;img src=x onerror=alert(1)&gt;"
    assert out =~ "click A &quot;javascript:alert(3)&quot;"
    assert out |> Floki.parse_fragment!() |> Floki.find("code") |> Floki.text() == source
  end

  test "too long a text is not drawn, and nil is an empty diagram" do
    assigns = %{long: String.duplicate("a", 10_001), short: String.duplicate("a", 10_000)}

    assert parse(~H|<.diagram id="l" label="L" source={@long} />|)
           |> Floki.attribute("#l", "phx-hook") == []

    assert parse(~H|<.diagram id="s" label="S" source={@short} />|)
           |> Floki.attribute("#s", "phx-hook") == ["LanternDiagram"]

    html = parse(~H|<.diagram id="n" label="N" source={nil} aspect_ratio={nil} />|)
    assert Floki.find(html, "code") |> Floki.text() == ""
    assert Floki.attribute(html, "#n", "style") == ["--lui-diagram-aspect: 16/9"]
  end

  test "an aspect ratio, and two without id get their own ids" do
    assigns = %{}

    html =
      parse(~H"""
      <.diagram aspect_ratio="3/4" label="A" source="a" />
      <.diagram label="B" source="b" />
      """)

    assert Floki.attribute(html, ".lui-diagram", "style") ==
             ["--lui-diagram-aspect: 3/4", "--lui-diagram-aspect: 16/9"]

    [one, two] = Floki.attribute(html, ".lui-diagram", "id")
    assert one != two

    assert Floki.attribute(html, "[data-part=picture]", "id") == [
             "#{one}-picture",
             "#{two}-picture"
           ]
  end

  test "an aspect ratio that CSS cannot use is the default, so the box does not collapse" do
    for {given, kept} <- [
          {"4/3", "4/3"},
          {"1.5", "1.5"},
          {" 3 / 4 ", " 3 / 4 "},
          {"16:9", "16/9"},
          {"wide", "16/9"},
          {"0/1", "16/9"},
          {"4/3/2", "16/9"},
          {"1/1; background: red", "16/9"},
          {"", "16/9"}
        ] do
      assigns = %{given: given}
      html = parse(~H|<.diagram id="a" label="A" source="a" aspect_ratio={@given} />|)
      assert Floki.attribute(html, "#a", "style") == ["--lui-diagram-aspect: #{kept}"], given
    end
  end

  test "the documented Mermaid setup colours what each kind of diagram draws" do
    {:docs_v1, _, _, _, %{"en" => moduledoc}, _, _} =
      Code.fetch_docs(LanternUI.Components.Diagram)

    # ER rows, sequence loops and notes, flow subgraphs: Mermaid works them out light otherwise.
    for name <- ~w(primaryColor actorBkg noteBkgColor labelBoxBkgColor clusterBkg rowOdd rowEven) do
      assert moduledoc =~ "#{name}: colors.", name
    end

    assert moduledoc =~ ~s(securityLevel: "strict")
    assert moduledoc =~ "htmlLabels: false"
  end
end
