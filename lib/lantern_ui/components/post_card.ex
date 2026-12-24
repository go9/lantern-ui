defmodule LanternUI.Components.PostCard do
  @moduledoc """
  `post_card/1` is one entry in a list of articles: a blog, a changelog, release notes, news.

  It shows a small label, the title as a heading link, a short summary, and one line with
  who wrote it, when, and its tags. The title is the only link. For a dense list in an app use `list_row`; for a
  picture with a caption, `media_tile`.
  """
  use Phoenix.Component

  alias LanternUI.{Class, Dates, Shared}
  alias LanternUI.Components.Avatar

  @doc """
      <.post_card
        title="Moving the invoices to a queue"
        navigate="/blog/12-moving-the-invoices-to-a-queue"
        label="Billing"
        date={~D[2026-03-04]}
        author="Ada Lovelace"
        tags={["queues", "postgres"]}
        summary="Invoices used to go out in one long request. Now each one is a job."
      />

  A page picks the heading level: `h2` in a list under the page title, `h3` under a section
  heading.

      <.post_card heading="h3" title="Release 4.2" href="/changelog/4-2" date="2026-02-10" />

  A list with the whole page to itself reads better with `wide`: the date at the left, the label and
  the tags at the right. On a small window it is the same as without.

      <.post_card wide title="Release 4.2" label="Billing" date="2026-02-10" tags={["queues"]} />
  """
  attr(:title, :string, required: true, doc: "The heading, and the text of the link.")
  attr(:navigate, :string, default: nil, doc: "Go to another LiveView.")
  attr(:patch, :string, default: nil, doc: "Patch the current LiveView.")
  attr(:href, :string, default: nil, doc: "Load a page, here or on another site.")

  attr(:heading, :string,
    default: "h2",
    values: ~w(h2 h3 h4),
    doc: "Level of the title: `h2` in a list under the page title, `h3` under a section."
  )

  attr(:label, :string, default: nil, doc: "Small text above the title, such as a category.")
  attr(:summary, :string, default: nil, doc: "What it is about, in a sentence or two.")

  attr(:date, :any,
    default: nil,
    doc: "The day it came out: a `Date`, a time stamp or ISO 8601 text."
  )

  attr(:author, :string, default: nil, doc: "Who wrote it.")

  attr(:author_image, :string,
    default: nil,
    doc: "Address of the author's photo, shown beside the name."
  )

  attr(:tags, :list, default: [], doc: "Words that file it, shown after the date.")

  attr(:wide, :boolean,
    default: false,
    doc: "One row in three columns, for a list as wide as the page."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML attributes.")

  def post_card(assigns) do
    assigns =
      assign(assigns,
        day: Dates.to_date(assigns.date),
        author: present(assigns.author),
        author_image: present(assigns.author_image),
        label: present(assigns.label),
        summary: present(assigns.summary),
        title: present(assigns.title),
        tags: Enum.filter(assigns.tags || [], &present/1),
        navigate: Shared.safe_href(assigns.navigate),
        patch: Shared.safe_href(assigns.patch),
        href: Shared.safe_href(assigns.href)
      )

    assigns = assign(assigns, :link?, !!(assigns.navigate || assigns.patch || assigns.href))

    ~H"""
    <article class={Class.merge(["lui-post-card", @class])} data-wide={@wide} {@rest}>
      <p :if={@label} class="lui-post-card-label">{@label}</p>
      <.dynamic_tag :if={@title} tag_name={@heading || "h2"} class="lui-post-card-title">
        <.link :if={@link?} navigate={@navigate} patch={@patch} href={@href}>{@title}</.link>
        <span :if={!@link?}>{@title}</span>
      </.dynamic_tag>
      <p :if={@summary} class="lui-post-card-summary">{@summary}</p>
      <div :if={@author || @day || @tags != []} class="lui-post-card-byline">
        <Avatar.avatar :if={@author && @author_image} size="xs" aria-hidden="true">
          <img src={@author_image} alt="" />
        </Avatar.avatar>
        <span :if={@author}>{@author}</span>
        <time :if={@day} datetime={Date.to_iso8601(@day)}>{Dates.long(@day)}</time>
        <ul :if={@tags != []} class="lui-post-card-tags" aria-label={Shared.translate("Tags")}>
          <li :for={tag <- @tags} title={tag}>{tag}</li>
        </ul>
      </div>
    </article>
    """
  end

  defp present(text) when is_binary(text), do: if(String.trim(text) != "", do: text)
  defp present(_), do: nil
end
