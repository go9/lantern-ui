defmodule LanternUI.Agent.StreamingTextTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  defp render(fun, assigns \\ %{}) do
    fun.(Map.put(assigns, :__changed__, nil)) |> rendered_to_string() |> Floki.parse_fragment!()
  end

  defp text(html, selector),
    do:
      html
      |> Floki.find(selector)
      |> Floki.text()
      |> String.trim()
      |> String.replace(~r/\s+/, " ")

  import LanternUI.Agent.StreamingText

  test "while it streams, the text is busy and a screen reader hears that once" do
    html = render(fn assigns -> ~H|<.streaming_text id="a" streaming>
  <p>Pist</p>
</.streaming_text>| end)
    assert [_] = Floki.find(html, ~s(#a[data-streaming] #a-text[aria-busy="true"] p))
    assert text(html, ~s|[role="status"]:not(#a-copy-status)|) == "Writing the answer"

    html = render(fn assigns -> ~H|<.streaming_text id="a">
  <p>Pistachio</p>
</.streaming_text>| end)
    assert Floki.find(html, "[data-streaming], [aria-busy]") == []
    assert text(html, ~s([role="status"])) == ""
  end

  test "copies the text on screen, or the text it is given" do
    copy = fn html ->
      [{_, attrs, _}] = Floki.find(html, "#a-copy")
      Map.new(attrs)
    end

    html = render(fn assigns -> ~H|<.streaming_text id="a">x</.streaming_text>| end)
    assert %{"data-from" => "a-text", "aria-label" => "Copy"} = copy.(html)
    assert Floki.find(html, "[data-lui-copy]") == []

    html =
      render(fn assigns -> ~H|<.streaming_text id="a" copy_text="**x**">x</.streaming_text>| end)

    assert Floki.attribute(html, "#a-text", "data-lui-copy") == ["**x**"]
  end

  test "the thumbs send which one, and show the chosen one" do
    html =
      render(fn assigns ->
        ~H|<.streaming_text id="a" on_retry="again" on_feedback="rate" feedback="down">x</.streaming_text>|
      end)

    thumbs = Floki.find(html, ~s([phx-click="rate"]))
    assert Floki.attribute(thumbs, "phx-value-feedback") == ["up", "down"]
    assert Floki.attribute(thumbs, "aria-pressed") == ["false", "true"]
    assert Floki.attribute(html, ~s([phx-click="again"]), "aria-label") == ["Answer again"]
  end

  test "sources are counted, three show their icon, and the list is closed" do
    html =
      render(fn assigns ->
        ~H"""
        <.streaming_text id="a">
          x
          <:source :for={i <- 1..4} title={"Page #{i}"} href={"https://www.s#{i}.com/x"} image="/i.svg" />
        </.streaming_text>
        """
      end)

    assert text(html, ".lui-agent-answer-sources") == "4 sources"
    assert length(Floki.find(html, ".lui-agent-answer-stack img")) == 3
    assert [_] = Floki.find(html, ~s([aria-expanded="false"][aria-controls="a-sources"]))
    assert [_] = Floki.find(html, ~s(#a-sources[data-open="false"]))
    assert length(Floki.find(html, ~s(#a-sources a[target="_blank"][rel="noreferrer"]))) == 4
    assert text(html, "#a-sources li:first-child") == "Page 1s1.com"

    html =
      render(fn assigns ->
        ~H|<.streaming_text><:source title="P" href="/p" />x</.streaming_text>|
      end)

    assert text(html, ".lui-agent-answer-sources") == "P 1 source"
    assert text(html, ".lui-agent-answer-host") == "/p"
  end

  test "follow-ups are buttons in a named list, and come one after the other" do
    html =
      render(fn assigns ->
        ~H|<.streaming_text id="a">
  x<:follow_up :for={i <- 1..5} on_click={"ask-#{i}"}>Q{i}</:follow_up>
</.streaming_text>|
      end)

    assert text(html, "#a-next") == "Follow-ups"

    assert Floki.attribute(html, ~s([aria-labelledby="a-next"] button), "phx-click") |> length() ==
             5

    assert Floki.attribute(html, "li", "style") == for(i <- [0, 1, 2, 3, 3], do: "--i: #{i}")
  end

  test "a plain answer has only the copy button, also with nil for everything" do
    html =
      render(fn assigns ->
        ~H"""
        <.streaming_text
          id={nil}
          streaming={nil}
          copy_text={nil}
          on_retry={nil}
          on_feedback={nil}
          feedback={nil}
          class={nil}
          data-x="1"
        >
          x
          <:follow_up on_click={nil}>Q</:follow_up>
        </.streaming_text>
        """
      end)

    assert [_] = Floki.find(html, ".lui-agent-answer[data-x]")
    assert length(Floki.find(html, ".lui-agent-answer-row button")) == 1
    assert Floki.find(html, "ul[aria-label=Sources]") == []
  end

  test "a citation names the site, or what you say" do
    html =
      render(fn assigns ->
        ~H|<.citation href="https://www.scoop.io/a?b" image="/s.svg" class="mine" data-x="1" />|
      end)

    assert text(html, ~s(a.lui-agent-citation.mine[data-x][target="_blank"])) == "scoop.io"
    assert [_] = Floki.find(html, ~s(img[src="/s.svg"][alt=""]))

    html =
      render(fn assigns ->
        ~H|<.citation href="https://scoop.io" image={nil} class={nil}>Scoop</.citation>|
      end)

    assert text(html, "a") == "Scoop"
    assert [_] = Floki.find(html, "svg.lui-agent-site")
  end

  test "the mark of a source is its number, its icon or the first letter of its title" do
    html =
      render(fn assigns ->
        ~H"""
        <.streaming_text id="a">
          x <:source title="Prices.pdf" number={2} image="/i.svg" />
          <:source title="Site" image="/i.svg" />
          <:source title=" élan" />
          <:source title="" />
        </.streaming_text>
        """
      end)

    for list <- [".lui-agent-answer-stack", "#a-sources"] do
      assert html |> Floki.find("#{list} span.lui-agent-site") |> Enum.map(&Floki.text/1) ==
               if(list == "#a-sources", do: ["2", "é", ""], else: ["2", "é"])

      assert length(Floki.find(html, "#{list} img")) == 1
    end

    assert Floki.attribute(html, ".lui-agent-answer-stack", "aria-hidden") == ["true"]
  end

  test "a long number is marked, and an address that is no link is not shown" do
    html =
      render(fn assigns ->
        ~H"""
        <.streaming_text id="a">
          x <:source title="A" number={9} />
          <:source title="B" number={1234} />
          <:source title="C" href=" javascript:alert(1)" />
        </.streaming_text>
        """
      end)

    assert text(html, "#a-sources [data-long]") == "1234"
    assert Floki.find(html, ".lui-agent-answer-host") == []
  end

  test "a source or a citation can be a page of the app" do
    html =
      render(fn assigns ->
        ~H"""
        <.streaming_text id="a">
          <.citation navigate="/docs/a">Guide</.citation><.citation patch="/b">B</.citation>
          <:source title="Guide" navigate="/docs/a" />
          <:source title="B" patch="/b" />
        </.streaming_text>
        """
      end)

    assert Floki.attribute(html, "a:not([target])", "data-phx-link") ==
             ~w(redirect patch redirect patch)

    assert Floki.find(html, ".lui-agent-answer-host") == []
  end

  @unsafe [
    "javascript:alert(1)",
    " javascript:alert(1)",
    "java\nscript:alert(1)",
    "JavaScript:x",
    "HTTPS://a.b",
    "data:text/html,x",
    "vbscript:x",
    "http:x",
    "",
    "docs"
  ]

  test "an address that is not a web page, a mail or a path is only text" do
    for to <- @unsafe, key <- [:href, :navigate, :patch] do
      html =
        render(
          fn assigns ->
            ~H"""
            <.streaming_text id="a">
              <.citation {@link}>Name</.citation><.citation {@link} />
              <:source title="Page" {@link} />
            </.streaming_text>
            """
          end,
          %{link: %{key => to}}
        )

      assert Floki.find(html, "a") == [], "#{key} #{inspect(to)} became a link"
      assert text(html, "#a-sources li") =~ "Page"
      assert text(html, "span.lui-agent-citation:first-child") == "Name"
    end

    for link <- [%{navigate: "mailto:a@b.c"}, %{patch: "mailto:a@b.c"}] do
      html = render(fn assigns -> ~H|<.citation {@link}>x</.citation>| end, %{link: link})
      assert Floki.find(html, "a") == []
    end

    for to <- ~w(https://a.b http://a.b mailto:a@b.c /a?b=1#c #c ?b=1) do
      html = render(fn assigns -> ~H|<.citation href={@to}>x</.citation>| end, %{to: to})
      assert Floki.attribute(html, "a", "href") == [to]
    end
  end

  test "a citation without a link is its name, and without a name nothing" do
    html =
      render(fn assigns ->
        ~H|<p>
  <.citation /><.citation href={nil} navigate={nil} patch={nil} class="x">Memory</.citation>
</p>|
      end)

    assert [{"p", _, [{"span", _, _} = name]}] = html
    assert text(name, ".lui-agent-citation.x") == "Memory"
  end

  test "a sent message keeps its text exactly and can be changed only with on_edit" do
    html =
      render(
        fn assigns ->
          ~H|<.sent_message id="m" text={@text} on_edit="resend" class="mine" data-x="1" />|
        end,
        %{text: " a\nb "}
      )

    assert html |> Floki.find("#m.mine[data-x] > p#m-text") |> Floki.text() == " a\nb "

    assert [_] =
             Floki.find(
               html,
               ~s(form#m-form[phx-submit="resend"] textarea[name="text"][phx-update="ignore"][aria-label])
             )

    assert [_] = Floki.find(html, ~s([data-edit][aria-label="Edit"]))
    assert Floki.attribute(html, "#m-copy", "data-from") == ["m-text"]

    html =
      render(fn assigns -> ~H|<.sent_message id={nil} text="a" on_edit={nil} class={nil} />| end)

    assert Floki.find(html, "form, [data-edit]") == []
  end
end
