defmodule LanternUI.ListRowTest do
  use ExUnit.Case, async: true
  use Phoenix.Component
  use LanternUI

  import Phoenix.LiveViewTest

  defp doc(assigns, fun),
    do:
      fun
      |> render_component(assigns)
      |> Floki.parse_fragment!()

  defp row(assigns) do
    ~H"""
    <.list_row
      title={@title}
      identifier={assigns[:identifier]}
      parent={assigns[:parent]}
      description={assigns[:description]}
      selected={assigns[:selected]}
      navigate={assigns[:navigate]}
      patch={assigns[:patch]}
      href={assigns[:href]}
      class={assigns[:class]}
      phx-click={assigns[:click]}
      data-x="1"
    />
    """
  end

  defp render_row(extra), do: doc(Map.new([title: "Export"] ++ extra), &row/1)
  defp tag(doc), do: doc |> Floki.find(".lui-list-row") |> Enum.map(&elem(&1, 0))
  defp att(doc, name), do: doc |> Floki.find(".lui-list-row") |> Floki.attribute(name)

  defp text(doc, part),
    do: doc |> Floki.find(".lui-list-row-#{part}") |> Floki.text() |> String.trim()

  test "without a target or an event it is plain content, with every optional attribute nil" do
    doc = render_row([])
    assert tag(doc) == ["div"]
    assert att(doc, "aria-current") == []
    assert att(doc, "data-selected") == []
    assert att(doc, "data-lines") == []
    assert att(doc, "data-x") == ["1"]
    assert Floki.find(doc, ".lui-list-row-id, .lui-list-row-parent, .lui-list-row-subtitle") == []
    assert text(doc, "name") == "Export"
  end

  test "navigate, patch and href make it one link" do
    for key <- [:navigate, :patch, :href] do
      doc = render_row([{key, "/t/1"}])
      assert tag(doc) == ["a"], "#{key}"
      assert att(doc, "href") == ["/t/1"]
    end

    assert render_row(navigate: "/a") |> att("data-phx-link") == ["redirect"]
    assert render_row(patch: "/a") |> att("data-phx-link") == ["patch"]
    assert render_row(href: "/a") |> att("data-phx-link") == []
  end

  test "phx-click makes it a button that does not submit a form" do
    doc = render_row(click: "open")
    assert tag(doc) == ["button"]
    assert att(doc, "type") == ["button"]
    assert att(doc, "phx-click") == ["open"]
  end

  test "selected, the text parts and class" do
    doc =
      render_row(
        selected: true,
        patch: "/t/1",
        identifier: "#1",
        parent: "Billing",
        description: "mail",
        class: "mine"
      )

    assert att(doc, "aria-current") == ["true"]
    assert att(doc, "data-selected") != []
    assert att(doc, "data-lines") == ["2"]
    assert att(doc, "class") == ["lui-list-row mine"]
    assert text(doc, "id") == "#1"
    assert text(doc, "parent") == "Billing ›"
    assert text(doc, "subtitle") == "mail"
  end

  test "a link, a button and plain content all show selected and a second line" do
    for as <- [[href: "/a"], [click: "open"], []] do
      doc = render_row([selected: true, description: "mail"] ++ as)
      assert att(doc, "aria-current") == ["true"], inspect(as)
      assert att(doc, "data-selected") == ["data-selected"], inspect(as)
      assert att(doc, "data-lines") == ["2"], inspect(as)
      doc = render_row(as)
      assert att(doc, "aria-current") == [], inspect(as)
      assert att(doc, "data-selected") == [], inspect(as)
      assert att(doc, "data-lines") == [], inspect(as)
    end
  end

  test "a long title, parent, second line or id ends in … and keeps its whole text" do
    long = String.duplicate("very long ", 30)
    doc = render_row(title: long, parent: long, description: long, identifier: long)
    assert Floki.text(Floki.find(doc, ".lui-list-row-line > .lui-list-row-name")) == long
    assert Floki.find(doc, ".lui-list-row-line > .lui-list-row-parent") != []

    css = File.read!("assets/css/lantern_ui.css")
    ellipsis = "overflow: hidden; text-overflow: ellipsis;"
    assert css =~ ".lui-list-row-line > span { #{ellipsis} }"
    assert css =~ ".lui-list-row-subtitle { #{ellipsis} white-space: nowrap; }"
    assert css =~ ~r/\.lui-list-row-title \{\s*min-width: 0;/
    assert css =~ ~r/\.lui-list-row-id \{[^}]*max-width: 35%;[^}]*text-overflow: ellipsis;/
  end

  test "with wrap, and in a row that is open, the lines go on instead" do
    row = [%{__slot__: :inner_block, inner_block: fn _, _ -> "x" end}]
    assert render_component(&list_rows/1, wrap: true, inner_block: row) =~ "data-wrap"
    refute render_component(&list_rows/1, inner_block: row) =~ "data-wrap"

    css = File.read!("assets/css/lantern_ui.css")
    lines = ":is(.lui-list-row-line, .lui-list-row-subtitle)"
    assert css =~ ~r/#{Regex.escape(".lui-list[data-wrap] #{lines}")}[^{]*\{ white-space: normal;/
    assert css =~ "[open] > summary #{lines}"
  end

  test "slots land in their columns" do
    assigns = %{}

    html =
      rendered_to_string(~H"""
      <.list_row title="T">
        <:leading>L</:leading>
        <:meta>M</:meta>
        <:trailing>R</:trailing>
      </.list_row>
      """)

    doc = Floki.parse_fragment!(html)
    assert text(doc, "leading") == "L"
    assert text(doc, "meta") == "M"
    assert text(doc, "trailing") == "R"
  end

  test "a button beside the link of a row is not inside it" do
    assigns = %{}

    row = ~H"""
    <.list_row title="Priya" navigate="/p" id="r" data-x="1" target="_blank">
      <:note><code>a1</code></:note>
      <:line>Yesterday</:line>
      <:actions><.button phx-click="remove">Remove</.button></:actions>
    </.list_row>
    """

    doc = row |> rendered_to_string() |> Floki.parse_fragment!()
    assert [{"div", attrs, _}] = doc
    assert {"id", "r"} in attrs and {"data-x", "1"} in attrs
    refute List.keymember?(attrs, "target", 0)
    assert Floki.attribute(doc, "a.lui-list-row-cover", "target") == ["_blank"]
    assert Floki.attribute(doc, "a.lui-list-row-cover", "href") == ["/p"]
    assert Floki.find(doc, "a button") == []
    assert doc |> Floki.find(".lui-list-row-action button") |> length() == 1
    assert doc |> Floki.find(".lui-list-row-note code") |> Floki.text() == "a1"
  end

  test "a row that is pressed and has a button of its own sends its event from its title" do
    assigns = %{}

    row = ~H"""
    <.list_row title="Frankfurt" pressed={false} phx-click="pick" phx-value-id="fra">
      <:actions><.button>More</.button></:actions>
    </.list_row>
    <.list_row title="Paris" pressed phx-click="pick" />
    """

    doc = row |> rendered_to_string() |> Floki.parse_fragment!()
    assert Floki.attribute(doc, "button.lui-list-row-cover", "phx-value-id") == ["fra"]
    assert Floki.attribute(doc, "[aria-pressed]", "aria-pressed") == ["false", "true"]
    assert doc |> Floki.find(".lui-list-row-check[data-checked]") |> length() == 1
  end

  test "with content the row opens, and a patch leaves it as it is" do
    assigns = %{}

    row = ~H"""
    <.list_row title="Region" open id="q">
      <:content>Decides the price</:content>
    </.list_row>
    <.list_row title="Plain"></.list_row>
    """

    doc = row |> rendered_to_string() |> Floki.parse_fragment!()
    assert [{"details", attrs, _}] = Floki.find(doc, "details")
    assert List.keymember?(attrs, "open", 0) and {"id", "q"} in attrs
    assert List.keyfind(attrs, "phx-mounted", 0) |> elem(1) =~ "open"
    assert doc |> Floki.find("details .lui-list-row-body") |> Floki.text() =~ "Decides"
  end

  test "the list holds the rows in one element, for a stream, and its empty line outside" do
    assigns = %{}

    list = ~H"""
    <.list_rows id="keys" label="Keys" phx-update="stream" size="lg" color="danger">
      <.list_row title="A" inactive color="danger" id="a" />
      <:empty>None</:empty>
      <:footer>More</:footer>
    </.list_rows>
    <.show_more label="2 more"><.list_row title="B" /></.show_more>
    """

    doc = list |> rendered_to_string() |> Floki.parse_fragment!()
    assert Floki.attribute(doc, "#keys", "phx-update") == ["stream"]
    assert Floki.attribute(doc, "#keys", "aria-label") == ["Keys"]
    assert Floki.find(doc, "#keys .lui-list-empty") == []
    assert Floki.attribute(doc, ".lui-list", "data-size") == ["lg"]
    assert Floki.attribute(doc, ".lui-list", "data-color") == ["danger"]
    assert Floki.attribute(doc, "#a", "data-inactive") != []
    assert Floki.attribute(doc, "#a", "data-color") == ["danger"]
    assert doc |> Floki.find("summary span") |> Enum.map(&Floki.text/1) == ["2 more", "Show less"]
  end

  test "with content a row keeps its link and its buttons, beside what opens it" do
    assigns = %{}

    row = ~H"""
    <.list_row title="Retry" navigate="/t/1" target="_blank" id="r" data-x="1" selected open>
      <:actions><.button phx-click="undo">Undo</.button></:actions>
      <:content>Why</:content>
    </.list_row>
    <.list_row title="Plain" selected>
      <:content>Why</:content>
    </.list_row>
    """

    doc = row |> rendered_to_string() |> Floki.parse_fragment!()
    assert Floki.attribute(doc, "#r[data-x] > .lui-list-row a", "href") == ["/t/1"]
    assert Floki.attribute(doc, "a", "target") == ["_blank"]
    assert Floki.attribute(doc, "#r", "target") == []
    assert Floki.attribute(doc, "a", "aria-current") == ["true"]
    assert Floki.attribute(doc, ".lui-list-row-action button", "phx-click") == ["undo"]
    assert Floki.attribute(doc, "#r > details[open] > summary", "aria-label") == ["Retry"]
    assert text(doc, "body") =~ "Why"
    # HTML allows nothing to press inside a summary.
    assert Floki.find(doc, "summary a, summary button") == []
    # A link over the whole line would leave nothing to open it with.
    assert Floki.find(doc, ".lui-list-row-cover") == []
    assert Floki.attribute(doc, "summary.lui-list-row", "aria-current") == ["true"]
  end

  test "selected says so beside a button, with and without a link" do
    assigns = %{}

    row = ~H"""
    <.list_row title="A" selected>
      <:actions><.button>x</.button></:actions>
    </.list_row>
    <.list_row title="B" selected navigate="/b">
      <:actions><.button>x</.button></:actions>
    </.list_row>
    """

    doc = row |> rendered_to_string() |> Floki.parse_fragment!()
    assert doc |> Floki.find("[aria-current=true]") |> Enum.map(&elem(&1, 0)) == ["div", "a"]
  end

  test "flush and columns are on the list, and not there without them" do
    assigns = %{}

    [plain, flush] =
      ~H"""
      <.list_rows flush={nil} columns={nil}><.list_row title="A" /></.list_rows>
      <.list_rows flush columns={2}><.list_row title="A" /></.list_rows>
      """
      |> rendered_to_string()
      |> Floki.parse_fragment!()
      |> Floki.find(".lui-list")

    assert Floki.attribute(plain, "data-flush") == []
    assert Floki.attribute(plain, "data-columns") == []
    assert Floki.attribute(flush, "data-flush") != []
    assert Floki.attribute(flush, "data-columns") == ["2"]
  end

  test "the examples of rows that open have an id, because the browser finds them by it" do
    {:docs_v1, _, _, _, _, _, docs} = Code.fetch_docs(LanternUI.Components.ListRow)
    [text] = for {{:function, :list_row, 1}, _, _, %{"en" => text}, _} <- docs, do: text
    rows = Regex.scan(~r/<\.list_row\b(?:(?!<\/\.list_row>).)*<:content>/s, text)
    assert rows != []
    for [row] <- rows, do: assert(row =~ ~r/^<\.list_row[^>]* id=/)
  end

  test "on a phone the chevron keeps its place when a button goes under the title" do
    css = File.read!("assets/css/lantern_ui.css")

    assert css =~
             ~r/lui-list-row-action .lui-btn[^{]*\) > \.lui-list-row-chevron \{ position: absolute/
  end
end
