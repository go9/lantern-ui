defmodule LanternUI.Components.Settings do
  @moduledoc """
  The blocks of a settings page: `settings_page/1`, `settings_section/1` (a title and
  its fields), `settings_form/1` (a section that saves on its own), `setting/1` (one row that
  saves at once) and `danger_zone/1` with `danger_zone_item/1`.

  Render the page inside `page_shell/1`, which owns the `h1`; the page's own heading
  is an `h2`. Sections are divided by a line, not boxed. Give each form one Save,
  never a Save beside a single field.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Components.Form
  alias LanternUI.Components.Icon
  alias LanternUI.Shared

  @doc """
  The page: a heading, then sections one under another.

      <.settings_page title="Account" subtitle="Your profile and preferences.">
        <:tabs>
          <.tabs_list active_tab={@tab} aria-label="Settings">
            <:tab name="general" patch={~p"/settings"}>General</:tab>
            <:tab name="billing" patch={~p"/settings?tab=billing"}>Billing</:tab>
          </.tabs_list>
        </:tabs>
        <.settings_section title="Address">acme.example.com</.settings_section>
      </.settings_page>

  For large, separate areas, `:nav` lists them beside the sections:

      <.settings_page layout="stacked" title="Settings">
        <:nav patch={~p"/settings"} active>General</:nav>
        <:nav patch={~p"/settings/members"}>Members</:nav>
        <.settings_section title="Address">acme.example.com</.settings_section>
      </.settings_page>
  """
  attr(:title, :string, required: true, doc: "Page heading.")
  attr(:subtitle, :string, default: nil, doc: "One supporting line under the title.")

  attr(:layout, :string,
    default: "split",
    values: ~w(split stacked),
    doc:
      "`\"split\"` puts each section's title beside its fields; `\"stacked\"` puts it above, " <>
        "left-aligned at the form width."
  )

  attr(:panel, :string,
    default: "narrow",
    values: ~w(narrow full),
    doc:
      "`\"narrow\"` (default) caps the stacked panel at the form measure; `\"full\"` lets a list or table fill the width beside `:nav`."
  )

  attr(:class, :any, default: nil, doc: "Extra classes merged onto the root element.")
  attr(:rest, :global, doc: "Arbitrary HTML/`phx-*` attributes passed through.")
  slot(:actions, doc: "Right-side page actions (rarely needed: sections own their Save).")

  slot(:tabs,
    doc: "A `tabs_list` for related settings groups (patch tabs keep state in the URL)."
  )

  slot :nav,
    doc:
      "Section links for genuinely separate, large areas (`layout=\"stacked\"`): a vertical list beside the panel." do
    attr(:patch, :string, doc: "LiveView patch path of the area.")
    attr(:navigate, :string, doc: "LiveView navigate path of the area.")
    attr(:href, :string, doc: "Address of the area, for a full page load.")
    attr(:active, :boolean, doc: "Marks the area being shown.")
    attr(:id, :string, doc: "Element id of the link.")
  end

  attr(:nav_label, :string,
    default: nil,
    doc: "Accessible name for `:nav`. Without it: `Settings sections`."
  )

  slot(:inner_block, required: true, doc: "settings_section / danger_zone children.")

  def settings_page(assigns) do
    ~H"""
    <div
      class={Class.merge(["lui-settings-page", @class])}
      data-layout={@layout || "split"}
      data-panel={@panel || "narrow"}
      data-has-nav={@nav != [] && "true"}
      {@rest}
    >
      <header class="lui-settings-page-header">
        <div class="lui-settings-page-text">
          <h2 class="lui-settings-page-title">{@title}</h2>
          <p :if={@subtitle} class="lui-settings-page-subtitle">{@subtitle}</p>
        </div>
        <div :if={@actions != []} class="lui-settings-page-actions">{render_slot(@actions)}</div>
      </header>
      <div :if={@tabs != []} class="lui-settings-page-tabs">{render_slot(@tabs)}</div>
      <div class="lui-settings-page-body">
        <nav
          :if={@nav != []}
          class="lui-settings-nav"
          aria-label={@nav_label || Shared.translate("Settings sections")}
        >
          <%= for item <- @nav do %>
            <.link
              :if={item[:patch] || item[:navigate] || item[:href]}
              id={item[:id]}
              patch={item[:patch]}
              navigate={item[:navigate]}
              href={item[:href]}
              aria-current={item[:active] && "page"}
              class="lui-settings-nav-item"
            >
              {render_slot(item)}
            </.link>
            <span
              :if={!(item[:patch] || item[:navigate] || item[:href])}
              id={item[:id]}
              aria-current={item[:active] && "page"}
              class="lui-settings-nav-item"
            >
              {render_slot(item)}
            </span>
          <% end %>
        </nav>
        <div class="lui-settings-panel">{render_slot(@inner_block)}</div>
      </div>
    </div>
    """
  end

  @doc """
  A section that is its own form, with one Save that stays off until `dirty`. Keep
  `dirty` on the server: compare the form's params with the record on change. After a
  lost connection LiveView finds the form by its `id` and sends that change again, so what was
  typed can still be saved.

      <.settings_form id="profile" for={@form} title="Profile" dirty={@dirty} phx-change="edit" phx-submit="save">
        <.input field={@form[:name]} label="Name" />
      </.settings_form>
  """
  attr(:for, :any, required: true, doc: "The form (`to_form/2`) or params map.")
  attr(:title, :string, required: true, doc: "Section title.")
  attr(:description, :string, default: nil, doc: "One-line description under the title.")
  attr(:id, :string, required: true, doc: "Id of the `form` element, unique on the page.")

  attr(:dirty, :boolean,
    default: false,
    doc:
      "Server-owned: true once the fields differ from what is saved. Save stays disabled until then."
  )

  attr(:save_label, :string, default: nil, doc: "The form's one Save button. Without it: `Save`.")

  attr(:dirty_label, :string,
    default: nil,
    doc: "Shown beside Save while dirty. Without it: `Unsaved changes`."
  )

  attr(:class, :any, default: nil, doc: "Extra classes merged onto the section.")
  attr(:rest, :global, include: ~w(phx-change phx-submit phx-target), doc: "Form attributes.")
  slot(:inner_block, required: true, doc: "The form's fields.")
  slot(:actions, doc: "Extra buttons left of Save (e.g. Cancel). Never a second Save.")

  def settings_form(assigns) do
    ~H"""
    <.form for={@for} id={@id} {@rest}>
      <.settings_section
        id={"#{@id}-section"}
        title={@title}
        description={@description}
        class={@class}
      >
        {render_slot(@inner_block)}
        <:actions>
          <span class="lui-settings-dirty" role="status">{if @dirty,
            do: @dirty_label || Shared.translate("Unsaved changes")}</span>
          {render_slot(@actions)}
          <LanternUI.Components.Button.button
            type="submit"
            variant="solid"
            size="sm"
            disabled={!@dirty}
          >
            {@save_label || Shared.translate("Save")}
          </LanternUI.Components.Button.button>
        </:actions>
      </.settings_section>
    </.form>
    """
  end

  @doc """
  A titled group of fields or values.

      <.settings_section id="plan" title="Plan" description="Billed monthly.">
        Team, 12 seats
        <:actions><.button>Change the plan</.button></:actions>
      </.settings_section>
  """
  attr(:title, :string, required: true, doc: "Section title.")
  attr(:description, :string, default: nil, doc: "One-line description under the title.")
  attr(:id, :string, default: nil, doc: "Element id; also labels the section for assistive tech.")
  attr(:class, :any, default: nil, doc: "Extra classes merged onto the root element.")
  attr(:rest, :global, doc: "Arbitrary HTML/`phx-*` attributes passed through.")
  slot(:inner_block, required: true, doc: "The section's fields.")
  slot(:actions, doc: "Footer under the fields, right-aligned (the section's Save button).")

  def settings_section(assigns) do
    ~H"""
    <section
      id={@id}
      class={Class.merge(["lui-settings-section", @class])}
      aria-labelledby={@id && "#{@id}-title"}
      {@rest}
    >
      <div class="lui-settings-section-head">
        <h3 id={@id && "#{@id}-title"} class="lui-settings-section-title">{@title}</h3>
        <p :if={@description} class="lui-settings-section-desc">{@description}</p>
      </div>
      <div class="lui-settings-section-body">
        {render_slot(@inner_block)}
        <div :if={@actions != []} class="lui-settings-section-actions">
          {render_slot(@actions)}
        </div>
      </div>
    </section>
    """
  end

  @doc """
  One setting that saves by itself: a label, a line of help and the control, in its own form.

      <.setting
        for="digest"
        label="Weekly digest"
        help="Every Monday at 9."
        on_change="save-setting"
        saved={@saved == "digest"}
        error={@errors["digest"]}
      >
        <.switch id="digest" name="digest" checked={@settings.digest} />
      </.setting>

  The event is an ordinary form change, or Enter in a text field, with the `for` in `"setting"`.
  This one saves it under the `name` of the control, which is the same here:

      def handle_event("save-setting", %{"setting" => name} = params, socket) do
        case Settings.save(socket.assigns.settings, name, params[name]) do
          {:ok, settings} -> {:noreply, assign(socket, settings: settings, saved: name, errors: %{})}
          {:error, message} -> {:noreply, assign(socket, saved: nil, errors: %{name => message})}
        end
      end

  The row hides its message while the next change is on its way. For a text field, put
  `phx-debounce="blur"` on the field, so it saves when people leave it.
  """
  attr(:for, :string, required: true, doc: "The `id` of the control inside.")
  attr(:label, :string, required: true, doc: "What the setting is.")
  attr(:help, :string, default: nil, doc: "One line under the label.")
  attr(:on_change, :any, required: true, doc: "Event for a change, with `for` in `\"setting\"`.")
  attr(:saved, :boolean, default: false, doc: "True for the row that was just saved.")
  attr(:error, :string, default: nil, doc: "Why it was not saved.")
  attr(:disabled, :boolean, default: false, doc: "People can see the value but not change it.")
  attr(:disabled_reason, :string, default: nil, doc: "Why they cannot. Shows while `disabled`.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "Form attributes, such as `phx-target`.")
  slot(:inner_block, required: true, doc: "One control, with `for` as its `id`.")

  # A reconnect must not save again, so the form is not recovered.
  def setting(assigns) do
    assigns =
      assign(
        assigns,
        :notes,
        Enum.filter([assigns.help, assigns.disabled && assigns.disabled_reason], & &1)
      )

    ~H"""
    <form
      id={"#{@for}-setting"}
      class={Class.merge(["lui-setting", @class])}
      phx-change={@on_change}
      phx-submit={@on_change}
      phx-auto-recover="ignore"
      phx-value-setting={@for}
      {@rest}
    >
      <div class="lui-setting-text">
        <label class="lui-setting-label" for={@for}>{@label}</label>
        <div :if={@notes != []} id={"#{@for}-setting-help"} class="lui-settings-section-desc">
          <p :for={note <- @notes}>{note}</p>
        </div>
      </div>
      <div class="lui-setting-status" role="status">
        <Form.error :if={@error}>{@error}</Form.error>
        <span :if={@saved && !@error}><Icon.icon name="check" /> {Shared.translate("Saved")}</span>
      </div>
      <fieldset
        disabled={@disabled}
        aria-label={@label}
        aria-describedby={if @notes != [], do: "#{@for}-setting-help"}
      >
        {render_slot(@inner_block)}
      </fieldset>
    </form>
    """
  end

  @doc """
  The last section of a settings page: a bordered list of actions that destroy things.

      <.danger_zone>
        <.danger_zone_item title="Delete account" description="Removes all data.">
          <:action><.button variant="solid" color="danger">Delete</.button></:action>
        </.danger_zone_item>
      </.danger_zone>
  """
  attr(:title, :string, default: nil, doc: "Section title. Without it: `Danger zone`.")
  attr(:description, :string, default: nil, doc: "Optional line under the title.")
  attr(:id, :string, default: nil, doc: "Element id; also labels the section for assistive tech.")
  attr(:class, :any, default: nil, doc: "Extra classes merged onto the root element.")
  attr(:rest, :global, doc: "Arbitrary HTML/`phx-*` attributes passed through.")
  slot(:inner_block, required: true, doc: "danger_zone_item rows.")

  def danger_zone(assigns) do
    ~H"""
    <.settings_section
      id={@id}
      title={@title || Shared.translate("Danger zone")}
      description={@description}
      class={Class.merge(["lui-danger-zone", @class])}
      {@rest}
    >
      <div class="lui-danger-zone-list">{render_slot(@inner_block)}</div>
    </.settings_section>
    """
  end

  @doc """
  One row of a `danger_zone/1`: what happens on the left, the button on the right.

      <.danger_zone_item title="Archive the project" description="People can still read it.">
        <:action><.button>Archive</.button></:action>
      </.danger_zone_item>
  """
  attr(:title, :string, required: true, doc: "What the action does.")
  attr(:description, :string, default: nil, doc: "Its consequence, in one line.")
  attr(:class, :any, default: nil, doc: "Extra classes merged onto the root element.")
  attr(:rest, :global, doc: "Arbitrary HTML/`phx-*` attributes passed through.")
  slot(:action, required: true, doc: "The destructive control (e.g. a danger button).")

  def danger_zone_item(assigns) do
    ~H"""
    <div class={Class.merge(["lui-danger-zone-item", @class])} {@rest}>
      <div class="lui-danger-zone-item-text">
        <div class="lui-danger-zone-item-title">{@title}</div>
        <p :if={@description} class="lui-danger-zone-item-desc">{@description}</p>
      </div>
      <div class="lui-danger-zone-item-action">{render_slot(@action)}</div>
    </div>
    """
  end
end
