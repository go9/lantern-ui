defmodule LanternUI.Components.Skeleton do
  @moduledoc """
  `skeleton/1` holds the place of content that is still loading. CSS only.
  """
  use Phoenix.Component

  alias LanternUI.Class

  @doc """
  A pulsing block. Give it the size of what it stands for with `class` or `style`.

      <.skeleton />
      <.skeleton variant="text" style="width: 60%" />
      <.skeleton variant="circle" />

  Screen readers skip it. Put `label` on one skeleton of a group to say what is loading.

      <.skeleton label="Loading profile" />
  """
  attr(:variant, :string,
    default: "block",
    values: ~w(block text circle),
    doc: "`block` is a 16px bar, `text` is one line of type, `circle` stands for an avatar."
  )

  attr(:label, :string,
    default: nil,
    doc: "Announced once, politely. It wraps the skeleton in a `role=\"status\"` box."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes, `style` among them.")

  def skeleton(%{label: label} = assigns) when is_binary(label) do
    ~H"""
    <div class="lui-skeleton-status" role="status">
      <span class="lui-sr-only">{@label}</span>
      <.shape variant={@variant} class={@class} rest={@rest} />
    </div>
    """
  end

  def skeleton(assigns) do
    ~H"""
    <.shape variant={@variant} class={@class} rest={@rest} />
    """
  end

  defp shape(assigns) do
    ~H"""
    <span
      class={Class.merge(["lui-skeleton", @class])}
      data-variant={@variant != "block" && @variant}
      aria-hidden="true"
      {@rest}
    ></span>
    """
  end
end
