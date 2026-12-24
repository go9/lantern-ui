defmodule LanternUI.Components.Button do
  @moduledoc """
  `button/1` runs an action or follows a link. `button_group/1` joins buttons.

  Every color works with every variant. A color sets one CSS variable, `--lui-c`, and the
  variant takes its background, border and text from it.
  """

  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Components.Icon
  alias LanternUI.Components.Tooltip
  alias LanternUI.Shared

  @colors ~w(primary neutral danger warning success info)
  @variants ~w(solid soft surface outline dashed ghost link)
  @sizes ~w(xs sm md lg xl icon-xs icon-sm icon-md icon icon-lg icon-xl)

  @doc """
  Runs an action, or follows a link when it has `navigate`, `patch` or `href`.

      <.button variant="solid" phx-click="publish">Publish</.button>
      <.button variant="solid" color="danger" phx-click="delete">Delete</.button>
      <.button navigate="/orders">Orders</.button>

  In a form it submits, as in HTML. With `phx-click` it does not: its `type` is then `button`,
  unless you write another one.
  `phx-disable-with` locks it and changes its text while the server works:

      <.button variant="solid" phx-disable-with="Saving…">Save</.button>

  A button that saves can say so itself, with `saved`: a ring when it takes longer, then a check
  mark and "Saved" for two seconds. It needs no `phx-disable-with`. `settings_form/1` does this
  for you:

      <.button variant="solid" saved={@saved?}>Save</.button>

  It looks at `saved` each time the server has answered a press, so set it in both cases. When it
  is false the text is back at once, and the errors of the fields say what is wrong:

      def handle_event("save", %{"order" => params}, socket) do
        case Orders.update(socket.assigns.order, params) do
          {:ok, order} -> {:noreply, assign(socket, order: order, saved?: true)}
          {:error, changeset} -> {:noreply, assign(socket, form: to_form(changeset), saved?: false)}
        end
      end

  An icon alone says nothing to a screen reader, so give it a `label`:

      <.button size="icon" label="Filter" kbd="F" phx-click="filter">
        <.icon name="funnel" />
      </.button>

  `pressed` makes it a toggle, and a pressed bookmark icon is filled. `reveal` hides it until
  the row around it is hovered or focused:

      <.button size="icon-sm" variant="ghost" label="Pin" pressed={@pinned} reveal phx-click="pin">
        <.icon name="bookmark" />
      </.button>

  Say why a button is off with `disabled_reason`. It shows on hover and on focus, and a screen
  reader reads it. A phone has neither, so put a reason people cannot do without in the page:

      <.button disabled={!@owner?} disabled_reason="Only owners can publish." phx-click="publish">
        Publish
      </.button>

  `variant="link"` is text in a sentence or at the end of a line, without a box around it:

      <.button variant="link" size="xs" phx-click="retry">Try again</.button>
      <.button variant="link" color="neutral" size="xs" href="https://hex.pm" target="_blank">
        Hex <.icon name="arrow-up-right" />
      </.button>

  The text stays on one line. Put text of unknown length in a `span`, and it ends in "…" when
  there is no room:

      <.button navigate="/customer"><.icon name="inbox" /> <span>{@customer.name}</span></.button>
  """
  attr(:color, :string,
    default: "primary",
    values: @colors,
    doc: "What the action means. `primary` has neutral text unless the variant is solid or soft."
  )

  attr(:variant, :string,
    default: "outline",
    values: @variants,
    doc: "How loud it is. Use one `solid` button per view."
  )

  attr(:size, :string,
    default: "md",
    values: @sizes,
    doc:
      "Height: `xs` 24px, `sm` 28px, `md` 32px, `lg` 36px, `xl` 40px, like the inputs. " <>
        "The `icon-*` sizes are square, and `icon` is `icon-md`."
  )

  attr(:label, :string,
    default: nil,
    doc: "Accessible name (`aria-label`). On the `icon-*` sizes it is also the tooltip."
  )

  attr(:kbd, :string,
    default: nil,
    doc:
      "Shortcut shown after the text, or in the tooltip. It does not bind the key: `shortcut` does."
  )

  attr(:disabled, :boolean,
    default: false,
    doc:
      "Dims it and blocks clicks. A disabled link loses its target and events and leaves the tab order."
  )

  attr(:disabled_reason, :string,
    default: nil,
    doc: "Why it is `disabled`, as a tooltip. The button then stays in the tab order."
  )

  attr(:saved, :boolean,
    default: nil,
    doc:
      "Whether the last press was saved. Then it says so, and stays in the tab order while `disabled`. " <>
        "Links and buttons that are only an icon ignore it."
  )

  attr(:pressed, :boolean,
    default: nil,
    doc: "State of a toggle (`aria-pressed`). Leave it out otherwise. Links ignore it."
  )

  attr(:count, :integer,
    default: nil,
    doc:
      "A number at the corner of an icon, or after the text, such as unread messages. " <>
        "Nothing at 0, `99+` above 99."
  )

  attr(:reveal, :boolean,
    default: false,
    doc:
      "Show it only while its parent is hovered or focused. Always visible on touch and when pressed."
  )

  attr(:navigate, :string, default: nil, doc: "Go to another LiveView.")
  attr(:patch, :string, default: nil, doc: "Change the URL of this LiveView.")
  attr(:href, :string, default: nil, doc: "Load a page, here or on another site.")
  attr(:class, :any, default: nil, doc: "Extra classes.")

  attr(:rest, :global,
    include: ~w(type form formaction formnovalidate name value popovertarget popovertargetaction
         command commandfor method replace download target rel),
    doc:
      "HTML and `phx-*` attributes for the button or link. `type` is `submit`, as in HTML, and " <>
        "`button` with `phx-click`. The one you write always wins."
  )

  slot(:inner_block, required: true, doc: "Text, an icon or both.")

  def button(assigns) do
    icon? = match?("icon" <> _, assigns.size)
    reason = if assigns.disabled, do: assigns.disabled_reason

    link? = !!(assigns.navigate || assigns.patch || assigns.href)
    answers? = is_boolean(assigns.saved) && !link? && !icon?

    assigns =
      assigns
      |> update(:rest, &if(link?, do: &1, else: put_type(&1)))
      |> assign(:class, Class.merge(["lui-btn", assigns.reveal && "lui-reveal", assigns.class]))
      |> assign(:link?, link?)
      |> assign(:count, count(assigns.count))
      |> assign(:label, assigns.label || assigns.rest[:"aria-label"])
      |> assign(:reason, reason)
      |> assign(:tip_label, icon? && assigns.label)
      # One that answers is always inside its tooltip. Else it is a new button when it goes off.
      |> assign(
        :tip?,
        !!((icon? && assigns.label) || reason || (answers? && assigns.disabled_reason))
      )
      |> then(&assign(&1, :submit?, Map.get(&1.rest, :type, "submit") == "submit"))
      |> assign(:form, assigns.rest[:form])
      |> assign(:off, !!(reason || (answers? && assigns.disabled)))
      |> then(&if(&1.off, do: update(&1, :rest, fn rest -> Shared.inert(rest) end), else: &1))
      |> put_answer(answers?)
      |> assign(:inline_kbd, !icon? && assigns.kbd)

    ~H"""
    <Tooltip.tooltip :if={@tip?} placement="bottom" class="lui-icon-btn-tip">
      <:content>
        <span :if={@tip_label}>{@tip_label}{@reason && ":"}</span>
        <kbd :if={@tip_label && @kbd} class="lui-icon-btn-kbd">{@kbd}</kbd>
        <span :if={@reason}>{@reason}</span>
      </:content>
      {control(assigns)}
    </Tooltip.tooltip>
    {if !@tip?, do: control(assigns)}
    """
  end

  # A button that does something of its own, such as Cancel, does not send the form around it too.
  defp put_type(%{"phx-click": click} = rest) when click not in [nil, false],
    do: Map.put(rest, :type, rest[:type] || "button")

  defp put_type(rest), do: rest

  defp put_answer(assigns, false), do: assign(assigns, :answer_id, nil)

  defp put_answer(assigns, true) do
    # `phx-disable-with` would write its text over the check mark.
    {id, rest} = assigns.rest |> Map.delete(:"phx-disable-with") |> Map.pop(:id)
    assigns |> Map.put(:rest, rest) |> Shared.put_id(:answer_id, id, "save")
  end

  defp count(n) when is_integer(n) and n > 0, do: if(n > 99, do: "99+", else: "#{n}")
  defp count(_), do: nil

  defp control(assigns) do
    assigns =
      update(assigns, :label, &if(&1 && assigns.count, do: "#{&1}, #{assigns.count}", else: &1))

    ~H"""
    <button
      :if={!@link?}
      id={@answer_id}
      phx-hook={@answer_id && "LanternSave"}
      data-saved={@answer_id && to_string(@saved)}
      class={@class}
      data-variant={@variant}
      data-color={@color}
      data-size={@size}
      disabled={@disabled && !@off}
      type={@off && "button"}
      data-disabled={@off}
      aria-disabled={@off && "true"}
      aria-pressed={if is_boolean(@pressed), do: to_string(@pressed)}
      aria-label={@label}
      {Map.delete(@rest, :"aria-label")}
    >
      {content(assigns)}
    </button>
    <%!-- The form's first submit button is off then: so Enter in a field does not submit either.
    After the button, or LiveView would move that and it would lose the focus. --%>
    <button :if={@off && @submit? && !@link?} type="submit" form={@form} disabled hidden></button>
    <%!-- Beside the button, whose content is one name to a screen reader. --%>
    <span
      :if={@answer_id}
      id={"#{@answer_id}-status"}
      class="lui-sr-only"
      role="status"
      phx-update="ignore"
    ></span>
    <.link
      :if={@link? && !@disabled}
      class={@class}
      data-variant={@variant}
      data-color={@color}
      data-size={@size}
      navigate={@navigate}
      patch={@patch}
      href={@href}
      aria-label={@label}
      {Map.delete(@rest, :"aria-label")}
    >
      {content(assigns)}
    </.link>
    <%!-- No href and no events: nothing to follow, to tab to or to click from a script. --%>
    <a
      :if={@link? && @disabled}
      class={@class}
      data-variant={@variant}
      data-color={@color}
      data-size={@size}
      data-disabled
      role="link"
      aria-disabled="true"
      tabindex={@reason && "0"}
      aria-label={@label}
      {Map.reject(@rest, fn {name, _} -> String.starts_with?(to_string(name), ~w(phx- on aria-label)) end)}
    >
      {content(assigns)}
    </a>
    """
  end

  defp content(assigns) do
    ~H"""
    {if !@answer_id, do: render_slot(@inner_block)}
    <span :if={@answer_id} class="lui-btn-answer">
      <span>{render_slot(@inner_block)}</span>
      <span class="lui-loading-ring" aria-hidden="true"></span>
      <span aria-hidden="true"><Icon.icon name="check" />{Shared.translate("Saved")}</span>
    </span>
    <kbd :if={@inline_kbd} class="lui-icon-btn-kbd" aria-hidden="true">{@inline_kbd}</kbd>
    <span :if={@count} class="lui-btn-count">{@count}</span>
    """
  end

  @doc """
  Joins buttons that belong together. Name the group with `aria-label`.

      <.button_group aria-label="History">
        <.button phx-click="undo">Undo</.button>
        <.button phx-click="redo">Redo</.button>
      </.button_group>

  An icon button, a `dropdown` or a `popover` joins too, which makes a split button:

      <.button_group aria-label="Publish">
        <.button variant="solid" phx-click="publish">Publish</.button>
        <.button variant="solid" size="icon" label="Schedule" phx-click="schedule">
          <.icon name="clock" />
        </.button>
      </.button_group>
  """
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes, `aria-label` first of all.")
  slot(:inner_block, required: true, doc: "The buttons.")

  def button_group(assigns) do
    ~H"""
    <div class={Class.merge(["lui-btn-group", @class])} role="group" {@rest}>
      {render_slot(@inner_block)}
    </div>
    """
  end
end
