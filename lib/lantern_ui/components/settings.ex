defmodule LanternUI.Components.Settings do
  @moduledoc """
  The blocks of a settings page: `settings_page/1`, `settings_section/1` (a title and
  its fields), `settings_form/1` (a section that saves on its own), `setting/1` (one row that
  saves at once), `settings_table/1` with `setting_row/1` (names and values in columns) and
  `danger_zone/1` with `danger_zone_item/1`.

  Render the page inside `page_shell/1`, which shows the title. Sections are divided by a line, not boxed. Give each form one Save,
  never a Save beside a single field.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Components.Form
  alias LanternUI.Components.Icon
  alias LanternUI.Components.InfoTip
  alias LanternUI.Components.Skeleton
  alias LanternUI.Components.Table
  alias LanternUI.Shared

  @doc """
  The page: sections one under another.

      <.page_shell id="settings" title="Settings">
        <.settings_page layout="stacked">
          <.settings_section title="Address">acme.example.com</.settings_section>
        </.settings_page>
      </.page_shell>

  When there are too many for one page, `:nav` lists the areas beside them, each with its own
  address:

      <.settings_page layout="stacked">
        <:nav patch={~p"/settings"} active>General</:nav>
        <:nav patch={~p"/settings/members"}>Members</:nav>
        <.settings_section title="Address">acme.example.com</.settings_section>
      </.settings_page>

  A `group` puts a heading above the first area that has it, and an `icon` goes before the name.
  On a phone the areas are one select:

      <.settings_page layout="stacked" panel="wide">
        <:nav patch={~p"/settings"} group="Workspace" icon="folder" active>General</:nav>
        <:nav patch={~p"/settings/you"} group="You">Profile</:nav>
        <.settings_section title="Address">acme.example.com</.settings_section>
      </.settings_page>
  """
  attr(:title, :string,
    default: nil,
    doc: "A heading, for a page without `page_shell/1`, which already shows its title."
  )

  attr(:description, :string, default: nil, doc: "One supporting line under the title.")

  attr(:layout, :string,
    default: "split",
    values: ~w(split stacked),
    doc:
      "`\"split\"` puts each section's title beside its fields; `\"stacked\"` puts it above, " <>
        "left-aligned at the form width."
  )

  attr(:panel, :string,
    default: "narrow",
    values: ~w(narrow wide full),
    doc:
      "`\"narrow\"` (default) caps the stacked panel at the form measure, `\"wide\"` at 48rem; `\"full\"` lets a list or table fill the width beside `:nav`."
  )

  attr(:class, :any, default: nil, doc: "Extra classes merged onto the root element.")
  attr(:rest, :global, doc: "Arbitrary HTML/`phx-*` attributes passed through.")
  slot(:actions, doc: "Right-side page actions (rarely needed: sections own their Save).")

  slot(:tabs,
    doc: "A `tabs_list` for views of one area. The areas themselves go in `:nav`."
  )

  slot :nav,
    doc:
      "Section links for genuinely separate, large areas (`layout=\"stacked\"`): a vertical list beside the panel." do
    attr(:patch, :string, doc: "LiveView patch path of the area.")
    attr(:navigate, :string, doc: "LiveView navigate path of the area.")
    attr(:href, :string, doc: "Address of the area, for a full page load.")
    attr(:active, :boolean, doc: "Marks the area being shown.")
    attr(:group, :string, doc: "Heading above the areas that share it.")
    attr(:icon, :string, doc: "Icon before the name.")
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
      <header :if={@title || @description || @actions != []} class="lui-settings-page-header">
        <div class="lui-settings-page-text">
          <h2 :if={@title} class="lui-settings-page-title">{@title}</h2>
          <p :if={@description} class="lui-settings-page-subtitle">{@description}</p>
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
          <%= for {item, heading} <- headed(@nav) do %>
            <div :if={heading} class="lui-settings-nav-group">{heading}</div>
            <.link
              :if={item[:patch] || item[:navigate] || item[:href]}
              id={item[:id]}
              patch={item[:patch]}
              navigate={item[:navigate]}
              href={item[:href]}
              aria-current={item[:active] && "page"}
              class="lui-settings-nav-item"
            >
              <Icon.icon :if={item[:icon]} name={item[:icon]} />{render_slot(item)}
            </.link>
            <span
              :if={!(item[:patch] || item[:navigate] || item[:href])}
              id={item[:id]}
              aria-current={item[:active] && "page"}
              class="lui-settings-nav-item"
            >
              <Icon.icon :if={item[:icon]} name={item[:icon]} />{render_slot(item)}
            </span>
          <% end %>
        </nav>
        <%!-- For a phone, which has no room for the list. `behaviours.js` presses the link. --%>
        <div :if={@nav != []} class="lui-settings-nav-select lui-select-native-wrap">
          <select
            class="lui-select-native"
            aria-label={@nav_label || Shared.translate("Settings sections")}
            data-lantern-settings-nav
          >
            <%= for {group, items} <- grouped(@nav) do %>
              <optgroup :if={group} label={group}>
                <option :for={item <- items} selected={item[:active]}>{render_slot(item)}</option>
              </optgroup>
              <option :for={item <- items} :if={!group} selected={item[:active]}>
                {render_slot(item)}
              </option>
            <% end %>
          </select>
          <Icon.icon name="chevron-up-down" class="lui-select-caret" />
        </div>
        <div class="lui-settings-panel">{render_slot(@inner_block)}</div>
      </div>
    </div>
    """
  end

  defp grouped(nav),
    do: nav |> Enum.chunk_by(& &1[:group]) |> Enum.map(&{hd(&1)[:group], &1})

  defp headed(nav),
    do:
      for(
        {group, [first | rest]} <- grouped(nav),
        e <- [{first, group} | Enum.map(rest, &{&1, nil})],
        do: e
      )

  @doc """
  A section that is its own form, with one Save that stays off until `dirty`, and says "Saved"
  when the answer to a press is no longer `dirty`. So no toast is needed. Keep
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
            id={"#{@id}-save"}
            type="submit"
            variant="solid"
            size="sm"
            disabled={!@dirty}
            saved={!@dirty}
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

  `hint` keeps a longer explanation behind an "i", and `:title_actions` go at the end of the
  title:

      <.settings_section title="Members" hint="Owners can invite people." loading={@loading}>
        <:title_actions><.button size="sm">Invite</.button></:title_actions>
        Ada Lovelace
      </.settings_section>
  """
  attr(:title, :string, required: true, doc: "Section title.")
  attr(:hint, :string, default: nil, doc: "An explanation behind an \"i\" beside the title.")
  attr(:loading, :boolean, default: false, doc: "Show grey lines instead of the content.")
  attr(:description, :string, default: nil, doc: "One-line description under the title.")
  attr(:id, :string, default: nil, doc: "Element id; also labels the section for assistive tech.")
  attr(:class, :any, default: nil, doc: "Extra classes merged onto the root element.")
  attr(:rest, :global, doc: "Arbitrary HTML/`phx-*` attributes passed through.")
  slot(:title_actions, doc: "Buttons at the end of the title.")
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
        <div class="lui-settings-section-line">
          <h3 id={@id && "#{@id}-title"} class="lui-settings-section-title">{@title}</h3>
          <InfoTip.info_tip :if={@hint} label={about(@title)}>{@hint}</InfoTip.info_tip>
          <div :if={@title_actions != []} class="lui-settings-section-end">
            {render_slot(@title_actions)}
          </div>
        </div>
        <p :if={@description} class="lui-settings-section-desc">{@description}</p>
      </div>
      <div :if={@loading} class="lui-settings-section-body" aria-busy="true">
        <Skeleton.skeleton variant="text" class="lui-settings-skeleton" />
        <Skeleton.skeleton class="lui-settings-skeleton" />
        <Skeleton.skeleton class="lui-settings-skeleton" />
      </div>
      <div :if={!@loading} class="lui-settings-section-body">
        {render_slot(@inner_block)}
        <div :if={@actions != []} class="lui-settings-section-actions">
          {render_slot(@actions)}
        </div>
      </div>
    </section>
    """
  end

  defp about(name), do: Shared.translate("About %{name}", name: name)

  @doc """
  One setting that saves by itself: a label, a line of help and the control, in its own form.

      <.setting
        for="digest"
        label="Weekly digest"
        description="Every Monday at 9."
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

  Without `on_change` it is a plain row with the same look, for a value to read, a button, or a
  field of a larger form:

      <.setting label="Plan" hint="You can change it once a month.">Team, 12 seats</.setting>

  The row hides its message while the next change is on its way. For a text field, put
  `phx-debounce="blur"` on the field, so it saves when people leave it.
  """
  attr(:for, :string, default: nil, doc: "The `id` of the control inside. `on_change` needs it.")
  attr(:label, :string, required: true, doc: "What the setting is.")
  attr(:hint, :string, default: nil, doc: "An explanation behind an \"i\" beside the label.")
  attr(:description, :string, default: nil, doc: "One line under the label.")
  attr(:on_change, :any, default: nil, doc: "Event for a change, with `for` in `\"setting\"`.")

  attr(:saved, :any,
    default: false,
    doc: "True for the row that was just saved, or your own words."
  )

  attr(:error, :string, default: nil, doc: "Why it was not saved.")
  attr(:disabled, :boolean, default: false, doc: "People can see the value but not change it.")
  attr(:disabled_reason, :string, default: nil, doc: "Why they cannot. Shows while `disabled`.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "Form attributes, such as `phx-target`.")
  slot(:inner_block, required: true, doc: "One control with `for` as its `id`, or a value.")

  def setting(%{on_change: nil} = assigns) do
    assigns = assign(assigns, :notes, notes(assigns))

    ~H"""
    <div class={Class.merge(["lui-setting", @class])} {@rest}>
      <div class="lui-setting-text">
        <.setting_label for={@for} label={@label} hint={@hint} />
        <p :for={note <- @notes} class="lui-settings-section-desc">{note}</p>
      </div>
      <Form.form_status
        :if={@saved || @error}
        saved={@saved}
        error={@error}
        class="lui-setting-status"
      />
      <fieldset :if={@disabled} class="lui-setting-value" aria-label={@label} disabled>
        {render_slot(@inner_block)}
      </fieldset>
      <div :if={!@disabled} class="lui-setting-value">{render_slot(@inner_block)}</div>
    </div>
    """
  end

  # A reconnect must not save again, so the form is not recovered.
  def setting(assigns) do
    assigns = assign(assigns, :notes, notes(assigns))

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
        <.setting_label for={@for} label={@label} hint={@hint} />
        <div :if={@notes != []} id={"#{@for}-setting-help"} class="lui-settings-section-desc">
          <p :for={note <- @notes}>{note}</p>
        </div>
      </div>
      <Form.form_status saved={@saved} error={@error} class="lui-setting-status" />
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

  defp notes(%{description: description, disabled: disabled, disabled_reason: reason}),
    do: Enum.filter([description, disabled && reason], & &1)

  defp setting_label(assigns) do
    ~H"""
    <div class="lui-settings-section-line">
      <label :if={@for} class="lui-setting-label" for={@for}>{@label}</label>
      <span :if={!@for} class="lui-setting-label">{@label}</span>
      <InfoTip.info_tip :if={@hint} label={about(@label)}>{@hint}</InfoTip.info_tip>
    </div>
    """
  end

  @doc """
  Settings as a table: a name, its value, and the button that changes it, each in its column. A
  value is never far from its name. On a phone the name is at the left and the value at the right.

      <.page_section title="Plan" description="What Acme pays.">
        <:actions><.button size="sm" navigate={~p"/invoices"}>Invoices</.button></:actions>
        <.settings_table>
          <.setting_row label="Name" for="name" on_change="save" saved={@saved == "name"}>
            <.input id="name" name="name" value={@org.name} phx-debounce="blur" />
          </.setting_row>
          <.setting_row label="Seats">
            7 of 10
            <:actions><.button size="sm" phx-click="seats">Change</.button></:actions>
          </.setting_row>
        </.settings_table>
      </.page_section>

  Settings of different kinds are one table with a title above each kind:

      <.settings_table columns={["In Acme", "Number"]}>
        <:group title="Delete these first">
          <.setting_row label="Apps">6</.setting_row>
        </:group>
        <:group title="Goes with it">
          <.setting_row label="Members">5</.setting_row>
        </:group>
      </.settings_table>
  """
  attr(:columns, :list,
    default: nil,
    doc: "Names of the two columns. Without it: `Setting` and `Value`."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes for the frame.")
  slot(:inner_block, doc: "`setting_row/1` for each setting.")

  slot :group, doc: "Rows of one kind, in place of the inner block." do
    attr(:title, :string, required: true, doc: "What they are.")
  end

  def settings_table(assigns) do
    ~H"""
    <Table.table flush class={Class.merge(["lui-settings-table", @class])} {@rest}>
      <Table.table_head>
        <:col :for={name <- @columns || [Shared.translate("Setting"), Shared.translate("Value")]}>
          {name}
        </:col>
        <:col><span class="lui-sr-only">{Shared.translate("Actions")}</span></:col>
      </Table.table_head>
      <Table.table_body :if={@inner_block != [] && @group == []}>
        {render_slot(@inner_block)}
      </Table.table_body>
      <Table.table_body :for={group <- @group} title={group.title}>
        {render_slot(group)}
      </Table.table_body>
    </Table.table>
    """
  end

  @doc """
  One row of a `settings_table/1`. It works like `setting/1`: with `on_change` the control is a form
  of its own that saves at once, and "Saved" or the error stands in the row:

      <.setting_row label="Everyone signs in with two steps" for="two" on_change="save" saved={@saved == "two"}>
        <.switch id="two" name="two" checked={@org.two_steps} />
      </.setting_row>

  Without it the row shows a value, and `:actions` hold the button that changes it. `:detail` is a
  small form or a question under the row:

      <.setting_row label="Password">
        Changed 3 months ago
        <:actions><.button size="sm" phx-click="password">Change</.button></:actions>
        <:detail :if={@changing}>
          <.inline_form id="password" on_submit="change_password" on_cancel="cancel">
            <.input name="password" type="password" value="" label="New password" />
          </.inline_form>
        </:detail>
      </.setting_row>
  """
  attr(:label, :string, required: true, doc: "What the setting is.")
  attr(:for, :string, default: nil, doc: "The `id` of the control inside. `on_change` needs it.")
  attr(:hint, :string, default: nil, doc: "An explanation behind an \"i\" beside the label.")
  attr(:description, :string, default: nil, doc: "One line under the label.")
  attr(:on_change, :any, default: nil, doc: "Event for a change, with `for` in `\"setting\"`.")

  attr(:saved, :any,
    default: false,
    doc: "True for the row that was just saved, or your own words."
  )

  attr(:error, :string, default: nil, doc: "Why it was not saved.")
  attr(:disabled, :boolean, default: false, doc: "People can see the value but not change it.")
  attr(:disabled_reason, :string, default: nil, doc: "Why they cannot. Shows while `disabled`.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML attributes of the row. `phx-target` is where `on_change` goes.")
  slot(:inner_block, required: true, doc: "One control with `for` as its `id`, or a value.")
  slot(:actions, doc: "The button that changes it.")
  slot(:detail, doc: "What stands under the row, such as an `inline_form/1`.")

  def setting_row(assigns) do
    {target, row} = Map.split(assigns.rest, [:"phx-target"])
    assigns = assign(assigns, notes: notes(assigns), target: target, row: row)

    ~H"""
    <Table.table_row class={Class.merge(["lui-setting-row", @class])} {@row}>
      <:cell>
        <.setting_label for={@for} label={@label} hint={@hint} />
        <div :if={@notes != []} id={@for && "#{@for}-setting-help"} class="lui-settings-section-desc">
          <p :for={note <- @notes}>{note}</p>
        </div>
      </:cell>
      <:cell>
        <form
          :if={@on_change}
          id={"#{@for}-setting"}
          phx-change={@on_change}
          phx-submit={@on_change}
          phx-auto-recover="ignore"
          phx-value-setting={@for}
          {@target}
        >
          {value(assigns)}
        </form>
        {if !@on_change, do: value(assigns)}
      </:cell>
      <:cell>
        <div class="lui-setting-row-end">
          <Form.form_status saved={@saved} error={@error} class="lui-setting-status" />
          {render_slot(@actions)}
        </div>
      </:cell>
      <:detail :if={@detail != []}>{render_slot(@detail)}</:detail>
    </Table.table_row>
    """
  end

  defp value(%{for: nil, disabled: false} = assigns), do: ~H"{render_slot(@inner_block)}"

  defp value(assigns) do
    ~H"""
    <fieldset
      disabled={@disabled}
      aria-label={@label}
      aria-describedby={if @for && @notes != [], do: "#{@for}-setting-help"}
    >
      {render_slot(@inner_block)}
    </fieldset>
    """
  end

  @doc """
  The last section of a settings page: a bordered list of actions that destroy things.

      <.danger_zone>
        <.danger_zone_item title="Delete account" description="Removes all data.">
          <:actions><.button variant="solid" color="danger">Delete</.button></:actions>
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
        <:actions><.button>Archive</.button></:actions>
      </.danger_zone_item>
  """
  attr(:title, :string, required: true, doc: "What the action does.")
  attr(:description, :string, default: nil, doc: "Its consequence, in one line.")
  attr(:class, :any, default: nil, doc: "Extra classes merged onto the root element.")
  attr(:rest, :global, doc: "Arbitrary HTML/`phx-*` attributes passed through.")
  slot(:actions, required: true, doc: "The destructive control (e.g. a danger button).")

  def danger_zone_item(assigns) do
    ~H"""
    <div class={Class.merge(["lui-danger-zone-item", @class])} {@rest}>
      <div class="lui-danger-zone-item-text">
        <div class="lui-danger-zone-item-title">{@title}</div>
        <p :if={@description} class="lui-danger-zone-item-desc">{@description}</p>
      </div>
      <div class="lui-danger-zone-item-action">{render_slot(@actions)}</div>
    </div>
    """
  end
end
