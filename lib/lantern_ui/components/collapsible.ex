defmodule LanternUI.Components.Collapsible do
  @moduledoc """
  `collapsible/1` is one section that opens and closes.

  For several under each other, where opening one can close the others, use `accordion`. Both
  look the same.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias Phoenix.LiveView.JS

  @doc """
  A line that shows or hides what is below it.

      <.collapsible>
        <:header>Advanced</:header>
        <.input name="timeout" label="Timeout in seconds" value="30" />
      </.collapsible>

  It is a `<details>` element, so it works without JavaScript and the browser finds text in a
  closed one. A patch leaves it the way people left it. With `remember` it is also that way on
  their next visit:

      <.collapsible open remember="order-history">
        <:header>History <.badge size="sm">12</.badge></:header>
        Paid, packed and shipped.
      </.collapsible>
  """
  attr(:open, :boolean,
    default: false,
    doc: "Start open. After that it belongs to the reader, and a change here does nothing."
  )

  attr(:remember, :string,
    default: nil,
    doc: "Name under which the browser remembers whether it is open. Same name, same state."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML attributes for the `<details>`.")
  slot(:header, required: true, doc: "The line that is always there.")
  slot(:inner_block, required: true, doc: "What it shows or hides.")

  def collapsible(assigns) do
    ~H"""
    <details
      class={Class.merge(["lui-accordion", @class])}
      open={@open}
      phx-mounted={JS.ignore_attributes("open")}
      data-lantern-persist={@remember}
      {@rest}
    >
      <summary class="lui-accordion-trigger">
        <span class="lui-accordion-title">{render_slot(@header)}</span>
        <svg class="lui-accordion-icon" viewBox="0 0 20 20" fill="none" aria-hidden="true">
          <path
            d="M6 8l4 4 4-4"
            stroke="currentColor"
            stroke-width="1.5"
            stroke-linecap="round"
            stroke-linejoin="round"
          />
        </svg>
      </summary>
      <div class="lui-accordion-body">{render_slot(@inner_block)}</div>
    </details>
    """
  end
end
