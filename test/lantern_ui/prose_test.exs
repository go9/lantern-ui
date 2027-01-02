defmodule LanternUI.ProseTest do
  use ExUnit.Case, async: true
  use LanternUI, only: [prose_code: 1, prose_table: 1]
  import Phoenix.Component
  import LanternUI.Components.DiffViewer
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  defp parse(rendered), do: rendered |> rendered_to_string() |> Floki.parse_fragment!()

  test "text and language are escaped and copy keeps the original" do
    assigns = %{source: "<script>\"&\"</script>\n"}
    html = parse(~H|<.prose_code id="a" language="<img>" code={@source} />|)
    assert Floki.find(html, "script,img") == []
    assert Floki.text(Floki.find(html, "figcaption")) =~ "<img>"
    assert Floki.text(Floki.find(html, "pre[tabindex='0'] code")) == assigns.source
    assert Floki.attribute(html, "#a-copy", "data-value") == [assigns.source]
    assert Floki.find(parse(~H|<.prose_code code={nil} />|), "button[disabled]") != []
  end

  test "a prepared body replaces the plain text, not the clipboard" do
    assigns = %{body: Phoenix.HTML.raw("<pre tabindex=\"0\"><mark>added</mark></pre>")}

    html =
      parse(~H|<.prose_code code="+added" class="example" data-test="one">{@body}</.prose_code>|)

    assert Floki.text(Floki.find(html, ".example[data-test=one] pre mark")) == "added"
    assert Floki.attribute(html, "[data-value]", "data-value") == ["+added"]
    assert length(Floki.find(html, "pre")) == 1
  end

  test "a diff copies the source rather than the line numbers" do
    assigns = %{patch: "@@ -1 +1 @@\n-old\n+new"}
    html = parse(~H|<.prose_code code={@patch}><.diff_viewer patch={@patch} /></.prose_code>|)
    assert Floki.text(Floki.find(html, ".lui-diff")) =~ "new"
    assert Floki.attribute(html, "[data-value]", "data-value") == [assigns.patch]
    assert Floki.find(html, "pre") == []
  end

  test "a named keyboard scroll region keeps the table structure" do
    assigns = %{}
    html = parse(~H|<.prose_table label="Orders">
  <table>
    <tbody>
      <tr>
        <td>42</td>
      </tr>
    </tbody>
  </table>
</.prose_table>|)

    assert Floki.text(
             Floki.find(html, "[role=region][aria-label=Orders][tabindex='0'] > table td")
           ) == "42"
  end
end
