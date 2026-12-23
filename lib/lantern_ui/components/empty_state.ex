defmodule LanternUI.Components.EmptyState do
  @moduledoc """
  `empty_state/1` says why a table, list or panel has nothing in it, and what to do.
  """
  use Phoenix.Component

  alias LanternUI.Class

  @doc """
  An icon, a title, a sentence and one action.

      <.empty_state icon="folder-open" title="No files yet">
        Files you upload show up here.
        <:actions><.button size="sm">Upload</.button></:actions>
      </.empty_state>

  `kind` picks the icon for the usual cases: `first_use` (offer to create), `no_match` (offer to
  clear the filters), `error` (offer to retry) and `restricted` (no action).

      <.empty_state kind="no_match" title="No results" />

  Where a list or a table would be, `framed` puts a dashed line around it.
  """
  attr(:kind, :string,
    default: nil,
    values: [nil | ~w(first_use no_match error restricted)],
    doc: "Why it is empty. Sets the icon; `error` is also announced as an alert."
  )

  attr(:icon, :string,
    default: nil,
    doc: "A Lantern icon name or a `hero-*` class from your app. Replaces the kind's icon."
  )

  attr(:title, :string, required: true, doc: "What is missing, in a few words.")
  attr(:framed, :boolean, default: false, doc: "A dashed line around it.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")
  slot(:inner_block, doc: "One sentence under the title.")
  slot(:actions, doc: "A button or link.")

  @kind_icons %{
    "first_use" => "inbox",
    "no_match" => "magnifying-glass",
    "error" => "exclamation-circle",
    "restricted" => "folder"
  }

  def empty_state(assigns) do
    assigns = assign(assigns, :icon, assigns.icon || @kind_icons[assigns.kind])

    ~H"""
    <div
      class={Class.merge(["lui-empty", @class])}
      data-kind={@kind}
      data-framed={@framed}
      role={@kind == "error" && "alert"}
      {@rest}
    >
      <%= case @icon do %>
        <% nil -> %>
        <% "hero-" <> _ -> %>
          <span class={["lui-empty-icon", @icon]} aria-hidden="true"></span>
        <% name -> %>
          <LanternUI.Components.Icon.icon name={name} class="lui-empty-icon" />
      <% end %>
      <p class="lui-empty-title">{@title}</p>
      <div :if={@inner_block != []} class="lui-empty-desc">{render_slot(@inner_block)}</div>
      <div :if={@actions != []} class="lui-empty-actions">
        <span :for={a <- @actions}>{render_slot(a)}</span>
      </div>
    </div>
    """
  end
end
