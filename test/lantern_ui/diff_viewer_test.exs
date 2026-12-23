defmodule LanternUI.DiffViewerTest do
  use ExUnit.Case, async: true
  use Phoenix.Component
  use LanternUI, only: [:diff_viewer]
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  @old "a\nb\nc\nd\ne\nf\ng\nh\ni\nj"
  @new "a\nb\nc\nd\nE\nf\ng\nh\ni\nj"

  defp render(old, new, extra \\ []) do
    assigns = %{__changed__: nil, old: old, new: new, extra: extra}

    ~H"""
    <.diff_viewer id="d" old={@old} new={@new} class="extra" {@extra} />
    """
    |> rendered_to_string()
  end

  test "unified rows carry kind, line numbers, sign and screen-reader words" do
    html = render(@old, @new, old_label: "Server", new_label: "Draft")
    doc = Floki.parse_fragment!(html)
    [root] = Floki.find(doc, "#d.lui-diff.extra")
    assert Floki.attribute(root, "role") == ["region"]
    assert Floki.attribute(root, "tabindex") == ["0"]

    assert Floki.attribute(root, "aria-label") ==
             ["Changes from Server to Draft: 1 line added, 1 line removed"]

    assert Floki.attribute(Floki.find(root, "tr.lui-diff-row"), "data-kind") ==
             ~w(eq eq eq eq del add eq eq eq eq eq)

    [del] = Floki.find(root, "tr[data-kind=del]")
    assert Floki.text(Floki.find(del, ".lui-diff-text")) == "e"
    assert Floki.text(Floki.find(del, ".lui-diff-sign .lui-sr-only")) == "Removed: "

    assert Floki.attribute(Floki.find(del, ".lui-diff-sign [aria-hidden]"), "aria-hidden") == [
             "true"
           ]

    assert Floki.text(Floki.find(del, ".lui-diff-no")) == "5"
    [add] = Floki.find(root, "tr[data-kind=add]")
    assert Floki.text(Floki.find(add, ".lui-diff-sign .lui-sr-only")) == "Added: "
    assert Floki.find(root, "th[scope=col]") != []
    assert LanternUI.ARIAConformance.audit(html) == []
  end

  test "long unchanged runs collapse around changes, not at the ends of the file" do
    doc = Floki.parse_fragment!(render(@old, @new, context: 1))
    assert Floki.text(Floki.find(doc, ".lui-diff-gap")) =~ "3 unchanged lines"
    assert Floki.text(Floki.find(doc, ".lui-diff-gap")) =~ "4 unchanged lines"
    assert Floki.find(doc, ".lui-diff-gap") |> length() == 2
    shown = Floki.find(doc, "tbody:not([id]) .lui-diff-text") |> Enum.map(&Floki.text/1)
    assert shown == ~w(d e E f)
  end

  test "a fold is a closed button over its lines, named by its first line" do
    html = render(@old, @new, context: 1)
    doc = Floki.parse_fragment!(html)
    assert Floki.attribute(Floki.find(doc, "tbody"), "id") == ["d-1", "d-7"]

    assert Floki.attribute(Floki.find(doc, "tbody[id] button"), "aria-expanded") ==
             ~w(false false)

    assert Floki.find(doc, "#d-7 .lui-diff-text") |> Enum.map(&Floki.text/1) == ~w(g h i j)

    assert Floki.find(doc, "#d-7 .lui-diff-no") |> Enum.map(&Floki.text/1) ==
             ~w(7 7 8 8 9 9 10 10)

    assert html =~ "toggle_attr"

    css = File.read!("assets/css/lantern_ui.css")

    assert css =~
             ~s|.lui-diff-gap:has([aria-expanded="false"]\) ~ .lui-diff-row { display: none; }|
  end

  test "a fold with very many lines only says how many" do
    old = Enum.map_join(1..600, "\n", &"line #{&1}")
    doc = Floki.parse_fragment!(render(old, old <> "\nmore"))
    assert Floki.text(Floki.find(doc, ".lui-diff-gap")) =~ "597 unchanged lines"
    assert Floki.find(doc, "button") == []
    assert length(Floki.find(doc, ".lui-diff-row")) == 4
  end

  test "the words that changed are marked and escaped" do
    for mode <- ~w(unified split) do
      doc = Floki.parse_fragment!(render("size: <b>2</b> gb", "size: <b>4</b> gb", mode: mode))
      assert Floki.find(doc, "mark") |> Enum.map(&Floki.text/1) == ~w(2 4)
      assert Floki.find(doc, ".lui-diff-line") |> hd() |> Floki.text() == "size: <b>2</b> gb"
      assert Floki.find(doc, "b") == []
    end
  end

  test "without an id it gets its own" do
    assigns = %{}

    html =
      rendered_to_string(~H"""
      <.diff_viewer old="a" new="b" /><.diff_viewer old="a" new="b" />
      """)

    ids = html |> Floki.parse_fragment!() |> Floki.find(".lui-diff") |> Floki.attribute("id")
    assert [one, two] = ids
    assert one != two
  end

  test "equal texts say so and render no table" do
    doc = Floki.parse_fragment!(render("x\ny", "x\ny"))
    assert Floki.text(Floki.find(doc, ".lui-diff-empty")) == "No differences"
    assert Floki.find(doc, "table") == []
  end

  test "split mode pairs removed and added lines and leaves the missing side empty" do
    html = render("a\nb\nc", "a\nB\nB2\nc", mode: "split")
    doc = Floki.parse_fragment!(html)
    assert Floki.attribute(Floki.find(doc, ".lui-diff"), "data-mode") == ["split"]
    rows = Floki.find(doc, "tr.lui-diff-row")
    assert length(rows) == 4
    [_, r2, r3, _] = rows

    assert r2 |> Floki.find(".lui-diff-text") |> Enum.map(&String.trim(Floki.text(&1))) == [
             "−Removed: b",
             "+Added: B"
           ]

    assert r3 |> Floki.find(".lui-diff-text") |> Enum.map(&Floki.attribute(&1, "data-kind")) == [
             [],
             ["add"]
           ]

    assert LanternUI.ARIAConformance.audit(html) == []
  end

  test "text is escaped and whitespace-preserving data stays text" do
    doc = Floki.parse_fragment!(render("<b>x</b>", "<script>y</script>"))
    assert Floki.find(doc, "script, b") == []
    assert Floki.text(doc) =~ "<script>y</script>"
  end

  test "empty old text is all additions" do
    doc = Floki.parse_fragment!(render("", "one\ntwo"))
    assert Floki.attribute(Floki.find(doc, "tr.lui-diff-row"), "data-kind") == ~w(add add)
  end

  test "nil options keep the defaults, and nil text is an empty text" do
    html = render(nil, "one\n", context: nil, mode: nil, old_label: nil, new_label: nil)
    doc = Floki.parse_fragment!(html)
    assert Floki.attribute(Floki.find(doc, ".lui-diff"), "data-mode") == ["unified"]
    assert html =~ "Changes from Before to After: 1 line added, 0 lines removed"
  end

  test "a newline that ends both texts adds no blank row; adding one is a change" do
    rows = fn old, new ->
      render(old, new)
      |> Floki.parse_fragment!()
      |> Floki.find("tr.lui-diff-row")
      |> Floki.attribute("data-kind")
    end

    assert rows.("a\nb\n", "a\nc\n") == ~w(eq del add)
    assert rows.("a", "a\n") == ~w(eq add)
  end

  test "after 1,000 changed lines it stops and says how many are left" do
    text = fn word, count -> Enum.map_join(1..count, "\n", &"#{word} #{&1}") end

    for mode <- ~w(unified split) do
      doc = Floki.parse_fragment!(render(text.("old", 1500), text.("new", 1500), mode: mode))
      assert length(Floki.find(doc, "[data-kind=del]")) == 500
      assert length(Floki.find(doc, "[data-kind=add]")) == 500

      assert Floki.text(Floki.find(doc, "tbody:last-child .lui-diff-gap")) =~
               "2000 more changed lines"

      assert Floki.attribute(doc, "#d", "aria-label") |> hd() =~
               "1500 lines added, 1500 lines removed"
    end

    # Few on one side: the other side gets the room.
    doc = Floki.parse_fragment!(render(text.("old", 1000), "new"))
    assert length(Floki.find(doc, "[data-kind=del]")) == 999
    assert length(Floki.find(doc, "[data-kind=add]")) == 1
    assert Floki.text(doc) =~ "1 more changed line"

    refute render(text.("old", 1000), nil) =~ "more changed"
  end

  test "the old atom mode still splits" do
    html = render("a", "b", mode: :split)
    assert html =~ ~s(data-mode="split")
  end

  test "shows a patch, with the numbers it names and what it leaves out" do
    patch = """
    diff --git a/x.ex b/x.ex
    --- a/x.ex
    +++ b/x.ex
    @@ -3,3 +3,4 @@ defmodule X do
     a
    -b = 1
    +b = 2
    +c
     d
    @@ -20 +21 @@
    -e
    +--f
    \\ No newline at end of file
    """

    doc = render(nil, nil, patch: patch, filename: "x.ex") |> Floki.parse_fragment!()
    rows = Floki.find(doc, "tr.lui-diff-row")
    assert Floki.attribute(rows, "data-kind") == ~w(eq del add add eq del add)

    numbers = for row <- rows, do: row |> Floki.find(".lui-diff-no") |> Enum.map(&Floki.text/1)

    assert numbers ==
             [["3", "3"], ["4", ""], ["", "4"], ["", "5"], ["5", "6"], ["20", ""], ["", "21"]]

    assert doc |> Floki.find(".lui-diff-gap span") |> Enum.map(&Floki.text/1) ==
             ["2 unchanged lines", "14 unchanged lines"]

    assert doc |> Floki.find("mark") |> Floki.text() == "12"
    assert doc |> Floki.find(".lui-diff-text") |> List.last() |> Floki.text() =~ "--f"
    assert doc |> Floki.find(".lui-diff-head") |> Floki.text() =~ "x.ex+3−2"
    assert ["x.ex: Changes" <> _] = Floki.attribute(doc, "aria-label")
    assert render(nil, nil, patch: "Binary files differ") =~ "No differences"
  end

  test "a patch or two texts, not both" do
    for {old, new} <- [{"a", nil}, {nil, "b"}] do
      assert_raise ArgumentError, ~r/patch/, fn ->
        render(old, new, patch: "@@ -1 +1 @@\n-a\n+b")
      end
    end
  end
end
