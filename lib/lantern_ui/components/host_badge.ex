defmodule LanternUI.Components.HostBadge do
  @moduledoc """
  `host_badge/1` names the service that runs an app or a database.
  """
  use Phoenix.Component

  alias LanternUI.{Class, Shared}
  alias LanternUI.Components.Badge

  @doc """
  The name of a host, in a small `badge/1`.

      <.host_badge host="Fly" />
      <.host_badge host="Neon" coming_soon />

  `coming_soon` says that people cannot choose it yet. It does not disable anything: do that on
  the radio button next to it.
  """
  attr(:host, :string, required: true, doc: "Name of the host.")
  attr(:coming_soon, :boolean, default: false, doc: "Adds `Coming soon`, in a quiet color.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")

  def host_badge(assigns) do
    ~H"""
    <Badge.badge
      size="sm"
      class={Class.merge(["lui-host-badge", @class])}
      data-coming-soon={@coming_soon && "true"}
      {@rest}
    >
      {@host}<span :if={@coming_soon}> · {Shared.translate("Coming soon")}</span>
    </Badge.badge>
    """
  end
end
