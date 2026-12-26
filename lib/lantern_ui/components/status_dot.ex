defmodule LanternUI.Components.StatusDot do
  @moduledoc """
  `status_dot/1` is a small dot with a word: how one thing is right now. An icon can take the
  place of the dot, and a line can stand under the word.

  In a list where the state is the point, use `badge`. For steps of work, use `status_glyph`.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Components.Icon

  @doc """
  The word says the same as the color:

      <.status_dot color="success">Running</.status_dot>

  `pulse` is for what goes on right now. Without a word, give it a `label` for screen readers, or
  leave it out when the text beside it says the same:

      <.status_dot color="info" pulse>Deploying</.status_dot>
      <.status_dot color="danger" label="Offline" /> web-1

  When the states differ in kind, an `icon` says more than a color, and a `description` says what
  the word means here:

      <.status_dot icon="square-2-stack" description="with its data">Copied</.status_dot>
      <.status_dot icon="user" color="warning" description="with production">Shared</.status_dot>
  """
  attr(:color, :string,
    default: "neutral",
    values: ~w(neutral info success warning danger),
    doc: "Color of the dot or the icon."
  )

  attr(:icon, :string, default: nil, doc: "Name of an `icon/1` in place of the dot.")
  attr(:description, :string, default: nil, doc: "A line under the word.")

  attr(:pulse, :boolean, default: false, doc: "It is going on right now.")
  attr(:label, :string, default: nil, doc: "Text for screen readers, when nothing is inside.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML attributes, such as `title` for the reason.")
  slot(:inner_block, doc: "The word beside it.")

  def status_dot(assigns) do
    ~H"""
    <span
      class={Class.merge(["lui-status-dot", @class])}
      data-color={@color || "neutral"}
      data-pulse={@pulse}
      data-icon={!!@icon}
      {@rest}
    >
      <Icon.icon :if={@icon} name={@icon} />
      <span :if={!@icon} class="lui-status-dot-mark" aria-hidden="true"></span>
      <span :if={@description} class="lui-status-dot-text">
        <span>{render_slot(@inner_block)}</span>
        <small>{@description}</small>
      </span>
      {if !@description, do: render_slot(@inner_block)}<span
        :if={@label}
        class="lui-sr-only"
      >{@label}</span>
    </span>
    """
  end
end
