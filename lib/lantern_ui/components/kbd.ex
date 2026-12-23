defmodule LanternUI.Components.Kbd do
  @moduledoc """
  `kbd/1` draws the keys of a keyboard shortcut.
  """

  use Phoenix.Component

  alias LanternUI.Class

  @symbols %{
    command: "⌘",
    cmd: "⌘",
    shift: "⇧",
    option: "⌥",
    alt: "⌥",
    control: "⌃",
    ctrl: "⌃",
    enter: "↵",
    return: "↵",
    escape: "Esc",
    esc: "Esc",
    tab: "⇥",
    backspace: "⌫",
    delete: "⌦",
    up: "↑",
    down: "↓",
    left: "←",
    right: "→",
    space: "␣"
  }

  # What a screen reader says for a glyph.
  @spoken %{
    "⌘" => "Command",
    "⇧" => "Shift",
    "⌥" => "Option",
    "⌃" => "Control",
    "↵" => "Enter",
    "⇥" => "Tab",
    "⌫" => "Backspace",
    "⌦" => "Delete",
    "↑" => "Up arrow",
    "↓" => "Down arrow",
    "←" => "Left arrow",
    "→" => "Right arrow",
    "␣" => "Space",
    "Esc" => "Escape"
  }

  @doc """
  One key, or one keycap for each key of a list.

      <.kbd>Esc</.kbd>
      <.kbd keys={[:command, "K"]} />

  An atom such as `:command`, `:shift` or `:enter` is drawn as its symbol and read by its name.
  It only shows the shortcut; binding it is up to you.
  """
  attr(:keys, :any,
    default: nil,
    doc: "A key or a list of keys, atoms or strings. Without it the content is shown."
  )

  attr(:size, :string, default: "md", values: ~w(xs sm md lg), doc: "18, 20, 22 or 28px high.")

  attr(:variant, :string,
    default: "outline",
    values: ~w(outline ghost),
    doc: "A keycap, or bare text for inside another control."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")
  slot(:inner_block, doc: "The key, instead of `keys`.")

  def kbd(%{keys: keys} = assigns) when is_list(keys) do
    ~H"""
    <span class={Class.merge(["lui-kbd-group", @class])} {@rest}>
      <kbd
        :for={key <- @keys}
        class="lui-kbd"
        data-size={@size || "md"}
        data-variant={@variant || "outline"}
      >
        <.key name={key} />
      </kbd>
    </span>
    """
  end

  def kbd(assigns) do
    ~H"""
    <kbd
      class={Class.merge(["lui-kbd", @class])}
      data-size={@size || "md"}
      data-variant={@variant || "outline"}
      {@rest}
    >
      <%= if @keys do %>
        <.key name={@keys} />
      <% else %>
        {render_slot(@inner_block)}
      <% end %>
    </kbd>
    """
  end

  defp key(assigns) do
    glyph = symbol(assigns.name)
    assigns = assign(assigns, glyph: glyph, spoken: @spoken[glyph])

    ~H"""
    <span aria-hidden={@spoken && "true"}>{@glyph}</span>
    <span :if={@spoken} class="lui-sr-only">{@spoken}</span>
    """
  end

  @doc """
  Resolves a symbolic key identifier (atom or binary) to its standard display glyph.

  ## Examples

      iex> LanternUI.Components.Kbd.symbol(:command)
      "⌘"
      iex> LanternUI.Components.Kbd.symbol(:shift)
      "⇧"
      iex> LanternUI.Components.Kbd.symbol("Esc")
      "Esc"
  """
  def symbol(key) when is_atom(key), do: Map.get(@symbols, key, Atom.to_string(key))
  def symbol(key) when is_binary(key), do: key
  def symbol(other), do: to_string(other)
end
