defmodule LanternUI.Components.Alert do
  @moduledoc """
  `alert/1` is a message about the page or the last action, in the flow of the page.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Components.Icon
  alias LanternUI.Shared
  alias Phoenix.LiveView.JS

  @doc """
  An icon, a title and a message.

      <.alert color="success" title="Saved">Your changes were stored.</.alert>

  Give it `hide_close={false}` to let people dismiss it. Dismissing hides it in the browser;
  use `on_close` to tell the server as well.

      <.alert color="warning" title="Trial ends Friday" role="status" hide_close={false}>
        Add a card to keep your projects.
      </.alert>
  """
  attr(:id, :string, default: nil, doc: "Element id. Generated when omitted.")
  attr(:title, :string, default: nil, doc: "The message in a few words.")
  attr(:subtitle, :string, default: nil, doc: "A second line under the title.")

  attr(:color, :string,
    default: "neutral",
    values: ~w(neutral info success warning danger promo),
    doc: "What it means. It also picks the icon."
  )

  attr(:hide_icon, :boolean, default: false, doc: "Leave out the icon.")
  attr(:hide_close, :boolean, default: true, doc: "`false` adds the dismiss button.")

  attr(:role, :string,
    default: "alert",
    doc: "`alert` interrupts a screen reader. Use `status` for news that can wait."
  )

  attr(:tone_slots, :boolean,
    default: false,
    doc: "Use your own `--lantern-tone-<color>-bg` as the background, where you defined it."
  )

  attr(:dismiss_label, :string, default: "Close", doc: "Name of the dismiss button.")

  attr(:on_close, :any,
    default: nil,
    doc: "`JS` command or event name for the dismiss button. Setting it shows the button."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")
  slot(:icon, doc: "Your own icon in place of the color's.")
  slot(:inner_block, doc: "The message.")

  def alert(assigns) do
    assigns =
      assigns
      |> Shared.put_id(assigns.id, "alert")
      |> assign(:icon_name, default_icon(assigns.color))

    ~H"""
    <div
      id={@id}
      role={@role}
      class={Class.merge(["lui-alert", @class])}
      data-color={@color}
      data-tone={@color}
      data-tone-slots={@tone_slots || nil}
      {@rest}
    >
      <div :if={!@hide_icon} class="lui-alert-icon">
        <%= if @icon != [] do %>
          {render_slot(@icon)}
        <% else %>
          <Icon.icon name={@icon_name} />
        <% end %>
      </div>

      <div class="lui-alert-body">
        <strong :if={@title} class="lui-alert-title">{@title}</strong>
        <p :if={@subtitle} class="lui-alert-subtitle">{@subtitle}</p>
        {render_slot(@inner_block)}
      </div>

      <button
        :if={!@hide_close || @on_close}
        type="button"
        class="lui-alert-close"
        data-part="dismiss"
        aria-label={@dismiss_label || "Close"}
        phx-click={@on_close || JS.hide(to: "##{@id}")}
      >
        <Icon.icon name="x-mark" />
      </button>
    </div>
    """
  end

  defp default_icon("success"), do: "check-circle"
  defp default_icon(color) when color in ["warning", "danger"], do: "exclamation-circle"
  defp default_icon(_), do: "information-circle"
end
