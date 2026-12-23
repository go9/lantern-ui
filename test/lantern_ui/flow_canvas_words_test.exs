defmodule LanternUI.FlowCanvasWordsTest do
  # Not async: the config is global.
  use ExUnit.Case
  use Phoenix.Component
  use LanternUI, only: [:flow_canvas]

  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  test "an app translates every text of the canvas, and the names stay in place" do
    LanternUI.TestGettext.use()
    assigns = %{}

    doc =
      rendered_to_string(~H"""
      <.flow_canvas
        id="flow"
        label="Services"
        nodes={[%{id: "a", label: "{to}", output: "x"}, %{id: "b", label: "B", accepts: ["x"]}]}
        edges={[%{source: "a", target: "b"}]}
        on_connect="connect"
        on_disconnect="disconnect"
      />
      """)
      |> Floki.parse_fragment!()

    assert Floki.attribute(doc, "[data-part=output]", "aria-label") == ["[Connect {to}]"]
    assert doc |> Floki.find("li") |> Floki.text() |> String.trim() == "[{to} connects to B]"

    [words] = Floki.attribute(doc, "data-words")
    assert Jason.decode!(words)["no"] == "[%{from} cannot connect to %{to}.]"

    for name <- Floki.attribute(doc, "button:not([data-part=box])", "aria-label"),
        do: assert(name =~ "[")

    for part <- ["[data-part=reset]", "#flow-keys"],
        do: assert(Floki.text(Floki.find(doc, part)) =~ "[")
  end
end
