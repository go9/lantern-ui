defmodule LanternUI.Components.Shortcut do
  @moduledoc """
  One key that does something from anywhere on the page.

  The key does nothing while people type, hold Ctrl, Alt or Cmd, or have a dialog or menu open.
  A shortcut inside a dialog works only while that dialog is open and on top. `Enter` and `" "`
  stay with the button or link that has the focus.

  Show the key next to what it does, with `kbd/1`. People who speak to their computer can press
  keys by accident, so let them turn shortcuts off: `<.shortcut :if={@shortcuts} … />`.

  For moving through a list with J, K and Enter, put `data-lantern-list-nav="page"` on the list
  and `data-lantern-list-item` on each row.
  """
  use Phoenix.Component

  alias LanternUI.Shared

  @doc """
  A hidden button that the key presses, so `phx-click` takes everything it takes on a button:

      <.shortcut key="c" phx-click="compose" />
      <.shortcut key="/" phx-click={JS.focus(to: "#search")} />

  `JS.dispatch/2` can press a button that is there already:

      <.shortcut key="e" phx-click={JS.dispatch("click", to: "#archive")} />
  """
  attr(:key, :string,
    required: true,
    doc: ~s(The key: `"c"`, `"?"`, `"ArrowLeft"`. A capital letter means with Shift.)
  )

  attr(:id, :string, default: nil, doc: "DOM id. Generated when left out.")
  attr(:class, :any, default: nil, doc: "Extra classes. Nobody sees it.")
  attr(:rest, :global, doc: "`phx-click`, `phx-value-*` and `phx-target`, as on a button.")

  def shortcut(assigns) do
    assigns = Shared.put_id(assigns, assigns.id, "shortcut")

    ~H"""
    <button
      id={@id}
      type="button"
      class={@class}
      hidden
      phx-hook="LanternShortcut"
      data-key={@key}
      {@rest}
    ></button>
    """
  end
end
