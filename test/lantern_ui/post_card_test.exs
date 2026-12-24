defmodule LanternUI.PostCardTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  alias LanternUI.Components.PostCard

  defp render(fun), do: fun.(%{__changed__: nil}) |> rendered_to_string()

  test "the title is a heading link, and the only link" do
    html =
      render(fn assigns ->
        ~H"""
        <PostCard.post_card
          title="Moving the invoices to a queue"
          navigate="/blog/12"
          label="Billing"
          date={~D[2026-03-04]}
          author="Ada Lovelace"
          tags={["queues", "postgres"]}
          summary="Each invoice is a job now."
        />
        """
      end)

    assert html =~ ~r{<article class="lui-post-card">}

    assert html =~
             ~r{<h2 class="lui-post-card-title">\s*<a href="/blog/12"[^>]*>Moving the invoices to a queue</a>}

    assert length(Regex.scan(~r/<a /, html)) == 1
    assert html =~ ~s(<p class="lui-post-card-label">Billing</p>)
    assert html =~ "Each invoice is a job now."
    assert html =~ ~s(<time datetime="2026-03-04">March 4, 2026</time>)
    refute html =~ "lui-avatar"
    assert html =~ ~s(<span>Ada Lovelace</span>)
    assert html =~ ~s(aria-label="Tags")
    assert html =~ ~s(<li title="queues">queues</li>) and html =~ "postgres"
  end

  test "the page picks the heading level" do
    html = render(fn assigns -> ~H'<PostCard.post_card heading="h3" title="Release 4.2" />' end)
    assert html =~ ~s(<h3 class="lui-post-card-title">)
    refute html =~ "<h2"
  end

  test "without a link the title is text" do
    html = render(fn assigns -> ~H'<PostCard.post_card title="Draft" />' end)
    refute html =~ "<a "
    assert html =~ "<span>Draft</span>"
  end

  test "a script address leaves the title as text" do
    for href <- [
          "javascript:alert(1)",
          " JavaScript:alert(1)",
          "java\tscript:alert(1)",
          "\x01javascript:alert(1)",
          "data:text/html,x"
        ] do
      html =
        render(fn assigns ->
          assigns = assign(assigns, :href, href)
          ~H'<PostCard.post_card title="T" href={@href} />'
        end)

      refute html =~ "<a ", href
      assert html =~ "<span>T</span>"
    end

    assert render(fn assigns -> ~H'<PostCard.post_card title="T" href="https://x.test/a" />' end) =~
             ~s(href="https://x.test/a")
  end

  test "a script address in navigate or patch leaves the title as text too" do
    for attr <- [:navigate, :patch], href <- ["javascript:alert(1)", "java\tscript:x"] do
      html =
        render(fn assigns ->
          assigns = assign(assigns, :links, [{attr, href}])
          ~H'<PostCard.post_card title="T" {@links} />'
        end)

      refute html =~ "<a ", "#{attr} #{inspect(href)}"
    end
  end

  test "a blank title renders no empty heading" do
    html = render(fn assigns -> ~H'<PostCard.post_card title="" date="2026-02-10" />' end)
    refute html =~ "<h2"
  end

  test "a long tag ends in an ellipsis inside the card" do
    html =
      render(fn assigns ->
        ~H'<PostCard.post_card title="T" tags={[String.duplicate("x", 200)]} />'
      end)

    assert html =~ ~r/<li title="x{200}">x{200}<\/li>/
    css = File.read!("assets/css/lantern_ui.css")

    assert css =~
             ~r/\.lui-post-card-tags > li \{[^}]*max-width: 100%;[^}]*text-overflow: ellipsis;/
  end

  test "the avatar shows only with a photo, hidden from screen readers" do
    html =
      render(fn assigns ->
        ~H'<PostCard.post_card title="T" author="Ada Lovelace" author_image="/ada.png" />'
      end)

    assert html =~ ~s(<img src="/ada.png" alt="">)
    refute html =~ ">AL<"
    assert html =~ ~s(aria-hidden="true")
  end

  test "nil, blank and unreadable values leave their part out" do
    html =
      render(fn assigns ->
        ~H"""
        <PostCard.post_card
          title="T"
          label=""
          author="  "
          author_image={nil}
          date="not a date"
          tags={nil}
          heading={nil}
          summary={nil}
        />
        """
      end)

    assert html =~ "<h2"
    refute html =~ "lui-post-card-label"
    refute html =~ "lui-post-card-byline"
    refute html =~ "lui-post-card-tags"
    refute html =~ "lui-post-card-summary"
  end

  test "a time stamp or ISO text is shown as its day" do
    html =
      render(fn assigns -> ~H'<PostCard.post_card title="T" date="2026-02-10T09:00:00Z" />' end)

    assert html =~ ~s(<time datetime="2026-02-10">February 10, 2026</time>)
  end

  test "text is escaped" do
    html =
      render(fn assigns ->
        ~H"""
        <PostCard.post_card title="<script>x</script>" author="<b>A</b>" tags={["<i>t</i>"]} />
        """
      end)

    refute html =~ "<script>"
    refute html =~ "<b>A"
    refute html =~ "<i>t"
  end

  test "a long word breaks instead of widening the page" do
    css = File.read!("assets/css/lantern_ui.css")
    assert css =~ ~r/\.lui-post-card \{[^}]*overflow-wrap: anywhere;/
  end

  test "blank tags are left out, and tags alone still make a line" do
    html = render(fn assigns -> ~H'<PostCard.post_card title="T" tags={["", "ops"]} />' end)
    assert html =~ "lui-post-card-byline"
    assert [_] = Regex.scan(~r/<li /, html)
  end

  test "wide is on the element only when asked" do
    assert render(fn assigns -> ~H"<PostCard.post_card title=\"A\" wide />" end) =~ "data-wide"
    refute render(fn assigns -> ~H"<PostCard.post_card title=\"A\" />" end) =~ "data-wide"
  end
end
