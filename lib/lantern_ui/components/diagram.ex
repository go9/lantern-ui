defmodule LanternUI.Components.Diagram do
  @moduledoc """
  `diagram/1` shows a diagram written as text, such as Mermaid, as a picture.

  Lantern does not draw it. Your app gives the function that does, and loads it only when a page
  has a diagram on it. Until it is drawn, without JavaScript, or when it cannot be drawn, people
  see the text as code.

  ## Give it a renderer

  The function gets the text and Lantern's colours, and gives back an SVG. Here with `mermaid`
  (`npm install mermaid --prefix assets`), loaded on the first diagram:

      // assets/js/app.js
      import LanternHooks, { setDiagramRenderer } from "../../deps/lantern_ui/priv/static/lantern_ui_hooks.js"

      setDiagramRenderer(async (source, { colors, dark, font, id }) => {
        const { default: mermaid } = await import("mermaid")
        mermaid.initialize({
          startOnLoad: false,
          securityLevel: "strict",
          htmlLabels: false,
          flowchart: { htmlLabels: false },
          theme: "base",
          darkMode: dark,
          fontFamily: font,
          themeVariables: {
            background: colors.surface,
            primaryColor: colors.accentSoft,
            primaryBorderColor: colors.accent,
            primaryTextColor: colors.fg,
            secondaryColor: colors.surface,
            tertiaryColor: colors.surface,
            lineColor: colors.fgMuted,
            textColor: colors.fg,
            actorBkg: colors.accentSoft,
            actorBorder: colors.accent,
            actorTextColor: colors.fg,
            signalColor: colors.fg,
            signalTextColor: colors.fg,
            noteBkgColor: colors.surface,
            noteBorderColor: colors.border,
            noteTextColor: colors.fg,
            labelBoxBkgColor: colors.accentSoft,
            labelBoxBorderColor: colors.accent,
            labelTextColor: colors.fg,
            loopTextColor: colors.fg,
            clusterBkg: colors.surface,
            clusterBorder: colors.border,
            edgeLabelBackground: colors.surface,
            rowOdd: colors.surface,
            rowEven: colors.accentSoft,
          },
        })
        const { svg } = await mermaid.render(id, source)
        return svg
      })

  Keep the `import("mermaid")` inside the function, so pages without a diagram do not load it.
  These variables cover flow, sequence, class, state and ER diagrams in light and dark; a
  variable left out takes a colour Mermaid works out, which can be light on a dark page.
  `colors` has `surface`, `fg`, `fgMuted`, `border`, `accent`, `accentSoft` and `accentFg` as
  `#rrggbb`, and `dark` is true on a dark surface. When the theme changes, Lantern calls the
  function again.

  ## What keeps it safe

  The SVG is shown as an `<img>` with a `blob:` address, never put into the page, so a script or
  a link inside it cannot run. A strict Content-Security-Policy needs `img-src blob:`. Labels
  with HTML (`htmlLabels`) do not show inside an image, so keep them off as above.

  Text over 10,000 characters is shown as code and not drawn. Lantern waits 10 seconds for
  the picture, then shows the code. That stops the wait, not the work: a renderer that runs on
  the page, as Mermaid does, holds the page until it is done.

  A web font of the page is not in the image, which uses a font of the system. Give the diagram
  a font that the system has, or the words may not fit their boxes.

  For code with colours, use `prose`. For data, use the charts.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Shared

  @max_length 10_000

  @doc """
  Shows `source` as a picture, in a box of the given `aspect_ratio` that is there before it is drawn.

      <.diagram label="How an order is paid" source={@post.diagram} />

  Here `@post.diagram` holds the text, for example `"flowchart LR\\n  Cart --> Checkout --> Paid"`.

  Choose the `aspect_ratio` near the shape of the drawing. The picture shrinks to fit the box,
  but not below three quarters of its size, so the words stay readable: on a phone a wide drawing
  scrolls sideways, and its edge fades where there is more. A chart from top to bottom
  (`flowchart TD`) needs a tall box:

      <.diagram aspect_ratio="3/4" label="Sign in" source={@sequence} />
  """
  attr(:source, :string, required: true, doc: "The diagram as text, for example Mermaid.")
  attr(:label, :string, required: true, doc: "What it shows, for people who cannot see it.")

  attr(:aspect_ratio, :string,
    default: "16/9",
    doc: "Width by height of the box, such as `\"4/3\"` or `\"1.5\"`. Anything else is `16/9`."
  )

  attr(:id, :string, default: nil, doc: "DOM id. Generated when left out.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML attributes.")

  def diagram(assigns) do
    assigns =
      assigns
      |> Shared.put_id(assigns.id, "diagram")
      |> assign(:source, assigns.source || "")
      |> assign(:aspect_ratio, aspect_ratio(assigns.aspect_ratio))

    assigns =
      assign(assigns, :hook, String.length(assigns.source) <= @max_length && "LanternDiagram")

    ~H"""
    <div
      id={@id}
      class={Class.merge(["lui-diagram", @class])}
      style={"--lui-diagram-aspect: #{@aspect_ratio}"}
      phx-hook={@hook}
      {@rest}
    >
      <div id={"#{@id}-picture"} data-part="picture" phx-update="ignore"></div>
      <div data-part="source">
        <span class="lui-sr-only">{@label}</span>
        <pre tabindex="0"><code>{@source}</code></pre>
      </div>
    </div>
    """
  end

  # "16:9" or "wide" would make the box 0 high, and a `;` would end the declaration.
  defp aspect_ratio(ratio) do
    parts = String.split(ratio || "", "/")
    positive? = &match?({n, ""} when n > 0, Float.parse(String.trim(&1)))
    if length(parts) <= 2 and Enum.all?(parts, positive?), do: ratio, else: "16/9"
  end
end
