defmodule LanternUI.Components.Card do
  @moduledoc """
  `card/1` is a titled box for related content, and `card_grid/1` lays cards out in rows.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Components.Icon

  @doc """
  A box with an optional head and foot.

      <.card title="Participants" description="Everyone on this project.">
        <:actions><.button size="sm">Invite</.button></:actions>
        Four people can edit.
        <:footer>Three of four have joined.</:footer>
      </.card>

  Without a title, description, `header` or `actions` it is a plain padded box. Use `flush` for
  a table or a list that draws its own edges.
  """
  attr(:title, :string, default: nil, doc: "Heading, an `h2`.")
  attr(:description, :string, default: nil, doc: "A line under the heading.")

  attr(:icon, :string,
    default: nil,
    doc: "Icon before the heading: a Lantern icon name, or a `hero-*` class from your app."
  )

  attr(:flush, :boolean, default: false, doc: "No padding around the body.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")

  slot(:header, doc: "Your own heading, instead of `title`, `description` and `icon`.")
  slot(:actions, doc: "Controls at the end of the head.")
  slot(:inner_block, required: true, doc: "The body.")
  slot(:footer, doc: "A quiet strip under a line.")

  def card(assigns) do
    assigns =
      assign(
        assigns,
        :head?,
        assigns.header != [] || assigns.title || assigns.description || assigns.actions != []
      )

    ~H"""
    <section class={Class.merge(["lui-card", @class])} {@rest}>
      <div :if={@head?} class="lui-card-head">
        <div class="lui-card-headtext">
          {render_slot(@header)}
          <h2 :if={@header == [] && @title} class="lui-card-title">
            <.card_icon :if={@icon} name={@icon} />
            {@title}
          </h2>
          <p :if={@header == [] && @description} class="lui-card-desc">{@description}</p>
        </div>
        <div :if={@actions != []} class="lui-card-actions">{render_slot(@actions)}</div>
      </div>
      <div class={["lui-card-body", @flush && "lui-card-body-flush"]}>
        {render_slot(@inner_block)}
      </div>
      <div :if={@footer != []} class="lui-card-foot">{render_slot(@footer)}</div>
    </section>
    """
  end

  @doc """
  Cards side by side. They share each row, so the last row has no holes.

      <.card_grid min="20rem">
        <.card :for={team <- @teams} title={team.name}>{team.size} members</.card>
      </.card_grid>
  """
  attr(:min, :string, default: "16rem", doc: "Width a card starts from before the row wraps.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")
  slot(:inner_block, required: true, doc: "The cards.")

  def card_grid(assigns) do
    ~H"""
    <div
      class={Class.merge(["lui-card-grid", @class])}
      style={"--lui-card-min: #{@min || "16rem"}"}
      {@rest}
    >
      {render_slot(@inner_block)}
    </div>
    """
  end

  attr(:name, :string, required: true)

  defp card_icon(%{name: "hero-" <> _} = assigns) do
    ~H"""
    <span class={["lui-card-icon", "lui-card-icon-mask", @name]} aria-hidden="true" />
    """
  end

  defp card_icon(assigns) do
    ~H"""
    <Icon.icon name={@name} class="lui-card-icon" />
    """
  end
end
