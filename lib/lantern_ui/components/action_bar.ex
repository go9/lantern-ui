defmodule LanternUI.Components.ActionBar do
  @moduledoc """
  The buttons of a page. `page_shell/1` has them built in, as its `actions`; `action_bar/1` is
  the same bar for a page without it.
  """
  use Phoenix.Component

  alias LanternUI.{Class, Shared}
  alias LanternUI.Components.Alert
  alias LanternUI.Components.Button
  alias LanternUI.Components.Dropdown
  alias LanternUI.Components.Icon
  alias LanternUI.Components.Menu
  alias Phoenix.LiveView.JS

  @doc """
  The most important actions as buttons, and all of them in a "…" menu.

      <.action_bar
        id="order-actions"
        actions={[
          %{id: "ship", label: "Ship", icon: "truck", priority: 2, "phx-click": "ship"},
          %{id: "edit", label: "Edit", priority: 1, navigate: "/orders/1/edit"},
          %{id: "refund", label: "Refund", enabled: false, disabled_reason: "Not paid yet"},
          %{id: "delete", label: "Delete", destructive: true, "phx-click": "delete"}
        ]}
      />

  A bar of 1100 pixels has room for three buttons, one of 740 for two, a smaller one for one. Those
  with the highest `priority` get the room.

  An action is a map with an `id` of its own and a `label`, and one of `navigate`, `patch`,
  `href` or `:"phx-click"`. It can also have:

    * `icon`, a name for `icon/1`
    * `priority`, a number; without it 0
    * `enabled: false`, with a `disabled_reason` that the menu shows
    * `promotable: false`, to keep it in the menu
    * `destructive: true`, for red, at the end of the menu
    * `:"phx-target"`, `:"phx-value-…"` and `:"data-confirm"`

  A `notice` is a line of news next to the buttons:

      <.action_bar
        id="order-notice"
        notice={%{id: "late", color: "warning", title: "Late", body: "Due yesterday."}}
        on_dismiss="dismiss"
      />

  Closing it sends `on_dismiss` with `%{"id" => "late"}`, and the browser remembers it.
  """
  attr(:id, :string, required: true, doc: "Element id. The parts get theirs from it.")
  attr(:actions, :list, default: [], doc: "The actions, as maps. See above.")
  attr(:notice, :map, default: nil, doc: "A map with `id`, `color`, `title` and `body`.")
  attr(:dismissed, :boolean, default: false, doc: "Hides the notice.")

  attr(:on_dismiss, :string,
    default: nil,
    doc: "Event sent with `%{\"id\" => id}` when a person closes the notice."
  )

  attr(:more_actions_label, :string,
    default: nil,
    doc: "Name of the menu button. Without it: `More actions`."
  )

  attr(:dismiss_label, :string,
    default: nil,
    doc: "Name of the button that closes the notice. Without it: `Dismiss notice`."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")

  def action_bar(assigns) do
    {actions, menu_actions} = prepare_actions(assigns.actions)
    notice = normalize_notice(assigns.notice)

    assigns =
      assigns
      |> assign(:inline_actions, actions)
      |> assign(:menu_actions, menu_actions)
      |> assign(:notice_data, notice)
      |> assign(:notice_accessible_label, notice && notice.accessible_label)
      |> assign(:dismiss_command, dismiss_command(assigns.on_dismiss, notice))
      |> assign(:menu_id, "#{assigns.id}-menu")

    ~H"""
    <div
      id={@id}
      class={Class.merge(["lui-action-bar", @class])}
      phx-hook="LanternActionBar"
      data-action-bar
      data-dismissal-event={@on_dismiss}
      {@rest}
    >
      <Alert.alert
        :if={@notice_data}
        id={"#{@id}-notice"}
        class="lui-action-bar-notice"
        color={@notice_data.color}
        tone_slots
        role={if @notice_data.color == "danger" and not @dismissed, do: "alert", else: "status"}
        title={@notice_data.title}
        subtitle={@notice_data.body}
        closable
        dismiss_label={@dismiss_label || Shared.translate("Dismiss notice")}
        on_close={@dismiss_command}
        hidden={@dismissed}
        data-action-bar-notice
        data-dismissal-key={"#{@id}:#{@notice_data.id}"}
        data-notice-id={@notice_data.id}
        data-server-dismissed={to_string(@dismissed)}
        aria-label={@notice_accessible_label}
      />

      <div :if={@inline_actions != []} class="lui-action-bar-actions">
        <div class="lui-action-bar-inline" data-part="inline-actions">
          <span
            :for={action <- @inline_actions}
            class="lui-action-bar-action"
            data-action-id={action.id}
            data-promoted-index={action.promoted_index}
            data-has-icon={action.icon && "true"}
          >
            <Button.button
              id={"#{@id}-#{action.dom_id}-inline"}
              size="sm"
              variant="outline"
              color={if(action.destructive, do: "danger", else: "primary")}
              label={action.label}
              disabled={!action.enabled}
              navigate={action.navigate}
              patch={action.patch}
              href={action.href}
              {action.rest_attrs}
            >
              <Icon.icon :if={action.icon} name={action.icon} />
              <span class="lui-action-bar-label">{action.label}</span>
            </Button.button>
          </span>
        </div>

        <div class="lui-action-bar-menu">
          <Dropdown.dropdown id={@menu_id} placement="bottom-end">
            <:toggle>
              <Button.button
                size="icon-sm"
                class="lui-action-bar-more-trigger"
                aria-label={@more_actions_label || Shared.translate("More actions")}
              >
                <Icon.icon name="ellipsis-horizontal" />
              </Button.button>
            </:toggle>
            <Menu.menu_item
              :for={action <- @menu_actions}
              id={"#{@id}-#{action.dom_id}-menu"}
              disabled={!action.enabled}
              navigate={action.navigate}
              patch={action.patch}
              href={action.href}
              {action.rest_attrs}
              data-action-id={action.id}
              color={if(action.destructive, do: "danger", else: "neutral")}
            >
              <span class="lui-action-bar-menu-item">
                <Icon.icon :if={action.icon} name={action.icon} />
                <span class="lui-action-bar-menu-copy">
                  <span>{action.label}</span>
                  <small :if={!action.enabled && action.disabled_reason}>
                    {action.disabled_reason}
                  </small>
                </span>
              </span>
            </Menu.menu_item>
          </Dropdown.dropdown>
        </div>
      </div>
    </div>
    """
  end

  defp prepare_actions(actions) do
    normalized =
      actions
      |> Enum.with_index()
      |> Enum.map(fn {action, index} -> normalize_action(action, index) end)

    ensure_unique_action_ids!(normalized)

    promoted_indices =
      normalized
      |> Enum.filter(&(&1.enabled and &1.promotable))
      |> Enum.sort_by(fn action -> {-action.priority, action.source_index} end)
      |> Enum.with_index(1)
      |> Map.new(fn {action, promoted_index} -> {action.source_index, promoted_index} end)

    inline_actions =
      normalized
      |> Enum.map(fn action ->
        Map.put(action, :promoted_index, Map.get(promoted_indices, action.source_index, 0))
      end)
      |> Enum.sort_by(fn action ->
        if action.promoted_index > 0 do
          {0, action.promoted_index}
        else
          {1, action.source_index}
        end
      end)

    menu_actions =
      normalized
      |> Enum.sort_by(fn action -> {action.destructive, action.source_index} end)

    {inline_actions, menu_actions}
  end

  defp ensure_unique_action_ids!(actions) do
    case Enum.find(Enum.frequencies_by(actions, & &1.id), fn {_id, count} -> count > 1 end) do
      {id, _count} ->
        raise ArgumentError,
              "action ids must be unique within an action bar; duplicate id: #{inspect(id)}"

      nil ->
        :ok
    end
  end

  defp normalize_action(action, index) do
    id =
      case value(action, :id) do
        nil -> "action-#{index + 1}"
        "" -> "action-#{index + 1}"
        id -> to_string(id)
      end

    priority = value(action, :priority, 0)
    priority = if is_number(priority), do: priority, else: 0
    enabled = value(action, :enabled, true) != false and value(action, :disabled, false) != true
    promotable = value(action, :promotable, true) != false

    %{
      id: id,
      dom_id: "action-#{Base.url_encode64(id, padding: false)}",
      label: to_string(value(action, :label, "")),
      icon: value(action, :icon),
      priority: priority,
      enabled: enabled,
      disabled_reason: value(action, :disabled_reason),
      promotable: promotable,
      destructive: value(action, :destructive, false) == true,
      rest_attrs: action_rest_attrs(action, id),
      navigate: value(action, :navigate),
      patch: value(action, :patch),
      href: value(action, :href),
      source_index: index,
      promoted_index: 0
    }
  end

  defp action_rest_attrs(action, id) do
    base = %{
      "phx-value-id" => id,
      "phx-click" => value(action, :"phx-click"),
      "phx-target" => value(action, :"phx-target"),
      "data-confirm" => value(action, :"data-confirm")
    }

    action
    |> Enum.reduce(base, fn {key, value}, attrs ->
      key = to_string(key)
      if String.starts_with?(key, "phx-value-"), do: Map.put(attrs, key, value), else: attrs
    end)
  end

  defp normalize_notice(nil), do: nil

  defp normalize_notice(notice) when is_map(notice) do
    color = value(notice, :color) || value(notice, :tone)
    color = if color in ~w(info success warning danger promo), do: color, else: "neutral"
    title = to_string(value(notice, :title, ""))
    body = to_string(value(notice, :body, ""))

    %{
      id: to_string(value(notice, :id, "notice")),
      color: color,
      title: if(title == "", do: body, else: title),
      body: body,
      accessible_label: Enum.reject([title, body], &(&1 == "")) |> Enum.join(". ")
    }
  end

  defp normalize_notice(_), do: nil

  defp dismiss_command(event, %{id: id}) when is_binary(event) and event != "" do
    JS.push(event, value: %{"id" => id})
  end

  defp dismiss_command(_, _), do: nil

  defp value(map, key, default \\ nil)

  defp value(map, key, default) when is_map(map) do
    case Map.get(map, key) do
      nil ->
        case Map.get(map, Atom.to_string(key)) do
          nil -> default
          value -> value
        end

      value ->
        value
    end
  end

  defp value(_value, _key, default), do: default
end
