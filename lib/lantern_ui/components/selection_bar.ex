defmodule LanternUI.Components.SelectionBar do
  @moduledoc """
  `selection_bar/1` is the bar with what people can do with the things that they picked.
  `data_table` has its own, from its `:bulk_action` slots.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Components.Button
  alias LanternUI.Shared

  @doc """
  Put it after the list, or before it with `position="top"`. It stays in view while the list
  scrolls.

      <.selection_bar count={length(@picked)} on_clear="clear" on_all="pick_all">
        <.button size="sm" phx-click="archive">Archive</.button>
        <.button size="sm" phx-click="delete" color="danger">Delete</.button>
      </.selection_bar>

  Its buttons are off while nothing is picked. To show it only then, write
  `:if={@picked != []}`. When something failed, say so with an `alert` next to it.
  """
  attr(:count, :integer, required: true, doc: "How many are picked.")
  attr(:on_clear, :any, default: nil, doc: "Event or `JS` command that picks nothing.")
  attr(:on_all, :any, default: nil, doc: "Event or `JS` command that picks everything.")

  attr(:position, :string,
    default: "bottom",
    values: ~w(bottom top),
    doc: "The end of the window where it stays."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML attributes. `phx-target` is where `on_clear` and `on_all` go.")
  slot(:inner_block, required: true, doc: "The buttons.")

  def selection_bar(assigns) do
    ~H"""
    <div
      class={Class.merge(["lui-selection-bar", @class])}
      data-position={@position || "bottom"}
      role="group"
      aria-label={Shared.translate("Selection")}
      {@rest}
    >
      <span role="status">{Shared.translate("%{count} selected", count: @count)}</span>
      <Button.button
        :if={@on_all}
        size="sm"
        variant="ghost"
        phx-click={@on_all}
        phx-target={@rest[:"phx-target"]}
      >
        {Shared.translate("Select all")}
      </Button.button>
      <fieldset disabled={@count == 0}>
        {render_slot(@inner_block)}
        <Button.button
          :if={@on_clear}
          size="sm"
          variant="ghost"
          phx-click={@on_clear}
          phx-target={@rest[:"phx-target"]}
        >
          {Shared.translate("Clear")}
        </Button.button>
      </fieldset>
    </div>
    """
  end
end
