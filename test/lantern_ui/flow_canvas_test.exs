defmodule LanternUI.FlowCanvasTest do
  use ExUnit.Case, async: true
  use Phoenix.Component
  use LanternUI, only: [:flow_canvas]

  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  alias LanternUI.FlowLayout

  @nodes [
    %{id: "repo", label: "Repo", output: "repository"},
    %{id: "web", label: "Web", output: "app", accepts: ["repository", :image]},
    %{id: "main", label: "Main", accepts: ["app"]},
    %{id: "note", label: "Note"}
  ]
  @edges [
    %{source: "repo", target: "web", line: "live"},
    %{source: "web", target: "main", label: "DATABASE_URL"}
  ]

  defp canvas(assigns \\ []) do
    assigns =
      Enum.into(assigns, %{
        __changed__: nil,
        nodes: @nodes,
        edges: @edges,
        selected: nil,
        rest: %{on_connect: "connect"}
      })

    ~H|<.flow_canvas
  id="flow"
  label="Services"
  nodes={@nodes}
  edges={@edges}
  selected={@selected}
  {@rest}
/>|
    |> rendered_to_string()
    |> Floki.parse_fragment!()
  end

  defp node(doc, id), do: Floki.find(doc, ~s([data-node="#{id}"]))
  defp values(doc, selector, name), do: doc |> Floki.find(selector) |> Floki.attribute(name)

  describe "flow_canvas/1" do
    test "says when the lines go down, and draws them so" do
      nodes = [%{id: "a", label: "A"}, %{id: "b", label: "B"}]
      edges = [%{source: "a", target: "b"}]
      down = canvas(nodes: nodes, edges: edges, rest: %{direction: "down"})
      assert [_] = Floki.find(down, "#flow[data-down]")
      assert Floki.attribute(down, "g path", "d") == ["M100 64C100 111 100 110 100 157"]
      assert Floki.find(canvas(nodes: nodes, edges: edges), "[data-down]") == []
    end

    test "names the lines in the order of the edges, and places the boxes the same in any order" do
      nodes = for id <- ~w(z a m), do: %{id: id, label: id}
      edges = [%{source: "z", target: "m"}, %{source: "z", target: "a"}]

      {doc, turned} =
        {canvas(nodes: nodes, edges: edges), canvas(nodes: nodes, edges: Enum.reverse(edges))}

      assert values(doc, "g", "data-target") == ~w(m a)
      assert values(turned, "g", "data-target") == ~w(a m)
      assert values(doc, "[data-node]", "style") == values(turned, "[data-node]", "style")
    end

    test "the server decides which handles a box has" do
      doc = canvas()
      parts = &(doc |> node(&1) |> Floki.find("[data-part]") |> Floki.attribute("data-part"))
      assert parts.("repo") == ~w(box output)
      assert parts.("web") == ~w(box input output)
      assert parts.("main") == ~w(box input)
      assert parts.("note") == ~w(box)
      assert doc |> node("web") |> Floki.attribute("data-accepts") == ["repository\nimage"]

      assert canvas(rest: %{}) |> Floki.find("[data-part=output], [data-part=input]") == [],
             "a canvas without on_connect has no handles"
    end

    test "every control has a name" do
      doc = canvas()

      for button <- Floki.find(doc, "button"),
          do: assert(Floki.attribute(button, "aria-label") != [] or Floki.text(button) =~ "Reset")

      assert values(doc, "[data-node=web] [data-part=output]", "aria-label") == ["Connect Web"]
      assert values(doc, "[data-part=view]", "aria-label") == ["Services"]
    end

    test "lines are drawn, and written out for a screen reader" do
      doc = canvas()
      assert values(doc, "g[data-source]", "data-line") == ["live", "solid"]
      assert Enum.all?(values(doc, "g[data-source] path", "d"), &(&1 =~ ~r/^M\d+ \d+C/))

      assert doc |> Floki.find("ul li") |> Enum.map(&String.trim(Floki.text(&1))) ==
               ["Repo connects to Web", "Web connects to Main: DATABASE_URL"]
    end

    test "the selected box and its lines are marked" do
      doc = canvas(selected: "web", rest: %{on_select: "select"})
      assert values(doc, "[data-selected]", "data-node") == ["web"]
      assert length(Floki.find(doc, "g[data-lit]")) == 2
      assert values(doc, "[data-node=web] [data-part=box]", "aria-pressed") == ["true"]
      assert values(doc, "[data-node=main] [data-part=box]", "aria-pressed") == ["false"]
      assert canvas(selected: "main") |> Floki.find("g[data-lit]") |> length() == 1
      assert canvas() |> Floki.find("[data-lit], [data-selected], [aria-pressed]") == []
    end

    test "the slot gets the map from nodes" do
      assigns = %{nodes: [%{id: 1, label: "Web", kind: "app"}]}

      html =
        rendered_to_string(~H"""
        <.flow_canvas id="flow" label="Services" nodes={@nodes}>
          <:node :let={node}>{node.kind} {node.label}</:node>
        </.flow_canvas>
        """)

      assert html =~ "app Web"
      assert html =~ ~s(data-node="1")
    end

    test "nil is fine for everything optional" do
      optional =
        for %{required: false, type: type, name: name} <-
              LanternUI.Components.FlowCanvas.__components__().flow_canvas.attrs,
            type != :global,
            into: %{},
            do: {name, nil}

      doc = canvas(nodes: nil, rest: Map.drop(optional, [:edges, :selected]), edges: nil)
      assert Floki.find(doc, "[data-part=view]") != []
      assert Floki.find(doc, "[data-node], g") == []
    end

    test "data that is not tidy still draws" do
      doc =
        canvas(
          nodes: [
            %{id: :a, label: nil},
            %{id: 2, label: "Two", x: "left", y: nil, width: 0, height: nil},
            %{id: 2, label: "Again"},
            %{id: "c d", label: ~s(<b>"C"</b>), x: -40.6, y: 12.2}
          ],
          edges: [
            %{source: :a, target: 2, label: "one"},
            %{source: "a", target: "2", label: "two"},
            %{source: "a", target: "gone"},
            %{source: nil, target: "a"},
            %{source: "a", target: "a"},
            %{source: 2, target: :a}
          ]
        )

      assert values(doc, "[data-node]", "data-node") == ["a", "2", "c d"]
      assert doc |> Floki.find("g") |> length() == 3
      assert doc |> Floki.find("g text") |> Floki.text() == "one, two"
      assert doc |> node("c d") |> Floki.attribute("style") == ["--x:-41;--y:12;--w:200;--h:64"]
    end

    test "without on_connect, or with readonly, there are no handles and no lines to select" do
      all = %{on_connect: "c", on_connect_empty: "e", on_disconnect: "d", on_reset: "r"}
      parts = &(canvas(rest: &1) |> values("[data-part]", "data-part") |> Enum.uniq())
      assert ~w(input output cut line) -- parts.(all) == []

      for rest <- [Map.put(all, :readonly, true), %{on_disconnect: nil}],
          part <- ~w(input output cut line),
          do: refute(part in parts.(rest))
    end

    test "a long label makes a box higher, unless the caller gave a height" do
      long = String.duplicate("word ", 20)

      nodes = [
        %{id: "a", label: long},
        %{id: "b", label: long, height: 50},
        %{id: "c", label: "C"}
      ]

      heights =
        for style <- values(canvas(nodes: nodes), "[data-node]", "style"),
            do: hd(Regex.run(~r/\d+$/, style))

      assert [high, "50", "64"] = heights
      assert String.to_integer(high) > 100
    end

    test "no box takes the DOM id of another part, whatever it is called" do
      nodes = for id <- ~w(status draft keys arrow node-a a), do: %{id: id, label: id}
      ids = canvas(nodes: nodes) |> Floki.find("[id]") |> Floki.attribute("id")
      assert ids == Enum.uniq(ids)
    end

    test "maps with string keys, as JSON has them, draw the same" do
      strings = &Enum.map(&1, fn map -> Map.new(map, fn {k, v} -> {to_string(k), v} end) end)
      assert canvas(nodes: strings.(@nodes), edges: strings.(@edges)) == canvas()
    end

    test "Reset layout is there from the start when the server keeps the places" do
      reset = &values(canvas(&1), "[data-part=reset]", "hidden")
      placed = [%{id: "a", label: "A", x: 0, y: 0}]
      assert reset.(nodes: placed, rest: %{on_reset: "reset"}) == []
      assert reset.(nodes: placed, rest: %{}) != []
      assert reset.(rest: %{on_reset: "reset"}) != []
    end

    test "the first view starts at the boxes the caller names" do
      [style] = values(canvas(rest: %{start_at: ["main"]}), "[data-part=view]", "style")
      [_, main_x] = Regex.run(~r/--x:(\d+)/, hd(values(canvas(), "[data-node=main]", "style")))
      assert style =~ "--sx:#{String.to_integer(main_x) - 32};"
    end
  end

  describe "layout" do
    defp boxes(ids), do: for(id <- ids, do: %{id: id, x: nil, y: nil, w: 200, h: 64})
    defp place(ids, lines), do: Map.new(FlowLayout.place(boxes(ids), lines), &{&1.id, &1})

    defp overlap?(boxes) do
      for a <- boxes, b <- boxes, a.id < b.id, reduce: false do
        found ->
          found or
            (a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h)
      end
    end

    test "columns follow the lines from left to right" do
      placed = place(~w(d c b a), [{"a", "b"}, {"b", "c"}, {"a", "c"}, {"d", "c"}])
      assert placed["a"].x < placed["b"].x and placed["b"].x < placed["c"].x
      assert placed["d"].x == placed["b"].x, "next to the box it leads to"
    end

    test "or from top to bottom" do
      boxes = [%{hd(boxes(["a"])) | w: 300} | boxes(["b", "c"])]

      placed =
        boxes |> FlowLayout.place([{"a", "b"}, {"a", "c"}], 96, "down") |> Map.new(&{&1.id, &1})

      assert placed["a"].y == 0
      assert placed["b"].y == 64 + 96 and placed["c"].y == placed["b"].y
      assert placed["b"].x + 200 < placed["c"].x
      assert placed["a"].x + 150 == div(placed["b"].x + placed["c"].x + 200, 2)
      assert placed["a"].w == 300
    end

    test "cycles, self loops and boxes without lines" do
      placed = place(~w(a b c d), [{"a", "b"}, {"b", "c"}, {"c", "a"}, {"b", "b"}])
      assert placed["a"].x < placed["b"].x and placed["b"].x < placed["c"].x
      assert placed["d"].y > placed["a"].y
      refute overlap?(Map.values(placed))
    end

    test "a chain is straight and a parent is in the middle of its children" do
      placed = place(~w(a b c), [{"a", "b"}, {"b", "c"}])
      assert placed["a"].y == placed["b"].y and placed["b"].y == placed["c"].y

      placed = place(~w(a b c), [{"a", "b"}, {"a", "c"}])
      assert placed["a"].y * 2 == placed["b"].y + placed["c"].y
    end

    test "any graph of up to 60 boxes gets a place without overlap" do
      :rand.seed(:exsss, {1, 2, 3})

      for _ <- 1..150 do
        ids = Enum.map(1..:rand.uniform(60), &"n#{&1}")
        pick = fn -> Enum.random(ids) end
        lines = for _ <- 0..:rand.uniform(90), do: {pick.(), pick.()}
        placed = FlowLayout.place(boxes(ids), lines)
        assert Enum.map(placed, & &1.id) == ids
        assert Enum.all?(placed, &(is_integer(&1.x) and is_integer(&1.y)))
        refute overlap?(placed)
      end
    end

    test "a box with a place keeps it, and the others make room" do
      [a, b, c] = boxes(~w(a b c))
      fixed = %{b | x: 0, y: 0}
      placed = FlowLayout.place([a, fixed, c], [{"a", "c"}])
      assert Enum.at(placed, 1) == fixed
      refute overlap?(placed)
    end
  end

  # test/js/flow_canvas_hook_test.mjs checks the same file against the curve in the hook.
  test "lines ahead, back, and to the box itself" do
    for curve <- Jason.decode!(File.read!("test/fixtures/flow_curves.json")) do
      [from, to] =
        for side <- ["from", "to"], [x, y, w, h] = curve[side], do: %{x: x, y: y, w: w, h: h}

      direction = if curve["down"], do: "down", else: "right"

      assert FlowLayout.curve(from, to, curve["letters"] || 0, direction) ==
               List.to_tuple([curve["path"] | curve["at"]]),
             curve["name"]
    end
  end

  test "the live region is empty until something happens, so its pill stays hidden" do
    assert [{"p", _, []}] = Floki.find(canvas(), "[role=status]")
  end

  test "a muted box, a head, and a height for all of it" do
    assigns = %{
      nodes: [
        %{id: "a", label: "Shop", y: 0, x: 0},
        %{id: "b", label: "Café", y: 400, x: 0, muted: true}
      ]
    }

    doc =
      ~H"""
      <LanternUI.Components.FlowCanvas.flow_canvas id="f" label="Shop" nodes={@nodes} style="color: red">
        <:title :let={node}>{node.label}</:title>
      </LanternUI.Components.FlowCanvas.flow_canvas>
      """
      |> Phoenix.LiveViewTest.rendered_to_string()
      |> Floki.parse_fragment!()

    # 464 for the boxes and 32 on both sides.
    assert Floki.attribute(doc, "#f", "style") == ["--lui-flow-h:528px;color: red"]
    assert Floki.attribute(doc, "[data-muted]", "data-node") == ["b"]
    assert doc |> Floki.find("#f-node-b") |> Floki.text() |> String.trim() == "Café"
  end

  test "events that could never come raise" do
    for {given, words} <- [
          {[on_connect_empty: "new"], ~r/on_connect_empty.*on_connect/},
          {[on_refuse: "no"], ~r/on_refuse.*on_connect/},
          {[on_move: "move", storage_key: "boxes"], ~r/storage_key.*on_move/}
        ] do
      assert_raise ArgumentError, words, fn ->
        Phoenix.LiveViewTest.render_component(
          &LanternUI.Components.FlowCanvas.flow_canvas/1,
          [id: "f", label: "Shop", nodes: []] ++ given
        )
      end
    end
  end
end
