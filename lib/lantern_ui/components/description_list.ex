defmodule LanternUI.Components.DescriptionList do
  @moduledoc """
  `description_list/1` lays out the labels and values of one record, as a `<dl>`.
  """
  use Phoenix.Component

  alias LanternUI.Class

  @doc """
  Pairs side by side, one column on a narrow screen.

      <.description_list>
        <:item label="Created">4 January 2026</:item>
        <:item label="Owner">Ada Lovelace</:item>
        <:item label="Notes" wide>Renews every year.</:item>
      </.description_list>

  `inline` puts each label beside its value. `dense` is the two-column list for a side panel.

      <.description_list layout="dense">
        <:item label="Status">{@status}</:item>
      </.description_list>
  """
  attr(:columns, :integer,
    default: 2,
    values: [1, 2, 3],
    doc: "Pairs per row on a wide screen. `dense` ignores it."
  )

  attr(:layout, :string,
    default: "stacked",
    values: ~w(stacked inline dense),
    doc: "Label above the value, beside it, or the side-panel list."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")

  slot :item, required: true, doc: "One pair. Its content is the value." do
    attr(:label, :string, required: true, doc: "What the value is.")
    attr(:wide, :boolean, doc: "Take a whole row, for long text.")
    attr(:class, :any, doc: "Extra classes on the pair.")
  end

  def description_list(assigns) do
    dense? = assigns.layout == "dense"
    assigns = assign(assigns, :dense?, dense?)

    ~H"""
    <dl
      class={
        Class.merge([
          "lui-dl",
          "lui-dl-#{@layout || "stacked"}",
          !@dense? && @columns && "lui-dl-cols-#{@columns}",
          @dense? && "lui-inspector-list",
          @class
        ])
      }
      {@rest}
    >
      <div
        :for={item <- @item}
        class={
          Class.merge([
            "lui-dl-row",
            @dense? && "lui-property-row",
            item[:wide] && "lui-dl-wide",
            item[:class]
          ])
        }
      >
        <dt class={Class.merge(["lui-dl-label", @dense? && "lui-property-label"])}>
          {item[:label]}
        </dt>
        <dd class={Class.merge(["lui-dl-value", @dense? && "lui-property-value"])}>
          {render_slot(item)}
        </dd>
      </div>
    </dl>
    """
  end
end
