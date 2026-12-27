defmodule LanternUI.FilePreviewTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]
  import LanternUI.Components.FilePreview

  defp preview(assigns) do
    ~H|<.file_preview name={@name} src={assigns[:src]} text={assigns[:text]} class={nil} />|
    |> rendered_to_string()
    |> Floki.parse_fragment!()
  end

  defp kind(doc), do: doc |> Floki.attribute("section", "data-kind") |> hd()

  defp cells(text) do
    doc = preview(%{name: "a.csv", text: text})

    for row <- Floki.find(doc, "tr"),
        do: for(cell <- Floki.children(row), do: Floki.text(cell) |> String.trim())
  end

  test "a picture and a PDF come from their address, and say their name" do
    doc = preview(%{name: "Tents.PNG", src: "/tents"})
    assert Floki.attribute(doc, "img", "src") == ["/tents"]
    assert Floki.attribute(doc, "img", "alt") == ["Tents.PNG"]
    assert Floki.attribute(doc, "section", "aria-label") == ["Preview of Tents.PNG"]

    doc = preview(%{name: "a.pdf", src: "https://files.test/a?sig=1"})
    assert ["https://files.test/a?sig=1#page=1" <> _] = Floki.attribute(doc, "object", "data")
    assert Floki.attribute(doc, "object", "aria-label") == ["a.pdf"]
    assert Floki.text(doc) =~ "No preview for PDF files"
  end

  test "an address never runs a script, and a picture can be in its address" do
    for name <- ~w(a.pdf a.png), src <- ["javascript:alert(1)", " javascript:alert(1)"] do
      doc = preview(%{name: name, src: src})
      refute Floki.raw_html(doc) =~ "javascript"
      assert kind(doc) == "none"
    end

    doc = preview(%{name: "a.png", src: "data:image/png;base64,AA=="})
    assert Floki.attribute(doc, "img", "src") == ["data:image/png;base64,AA=="]
  end

  test "Markdown shows the HTML of the app, or else its text" do
    assigns = %{html: "<h1>Returns</h1>"}

    doc =
      ~H|<.file_preview name="a.md" text="# Returns">{Phoenix.HTML.raw(@html)}</.file_preview>|
      |> rendered_to_string()
      |> Floki.parse_fragment!()

    assert Floki.text(Floki.find(doc, ".lui-prose h1")) == "Returns"
    assert Floki.find(doc, "pre") == []

    doc = preview(%{name: "a.md", text: "# Returns <b>"})
    assert {kind(doc), Floki.text(Floki.find(doc, "pre"))} == {"text", "# Returns <b>"}
  end

  test "a CSV file is a table, with quotes, empty fields and rows of any length" do
    assert cells("\uFEFFItem,Price\r\nTent,\"1,200\"\r\n\r\n\"a \"\"b\"\"\nc\",\n") ==
             [["Item", "Price"], ["Tent", "1,200"], ["a \"b\"\nc", ""]]

    assert cells("a;b\n1,5;2;3") == [["a", "b", ""], ["1,5", "2", "3"]]
    assert cells("a\tb\n\"open") == [["a", "b"], ["open", ""]]
    assert cells("a,b\n,2") == [["a", "b"], ["", "2"]]
    assert [_] = cells("")

    assert cells("Name,\"City; state; region\"\nOak,Paris") ==
             [["Name", "City; state; region"], ["Oak", "Paris"]]

    assert cells("\"a, \"\"b\"\",\nc\";d\n1;2") == [["a, \"b\",\nc", "d"], ["1", "2"]]
  end

  test "a long CSV file stops at 100 rows and says so" do
    text = &Enum.map_join(0..&1, "\n", fn n -> "row #{n}" end)
    assert length(cells(text.(100))) == 101
    refute Floki.text(preview(%{name: "a.csv", text: text.(100)})) =~ "first 100"
    assert length(cells(text.(5000))) == 101
    assert Floki.text(preview(%{name: "a.csv", text: text.(5000)})) =~ "The first 100 rows."
  end

  test "text that is cut in a letter, or in an old encoding, is still text" do
    show = &(preview(%{name: "a.txt", text: &1}) |> Floki.find("pre") |> Floki.text())
    assert show.(binary_part("café", 0, 4)) == "caf"
    assert show.(<<"caf", 0xE9, " noir">>) == "café noir"
  end

  test "anything else says that there is no preview" do
    for file <- [%{name: "a.zip"}, %{name: "a.png"}, %{name: "a.pdf"}, %{name: "a.md"}] do
      doc = preview(file)
      assert kind(doc) == "none"

      assert Floki.text(doc) =~
               "No preview for #{file.name |> String.slice(2..5) |> String.upcase()} files"
    end

    assert Floki.text(preview(%{name: "README"})) =~ "No preview for this file"
    assert kind(preview(%{name: nil})) == "none"
  end
end
