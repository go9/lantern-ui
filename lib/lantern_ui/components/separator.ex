defmodule LanternUI.Components.Separator do
  @moduledoc """
  `separator/1` is a rule between two things, across or upright.
  """
  use Phoenix.Component

  alias LanternUI.Class

  @doc """
  A line between two parts of a page. With `text` it is a line, the word, a line.

      <.separator />
      <.separator text="or" />

  `vertical` stands it between things on one row. It takes the row's height.

      <.separator vertical />
  """
  attr(:text, :string,
    default: nil,
    doc: "A word in the middle of the line. Ignored when `vertical`."
  )

  attr(:vertical, :boolean, default: false, doc: "Stand it upright.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")

  def separator(assigns) do
    # A separator's children are not read out, so a labelled line carries no role.
    assigns = assign(assigns, :label, !assigns.vertical && assigns.text)

    ~H"""
    <div
      class={Class.merge(["lui-separator", @class])}
      data-vertical={@vertical || nil}
      role={!@label && "separator"}
      aria-orientation={@vertical && "vertical"}
      {@rest}
    >
      <span :if={@label} class="lui-separator-text">{@label}</span>
    </div>
    """
  end
end
