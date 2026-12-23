defmodule LanternUI.Components.Alert do
  @moduledoc """
  `alert/1` is a message about the page or the last action, in the flow of the page.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Components.Icon
  alias LanternUI.Deprecated
  alias LanternUI.Shared
  alias Phoenix.LiveView.JS

  @doc """
  An icon, a title and a message.

      <.alert color="success" title="Saved">Your changes were stored.</.alert>

  With `closable` people can dismiss it: that hides it in the browser. Use `on_close` to
  tell the server instead. The focus moves on when the element after the alert can take it.

      <.alert color="warning" title="Trial ends Friday" closable>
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
  attr(:closable, :boolean, default: false, doc: "Show the dismiss button.")
  attr(:hide_close, :boolean, default: nil, doc: "Deprecated: use `closable`.")

  attr(:role, :string,
    default: nil,
    doc:
      "`alert` interrupts a screen reader, `status` waits. By default only `danger` interrupts."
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
    if assigns.hide_close != nil do
      Deprecated.once(
        :alert_hide_close,
        "alert/1: hide_close goes away in 1.0; use closable for hide_close={false}"
      )
    end

    assigns =
      assigns
      |> Shared.put_id(assigns.id, "alert")
      |> assign(:color, assigns.color || "neutral")
      |> assign(:closable, assigns.closable || assigns.hide_close == false || assigns.on_close)

    ~H"""
    <div
      id={@id}
      role={@role || if(@color == "danger", do: "alert", else: "status")}
      class={Class.merge(["lui-alert", @class])}
      data-color={@color}
      data-tone-slots={@tone_slots || nil}
      {@rest}
    >
      <div :if={!@hide_icon} class="lui-alert-icon">
        <%= if @icon != [] do %>
          {render_slot(@icon)}
        <% else %>
          <Icon.icon name={default_icon(@color)} />
        <% end %>
      </div>

      <div class="lui-alert-body">
        <strong :if={@title} class="lui-alert-title">{@title}</strong>
        <p :if={@subtitle} class="lui-alert-subtitle">{@subtitle}</p>
        {render_slot(@inner_block)}
      </div>

      <button
        :if={@closable}
        type="button"
        class="lui-alert-close"
        data-part="dismiss"
        aria-label={@dismiss_label || "Close"}
        phx-click={dismiss(@id, @on_close)}
      >
        <Icon.icon name="x-mark" />
      </button>
    </div>
    """
  end

  # The button goes away with the focus on it, so what comes next gets the focus.
  defp dismiss(id, on_close) do
    next = "##{id} + *"
    js = JS.focus(to: next) |> JS.focus_first(to: next)

    case on_close do
      %JS{} -> JS.concat(js, on_close)
      event when is_binary(event) -> JS.push(js, event)
      _ -> JS.hide(js, to: "##{id}")
    end
  end

  defp default_icon("success"), do: "check-circle"
  defp default_icon(color) when color in ["warning", "danger"], do: "exclamation-circle"
  defp default_icon(_), do: "information-circle"
end
