defmodule LanternUI.Components.InfoTip do
  @moduledoc """
  `info_tip/1` is an "i" that opens a short explanation of what is beside it.

  It opens on a press, so it also works by touch and the text can hold a link. For a hint that
  repeats a name or a shortcut, use `tooltip`.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Components.Icon
  alias LanternUI.Components.Popover
  alias LanternUI.Shared

  @doc """
  Put it after a label, a title or the header of a column:

      Roles <.info_tip label="About roles">An owner can delete the project.</.info_tip>

  `setting`, `settings_section` and `page_section` have it built in, as `hint`.
  """
  attr(:label, :string,
    default: nil,
    doc: "Name for screen readers. Without it: `More information`."
  )

  attr(:id, :string, default: nil, doc: "DOM id. Generated when left out.")
  attr(:class, :any, default: nil, doc: "Extra classes on the button.")
  attr(:rest, :global, doc: "HTML attributes for the element around the button.")
  slot(:inner_block, required: true, doc: "The explanation: one to three sentences.")

  def info_tip(assigns) do
    ~H"""
    <Popover.popover id={@id} class="lui-info-tip-panel" container_class="lui-info-tip" {@rest}>
      <button
        type="button"
        class={Class.merge(["lui-info-tip-button", @class])}
        aria-label={@label || Shared.translate("More information")}
      >
        <Icon.icon name="information-circle" />
      </button>
      <:content>{render_slot(@inner_block)}</:content>
    </Popover.popover>
    """
  end
end
