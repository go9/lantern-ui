defmodule LanternUI.Agent.AgentAvatar do
  @moduledoc """
  `agent_avatar/1` gives an agent a face: a glass marble grown from its name.
  """
  use Phoenix.Component

  import Bitwise

  alias LanternUI.Class
  alias LanternUI.Shared

  @doc ~S"""
  The same name always gives the same marble.

      <.agent_avatar id="ops" name="Scoop Ops" state="working" />

  To keep the marble when an agent gets another name, grow it from something that stays:

      <.agent_avatar id={"agent-#{@agent.id}"} name={@agent.name} seed={@agent.id} size="xl" />

  The balls inside drift, and swirl faster while it works. While it waits for a person it hops
  and has an orange dot. The browser draws it with WebGL. Without that it is a plain ball in
  the same color.
  """
  attr(:id, :string, default: nil, doc: "Element id. One is generated without it.")
  attr(:name, :string, required: true, doc: "The agent. Screen readers hear it with the state.")

  attr(:state, :string,
    default: "idle",
    values: ~w(idle working waiting),
    doc: "What it does. `waiting` means for a person."
  )

  attr(:seed, :string, default: nil, doc: "What the marble is grown from, if not from the name.")

  attr(:size, :string,
    default: "md",
    values: ~w(xs sm md lg xl),
    doc: "20, 28, 44, 64 or 104 pixels."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")

  def agent_avatar(assigns) do
    assigns = assigns |> Shared.put_id(assigns.id, "agent-avatar") |> marble()

    ~H"""
    <span
      id={@id}
      class={Class.merge(["lui-agent-avatar", @class])}
      role="img"
      aria-label={label(@state, @name)}
      data-state={@state || "idle"}
      data-size={@size || "md"}
      data-seed={@at}
      data-colors={@colors}
      style={@style}
      phx-hook="LanternAgentAvatar"
      {@rest}
    >
      <canvas id={"#{@id}-canvas"} phx-update="ignore"></canvas>
    </span>
    """
  end

  defp label("working", name), do: Shared.translate("%{name}, working", name: name)
  defp label("waiting", name), do: Shared.translate("%{name}, waiting", name: name)
  defp label(_state, name), do: name

  # Glass: hue, chroma and lightness. Balls: lightness, chroma and four hues.
  @marbles {
    {258, 0.2, 0.94, 0.72, 0.17, [268, 255, 285, 330]},
    {145, 0.15, 0.96, 0.82, 0.15, [145, 130, 35, 170]},
    {45, 0.17, 0.95, 0.78, 0.16, [45, 30, 75, 20]},
    {355, 0.17, 0.95, 0.74, 0.17, [355, 330, 15, 250]},
    {296, 0.17, 0.93, 0.7, 0.17, [295, 270, 330, 250]},
    {98, 0.16, 0.95, 0.86, 0.16, [98, 90, 75, 105]},
    {172, 0.12, 0.95, 0.8, 0.13, [172, 160, 200, 145]},
    {262, 0.012, 0.92, 0.22, 0.01, [262, 262, 262, 262]}
  }

  defp marble(assigns) do
    [pick, _, _, _, _, at] = rolls(assigns.seed || assigns.name || "")
    {h, c, l, ball_l, ball_c, hues} = elem(@marbles, trunc(pick * 8))
    colors = [rgb(l, c * 0.35, h) | Enum.map(hues, &rgb(ball_l, ball_c, &1))]

    assign(assigns,
      at: at * 100,
      colors: Enum.map_join(colors, " ", &Enum.join(&1, " ")),
      style:
        "--glass: oklch(#{min(0.99, l + 0.04)} #{c * 0.3} #{h}); --ball: oklch(#{ball_l} #{ball_c} #{hd(hues)})"
    )
  end

  # Six numbers from 0 to 1, the same for the same text: FNV-1a, then mulberry32.
  defp rolls(text) do
    text = text |> String.trim() |> String.downcase()

    text =
      :unicode.characters_to_binary("#{if text == "", do: "agent", else: text}·0", :utf8, :utf16)

    hash =
      for <<unit::16 <- text>>, reduce: 0x811C9DC5, do: (h -> times(bxor(h, unit), 0x01000193))

    for i <- 1..6 do
      a = hash + i * 0x6D2B79F5 &&& 0xFFFFFFFF
      t = times(bxor(a, a >>> 15), a ||| 1)
      t = bxor(t + times(bxor(t, t >>> 7), t ||| 61) &&& 0xFFFFFFFF, t)
      bxor(t, t >>> 14) / 0x100000000
    end
  end

  defp times(a, b), do: a * b &&& 0xFFFFFFFF

  # oklch as red, green and blue from 0 to 1, for the shader
  defp rgb(l, c, h) do
    a = c * :math.cos(h * :math.pi() / 180)
    b = c * :math.sin(h * :math.pi() / 180)
    x = (l + 0.3963377774 * a + 0.2158037573 * b) ** 3
    y = (l - 0.1055613458 * a - 0.0638541728 * b) ** 3
    z = (l - 0.0894841775 * a - 1.291485548 * b) ** 3

    for {i, j, k} <- [
          {4.0767416621, -3.3077115913, 0.2309699292},
          {-1.2684380046, 2.6097574011, -0.3413193965},
          {-0.0041960863, -0.7034186147, 1.707614701}
        ] do
      v = min(max(i * x + j * y + k * z, 0.0), 1.0)
      Float.round(if(v <= 0.0031308, do: 12.92 * v, else: 1.055 * v ** (1 / 2.4) - 0.055), 3)
    end
  end
end
