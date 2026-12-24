defmodule LanternUI.Components.PostCard do
  @moduledoc """
  `post_card/1` is one entry in a list of articles: a blog, a changelog, release notes, news.

  It shows a small label, the title as a heading link, a short summary, who wrote it and when,
  and its tags. The title is the only link. For a dense list in an app use `list_row`; for a
  picture with a caption, `media_tile`.
  """
  use Phoenix.Component

  alias LanternUI.{Class, Dates, Shared}
  alias LanternUI.Components.{Avatar, Badge}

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

  attr(:author, :string, default: nil, doc: "Who wrote it. Its initials stand in for a photo.")
  attr(:author_image, :string, default: nil, doc: "Address of the author's photo.")
  attr(:tags, :list, default: [], doc: "Words that file it, shown as badges.")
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
        href: safe(assigns.href)
      )

    assigns = assign(assigns, :link?, !!(assigns.navigate || assigns.patch || assigns.href))

    ~H"""
    <article class={Class.merge(["lui-post-card", @class])} {@rest}>
      <p :if={@label} class="lui-post-card-label">{@label}</p>
      <.dynamic_tag tag_name={@heading || "h2"} class="lui-post-card-title">
        <.link :if={@link?} navigate={@navigate} patch={@patch} href={@href}>{@title}</.link>
        <span :if={!@link?}>{@title}</span>
      </.dynamic_tag>
      <p :if={@summary} class="lui-post-card-summary">{@summary}</p>
      <p :if={@author || @day} class="lui-post-card-byline">
        <Avatar.avatar :if={@author && @author_image} size="xs" aria-hidden="true">
          <img src={@author_image} alt="" />
        </Avatar.avatar>
        <Avatar.avatar
          :if={@author && !@author_image}
          size="xs"
          initials={initials(@author)}
          aria-hidden="true"
        />
        <span :if={@author}>{@author}</span>
        <time :if={@day} datetime={Date.to_iso8601(@day)}>{Dates.long(@day)}</time>
      </p>
      <ul :if={(@tags || []) != []} class="lui-post-card-tags" aria-label={Shared.translate("Tags")}>
        <li :for={tag <- @tags}>
          <Badge.badge size="sm" variant="outline">{tag}</Badge.badge>
        </li>
      </ul>
    </article>
    """
  end

  # A `javascript:` or other script address is no link at all, not a crash.
  defp safe(href) when is_binary(href) do
    case URI.parse(String.trim(href)) do
      %URI{scheme: scheme} when scheme in [nil, "http", "https", "mailto"] -> href
      _ -> nil
    end
  end

  defp safe(_), do: nil

  defp present(text) when is_binary(text), do: if(String.trim(text) != "", do: text)
  defp present(_), do: nil

  defp initials(name) do
    name
    |> String.split()
    |> Enum.take(2)
    |> Enum.map_join(&String.first/1)
    |> String.upcase()
  end
end
