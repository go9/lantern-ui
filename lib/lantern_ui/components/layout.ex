defmodule LanternUI.Components.Layout do
  @moduledoc """
  The frame of an app and what goes in it: `app_shell/1` (top bar, sidebar, main
  column), `nav_group/1`, `nav_item/1` and `nav_link/1` for the sidebar,
  `page_shell/1` and `breadcrumb_bar/1` for the top of a page, and `stack/1`.

  The button at the foot of the sidebar folds it to a rail of icons, and the choice
  is kept in localStorage per shell `id`. So that a folded sidebar is folded from the
  first paint, the shell renders a one-line inline script. A second one puts back the
  sidebar's scroll position and open groups: they stay as they were on the next page,
  after a reload and with Back, and the list only scrolls when the current page's item
  is out of view. Under a Content-Security-Policy that forbids inline scripts, allow
  them by their hashes: `'sha256-z4RQlA7yVyw2thBiaSJe3oFuPWkeDTn4Gt1l1s9r9+k='` and
  `'sha256-SXvhF6gp47katvoOgc6WNPjcXrHk4GHTOqq0RMkYA+E='`.

  In a window between 769 and 1023px, such as a tablet held upright, the sidebar starts as
  that rail, until the person opens it.

  On a narrower screen the sidebar is a drawer and never folded, opened by the button in the bar. It
  behaves as a modal dialog named by `nav_label`: focus moves into it and stays
  there, the rest of the page is inert, and focus returns to the button on close. It
  closes on its close button, a tap outside, Escape (unless a menu or dialog opened
  from it is on top) and on choosing a nav item.

  With a `:second_sidebar`, such as the chats of an app, two bars stand side by side at the full
  height of the window. One is open and the other a narrow strip, and together they are always as
  wide, so the page beside them never moves. The button on the strip and `toggle_key` swap them,
  and the choice is kept as the folded one is: `collapsed` is the second one open. On a phone both
  are in the one drawer, which then fills the screen.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Components.ActionBar
  alias LanternUI.Components.Breadcrumb
  alias LanternUI.Components.Button
  alias LanternUI.Components.Dropdown
  alias LanternUI.Components.Icon
  alias LanternUI.Components.Menu
  alias LanternUI.Deprecated
  alias LanternUI.Shared
  alias Phoenix.LiveView.JS

  @doc """
  The frame of an app: a top bar, a sidebar of `nav_item/1`s and the page.

      <.app_shell id="app">
        <:brand>Acme</:brand>
        <:actions><.button size="sm">New ticket</.button></:actions>
        <:sidebar>
          <.nav_group label="Workspace">
            <.nav_item label="Dashboard" icon="chart-bar" navigate="/" active />
            <.nav_item label="Buckets" icon="cloud" navigate="/buckets" />
          </.nav_group>
        </:sidebar>
        <:sidebar_footer>
          <.nav_link label="Documentation" icon="document" href="/docs" />
        </:sidebar_footer>
        <.page_shell id="home" title="Dashboard">Today's numbers.</.page_shell>
      </.app_shell>

  Two bars, the menu and a list of chats (see `chat_list/1`). A phone shows the first `:sidebar`
  above the chats and the others below them:

      <.app_shell id="app" toggle_key="b">
        <:brand></:brand>
        <:sidebar_header>Acme</:sidebar_header>
        <:sidebar><.nav_item label="Home" icon="squares-2x2" navigate="/" /></:sidebar>
        <:sidebar><.nav_item label="Settings" icon="adjustments-horizontal" navigate="/settings" /></:sidebar>
        <:second_sidebar label="Chats">
          <.chat_list id="chats">
            <.chat_item label="Website" navigate="/chats/1" done={3} total={8} />
          </.chat_list>
        </:second_sidebar>
        The page.
      </.app_shell>
  """
  attr(:id, :string, required: true, doc: "Stable id. The folded choice is kept per id.")

  attr(:collapsible, :boolean,
    default: true,
    doc: "`false` removes the button that folds the sidebar, and ignores any kept choice."
  )

  attr(:collapsed, :boolean,
    default: false,
    doc: "Folded to the icon rail, until the person chooses otherwise. Changing it wins again."
  )

  attr(:toggle_key, :string,
    default: nil,
    doc: "A letter that folds the sidebar together with ⌘ or Ctrl, such as `b`."
  )

  attr(:compact, :boolean, default: false, doc: "Opt in to the slim shell topline height.")

  attr(:inset, :boolean,
    default: false,
    doc:
      "Inset frame: the top bar and sidebar share one chrome colour (`--lantern-chrome`) " <>
        "and the main column is one bordered, rounded content panel on it."
  )

  attr(:nav_label, :string,
    default: nil,
    doc:
      "Accessible name of the sidebar, and of the mobile drawer dialog. Without it: `Navigation`."
  )

  attr(:class, :any, default: nil, doc: "Extra classes merged onto the root element.")
  attr(:rest, :global, doc: "Arbitrary HTML/`phx-*` attributes passed through.")
  slot(:brand, required: true, doc: "logo/name, top-left corner")

  slot(:header,
    doc: "inline context after the brand (switchers, etc.). Takes no room while it is empty."
  )

  slot(:actions, doc: "top-right of the bar (user menu, etc.)")
  slot(:breadcrumb, doc: "compact sticky trail under the appbar (pass <.breadcrumb>)")

  slot :breadcrumb_actions,
    doc:
      "Right-side actions on the breadcrumb bar (same region as breadcrumb_bar/1 :actions). " <>
        "Omitted when empty so existing call sites stay unchanged." do
    attr(:label, :string,
      doc: "Label used when this entry collapses into the breadcrumb overflow menu."
    )

    attr(:"phx-click", :string, doc: "LiveView click event on the overflow menu item.")
    attr(:"phx-value-id", :string, doc: "Optional phx-value-id for the overflow menu item.")
    attr(:"phx-target", :any, doc: "LiveView target for the overflow menu item.")
    attr(:disabled, :boolean, doc: "Disable the overflow menu item.")

    attr(:navigate, :string,
      doc:
        "Destination for a NAVIGATING entry. REQUIRED on any entry whose inline " <>
          "button navigates: a folded item renders from these attrs, not from the " <>
          "slot body, so an entry carrying a path only on its inner button becomes " <>
          "a menu item with no click target and silently does nothing."
    )

    attr(:patch, :string, doc: "Live-patch destination for a folded navigating entry.")
    attr(:href, :any, doc: "Plain href for a folded navigating entry.")

    attr(:"data-confirm", :string,
      doc:
        "Confirmation prompt for the folded menu item. REQUIRED on destructive " <>
          "entries: a folded item renders from these attrs, not from the slot body, " <>
          "so a confirm set only on an inner button is lost once the entry passes " <>
          ":max_inline."
    )
  end

  slot(:sidebar_header,
    doc:
      "Top of the sidebar, above the nav groups: an org or workspace switcher, for " <>
        "example a dropdown. On the icon rail it stays visible, so the content should " <>
        "collapse to an avatar: style it with `.lui-app[data-collapsed] .your-class`."
  )

  slot(:sidebar,
    required: true,
    doc:
      "nav_group / nav_item. With a `:second_sidebar` you can write it more than once: " <>
        "a phone shows the first above the second bar and the others below it."
  )

  slot :second_sidebar,
    doc:
      "A second bar beside the first, such as `chat_list/1`: one is open and the other a strip." do
    attr(:label, :string, required: true, doc: "What is in it, such as `Chats`.")
  end

  slot(:sidebar_footer,
    doc:
      "Links pinned below the nav (support, docs, Sign out): `nav_link/1`s. On the icon " <>
        "rail a link is its icon, or the start of its label when it has none."
  )

  slot(:inner_block, required: true, doc: "Main content column.")

  def app_shell(assigns) do
    assigns =
      assign(assigns, :collapsible?, assigns.collapsible != false or assigns.second_sidebar != [])

    ~H"""
    <div
      id={@id}
      class={Class.merge(["lui-app", @class])}
      phx-hook="LanternSidebar"
      data-collapsed={@collapsed || nil}
      data-default-collapsed={to_string(!!@collapsed)}
      data-toggle-key={@collapsible? && @toggle_key}
      data-compact={@compact || nil}
      data-inset={@inset || nil}
      data-bars={@second_sidebar != []}
      {@rest}
    >
      <script :if={@collapsible?} phx-no-format>{let a=document.currentScript.parentElement,w=innerWidth,b;try{b=localStorage.getItem("lui-sidebar:"+a.id)}catch(e){}(b||w<1024)&&a.toggleAttribute("data-collapsed",w>768&&b!=="false")}</script>
      <header class="lui-appbar">
        <button
          type="button"
          class="lui-appbar-toggle"
          data-part="sidebar-toggle"
          aria-label={Shared.translate("Open navigation")}
          aria-expanded="false"
          aria-controls={"#{@id}-sidebar"}
        >
          <Icon.icon name="bars-3" />
        </button>
        <div class="lui-appbar-brand">{render_slot(@brand)}</div>
        <div :if={@header != []} class="lui-appbar-header">{render_slot(@header)}</div>
        <div :if={@actions != []} class="lui-appbar-actions">{render_slot(@actions)}</div>
      </header>

      <div class="lui-app-body">
        <div class="lui-app-scrim" data-part="sidebar-scrim" aria-hidden="true"></div>
        <.sidebar
          :if={@second_sidebar == []}
          id={"#{@id}-sidebar"}
          data-part="sidebar"
          aria-label={@nav_label || Shared.translate("Navigation")}
          sidebar_header={@sidebar_header}
          sidebar={@sidebar}
          sidebar_footer={@sidebar_footer}
          collapsible?={@collapsible?}
          collapsed={@collapsed}
        />
        <div
          :if={@second_sidebar != []}
          id={"#{@id}-sidebar"}
          class="lui-app-bars"
          data-part="sidebar"
          role="group"
          aria-label={@nav_label || Shared.translate("Navigation")}
        >
          <.sidebar
            aria-label={@nav_label || Shared.translate("Navigation")}
            sidebar_header={@sidebar_header}
            sidebar={@sidebar}
            sidebar_footer={@sidebar_footer}
            two?
          />
          <aside
            :for={second <- @second_sidebar}
            class="lui-app-second"
            data-part="second-sidebar"
            aria-label={second.label}
          >
            <.swap label={Shared.translate("Open %{name}", name: String.downcase(second.label))} />
            {render_slot(second)}
          </aside>
        </div>

        <main class="lui-app-main">
          <.breadcrumb_bar :if={@breadcrumb != [] || @breadcrumb_actions != []}>
            {render_slot(@breadcrumb)}
            <:actions
              :for={action <- @breadcrumb_actions}
              label={action[:label]}
              navigate={action[:navigate]}
              patch={action[:patch]}
              href={action[:href]}
              phx-click={action[:"phx-click"]}
              phx-value-id={action[:"phx-value-id"]}
              phx-target={action[:"phx-target"]}
              data-confirm={action[:"data-confirm"]}
              disabled={action[:disabled]}
            >
              {render_slot(action)}
            </:actions>
          </.breadcrumb_bar>
          {render_slot(@inner_block)}
        </main>
      </div>
    </div>
    """
  end

  attr(:sidebar_header, :list, required: true)
  attr(:sidebar, :list, required: true)
  attr(:sidebar_footer, :list, required: true)
  attr(:collapsible?, :boolean, default: false)
  attr(:collapsed, :boolean, default: false)
  attr(:two?, :boolean, default: false, doc: "It stands beside a second one.")
  attr(:rest, :global)

  defp sidebar(assigns) do
    ~H"""
    <aside class="lui-app-sidebar" {@rest}>
      <button
        type="button"
        class="lui-app-sidebar-close"
        data-part="sidebar-close"
        aria-label={Shared.translate("Close navigation")}
      >
        <Icon.icon name="x-mark" />
      </button>
      <div :if={@sidebar_header != []} class="lui-app-sidebar-header">
        {render_slot(@sidebar_header)}
      </div><.swap :if={@two?} label={Shared.translate("Open navigation")} /><div class="lui-app-nav">
        {if !@two?, do: render_slot(@sidebar)}
        <div
          :for={part <- if(@two?, do: @sidebar, else: [])}
          class="lui-app-nav-part"
        >
          {render_slot(part)}
        </div>
      </div>
      <div :if={@sidebar_footer != []} class="lui-app-sidebar-links">
        {render_slot(@sidebar_footer)}
      </div>
      <div :if={@collapsible?} class="lui-app-sidebar-foot">
        <button
          type="button"
          class="lui-collapse-btn"
          data-part="sidebar-collapse"
          data-tooltip={Shared.translate("Expand sidebar")}
          aria-label={Shared.translate("Collapse sidebar")}
          aria-pressed={to_string(!!@collapsed)}
        >
          <Icon.icon name="chevron-left" class="lui-collapse-icon" />
          <span class="lui-collapse-label">{Shared.translate("Collapse")}</span>
        </button>
      </div>
      <%!-- What the hook does in restoreDisclosures and showActive, before the first paint.
            Last, so that the list has its height. --%>
      <script phx-no-format>{let n=document.currentScript.parentElement.querySelector(".lui-app-nav"),p,v=n.getBoundingClientRect(),x;try{p=JSON.parse(sessionStorage.getItem("lui-sidebar-page:"+n.closest(".lui-app").id))}catch(e){}n.querySelectorAll("[data-part=nav-disclosure]").forEach((b,i)=>{let d=b.dataset,a=c=>b.getAttribute("aria-"+c),s=d.defaultExpanded==="true",k=p?.open[d.storageKey||a("controls")||i+":"+(a("label")||b.querySelector(".lui-nav-item-label")?.textContent)],o=k&&(k[0]===s||!s)?k[1]:s;b.setAttribute("aria-expanded",o);b.toggleAttribute("data-expanded",o)});n.scrollTop=p?.top||0;n.onscroll=()=>n.top=n.scrollTop;for(let a of n.querySelectorAll(".lui-nav-item-active")){a=a.getBoundingClientRect();if(a.height)x=a}if(x&&(x.top<v.top||x.bottom>v.bottom))n.scrollTop+=x.top-v.top-(v.height-x.height)/2;n.top=n.scrollTop}</script>
    </aside>
    """
  end

  attr(:label, :string, required: true)

  # Only on the strip. The other bar has none: the open one is where people are.
  defp swap(assigns) do
    ~H"""
    <button
      type="button"
      class="lui-app-swap"
      data-part="sidebar-collapse"
      data-tooltip={@label}
      aria-label={@label}
    >
      <Icon.icon name="panel-left" />
    </button>
    """
  end

  @doc """
  The header of a page and the page below it. The header is one row: the way back and the
  title on the left, the notice and the actions on the right.

  Ancestor breadcrumb maps accept `label` and optional `navigate`, `patch`, or
  `href` targets. The current page title is always appended as the last crumb.
  When nested in `app_shell/1`, the sticky header sits below its fixed app bar. Non-fill data table headers remain in their horizontal
  `.lui-table-wrap` scroll region; they do not stick to the viewport while the
  page scrolls. Fill tables pin their header within the table's own scroll area.

  Below ~40rem of its own width the row keeps the last two crumbs and folds the rest into
  a `…` menu, and actions move to a menu by `priority`. It is hidden in print. A page with
  no actions and no notice shows the trail alone.

  `layout="stacked"` is the older header: the trail, then a floating row with the actions.

      <.app_shell id="app">
        <:brand>Acme</:brand>
        <:sidebar_header>…workspace switcher…</:sidebar_header>
        <:sidebar>…</:sidebar>
        <.page_shell id="inventory" title="Inventory" breadcrumbs={@crumbs} actions={@actions}>
          …
        </.page_shell>
      </.app_shell>
  """
  attr(:id, :string, required: true, doc: "Stable id for the page shell and action hook.")
  attr(:title, :string, required: true, doc: "Current page label and semantic h1 text.")

  attr(:layout, :string,
    default: "strip",
    values: ~w(strip stacked bare),
    doc:
      "`\"strip\"`: one solid row with the trail on the left and the actions on the right. " <>
        "`\"stacked\"`: a breadcrumb topline above a floating action row. " <>
        "`\"bare\"`: no trail row at all, for a single-topbar shell: put the `breadcrumb/1` " <>
        "in `app_shell`'s `:header` slot (with `compact`); `breadcrumbs` is ignored."
  )

  attr(:breadcrumbs, :list,
    default: [],
    doc: "Ancestor crumb maps with a label and optional navigation target."
  )

  attr(:actions, :list, default: [], doc: "Action descriptor maps rendered by action_bar/1.")
  attr(:notice, :map, default: nil, doc: "Optional dismissible notice descriptor.")
  attr(:dismissed, :boolean, default: false, doc: "Server-owned notice dismissal state.")
  attr(:on_dismiss, :string, default: nil, doc: "LiveView event for notice dismissal.")

  attr(:breadcrumb_label, :string,
    default: nil,
    doc: "Accessible name for the breadcrumb navigation. Without it: `Breadcrumb`."
  )

  attr(:home, :string,
    default: nil,
    doc: "When set, a leading home-icon crumb links here. It stays when the others fold."
  )

  attr(:home_label, :string,
    default: nil,
    doc: "Accessible name for the home crumb. Without it: `Home`."
  )

  attr(:home_title, :string, default: nil, doc: "Tooltip for the home crumb.")

  attr(:more_breadcrumbs_label, :string,
    default: nil,
    doc:
      "Accessible label for the strip's folded breadcrumb menu (`layout=\"strip\"`). Without it: `More breadcrumbs`."
  )

  attr(:more_actions_label, :string,
    default: nil,
    doc: "Accessible label for the overflow action menu. Without it: `More actions`."
  )

  attr(:dismiss_label, :string,
    default: nil,
    doc: "Accessible label for the notice dismiss control. Without it: `Dismiss notice`."
  )

  attr(:class, :any, default: nil, doc: "Extra classes merged onto the page shell.")
  attr(:content_class, :any, default: nil, doc: "Extra classes merged onto the content region.")
  attr(:rest, :global, doc: "Arbitrary HTML and LiveView attributes passed through.")
  slot(:inner_block, required: true, doc: "Page content.")

  def page_shell(assigns) do
    assigns =
      assigns
      |> assign(:actions, assigns.actions || [])
      |> assign(:ancestor_breadcrumbs, normalize_breadcrumbs(assigns.breadcrumbs || []))
      |> assign(
        :more_breadcrumbs_label,
        assigns.more_breadcrumbs_label || Shared.translate("More breadcrumbs")
      )

    assigns =
      assign(
        assigns,
        :has_actions?,
        assigns.actions != [] or (not is_nil(assigns.notice) and !assigns.dismissed)
      )

    case assigns.layout do
      "stacked" -> page_shell_stacked(assigns)
      "bare" -> page_shell_bare(assigns)
      _ -> page_shell_strip(assigns)
    end
  end

  defp page_shell_bare(assigns) do
    ~H"""
    <section
      id={@id}
      class={Class.merge(["lui-page-shell lui-page-shell-bare", @class])}
      data-page-shell
      data-page-layout="bare"
      data-page-has-actions={@has_actions? && "true"}
      {@rest}
    >
      <h1 class="lui-sr-only" data-page-title>{@title}</h1>

      <ActionBar.action_bar
        :if={@has_actions?}
        id={"#{@id}-actions"}
        actions={@actions}
        notice={@notice}
        dismissed={@dismissed}
        on_dismiss={@on_dismiss}
        more_actions_label={@more_actions_label}
        dismiss_label={@dismiss_label}
        data-page-actions
      />

      <div class={Class.merge(["lui-page-content", @content_class])} data-page-content>
        {render_slot(@inner_block)}
      </div>
    </section>
    """
  end

  defp page_shell_stacked(assigns) do
    ~H"""
    <section
      id={@id}
      class={Class.merge(["lui-page-shell", @class])}
      data-page-shell
      data-page-has-actions={@has_actions? && "true"}
      {@rest}
    >
      <div class="lui-page-topline" data-page-breadcrumb>
        <Breadcrumb.breadcrumb
          aria_label={@breadcrumb_label}
          home={@home}
          home_label={@home_label}
          home_title={@home_title}
        >
          <:item
            :for={crumb <- @ancestor_breadcrumbs}
            navigate={crumb.navigate}
            patch={crumb.patch}
            href={crumb.href}
          >
            {crumb.label}
          </:item>
          <:item current>{@title}</:item>
        </Breadcrumb.breadcrumb>
        <h1 class="lui-sr-only" data-page-title>{@title}</h1>
      </div>

      <ActionBar.action_bar
        :if={@has_actions?}
        id={"#{@id}-actions"}
        actions={@actions}
        notice={@notice}
        dismissed={@dismissed}
        on_dismiss={@on_dismiss}
        more_actions_label={@more_actions_label}
        dismiss_label={@dismiss_label}
        data-page-actions
      />

      <div class={Class.merge(["lui-page-content", @content_class])} data-page-content>
        {render_slot(@inner_block)}
      </div>
    </section>
    """
  end

  defp page_shell_strip(assigns) do
    ~H"""
    <section
      id={@id}
      class={Class.merge(["lui-page-shell lui-page-shell-strip", @class])}
      data-page-shell
      data-page-layout="strip"
      data-page-has-actions={@has_actions? && "true"}
      {@rest}
    >
      <div class="lui-page-strip" data-page-strip>
        <div class="lui-page-strip-trail" data-page-breadcrumb>
          <div :if={length(@ancestor_breadcrumbs) > 1} class="lui-page-strip-more">
            <Dropdown.dropdown id={"#{@id}-crumbs"}>
              <:toggle>
                <Button.button size="icon" aria-label={@more_breadcrumbs_label}>
                  <Icon.icon name="ellipsis-horizontal" />
                </Button.button>
              </:toggle>
              <Menu.menu_item
                :for={crumb <- Enum.drop(@ancestor_breadcrumbs, -1)}
                navigate={crumb.navigate}
                patch={crumb.patch}
                href={crumb.href}
              >
                {crumb.label}
              </Menu.menu_item>
            </Dropdown.dropdown>
          </div>
          <Breadcrumb.breadcrumb
            aria_label={@breadcrumb_label}
            home={@home}
            home_label={@home_label}
            home_title={@home_title}
          >
            <:item
              :for={crumb <- @ancestor_breadcrumbs}
              navigate={crumb.navigate}
              patch={crumb.patch}
              href={crumb.href}
            >
              {crumb.label}
            </:item>
            <:item current>{@title}</:item>
          </Breadcrumb.breadcrumb>
          <h1 class="lui-sr-only" data-page-title>{@title}</h1>
        </div>

        <ActionBar.action_bar
          :if={@has_actions?}
          id={"#{@id}-actions"}
          class="lui-page-strip-actions"
          actions={@actions}
          notice={@notice}
          dismissed={@dismissed}
          on_dismiss={@on_dismiss}
          more_actions_label={@more_actions_label}
          dismiss_label={@dismiss_label}
          data-page-actions
        />
      </div>

      <div class={Class.merge(["lui-page-content", @content_class])} data-page-content>
        {render_slot(@inner_block)}
      </div>
    </section>
    """
  end

  defp normalize_breadcrumbs(breadcrumbs) do
    Enum.map(breadcrumbs, fn crumb ->
      %{
        label: crumb_value(crumb, :label, ""),
        navigate: crumb_value(crumb, :navigate),
        patch: crumb_value(crumb, :patch),
        href: crumb_value(crumb, :href) || crumb_value(crumb, :path)
      }
    end)
  end

  defp crumb_value(crumb, key, default \\ nil) do
    Map.get(crumb, key, Map.get(crumb, Atom.to_string(key), default))
  end

  @doc """
  A group of nav items under a heading, which hides on the icon rail.

      <.nav_group label="Workspace">
        <.nav_item label="Dashboard" icon="chart-bar" navigate="/" />
      </.nav_group>
  """
  attr(:label, :string, default: nil, doc: "Group heading.")
  attr(:class, :any, default: nil, doc: "Extra classes merged onto the root element.")
  attr(:rest, :global, doc: "Arbitrary HTML/`phx-*` attributes passed through.")
  slot(:inner_block, required: true, doc: "nav_item children in this group.")

  def nav_group(assigns) do
    ~H"""
    <div class={Class.merge(["lui-nav-group", @class])} {@rest}>
      <div :if={@label} class="lui-nav-group-label">{@label}</div>
      {render_slot(@inner_block)}
    </div>
    """
  end

  @doc """
  A sidebar nav item. Renders a link when given `navigate`/`patch`/`href`, or a
  button when given `phx-click`. Collapses to an icon-only rail item (with a
  tooltip) when the sidebar is collapsed.

  Pass `badge` to hang a count off the item — how many things are waiting behind
  the link. It sits at the end of the row and becomes a dot on the collapsed
  rail, where there is no room for a number and none is needed: the point of a
  count on a rail is that there is something.

  Pass a `:subnav` slot of nested `nav_item`s to make it an expandable section:
  the item becomes a toggle with a chevron, and the subnav
  slides open/closed client-side. `open` opens it from the server
  (e.g. `open={@in_this_section?}`), and an open one stays open on the next
  page. The subnav is hidden on the icon rail, and a closed subnav's links are
  out of the tab order.

  Give a `:subnav` item a `navigate`/`patch`/`href` too and the row splits into
  independent controls: the label is a link to the item itself, and a separate
  chevron button (named by `disclosure_label`) opens the subnav. Nothing
  interactive is nested inside anything else. With an `id`, the chevron points
  at the panel with `aria-controls`.

  `storage_key` remembers the open state in localStorage (`lui-nav:<key>`), read
  back by the shell's `LanternSidebar` hook. Without it the browser tab remembers
  it. Build the key on the server from trusted ids (user,
  org, group), never from params, so one account's choice never reaches another.

  An `:action` is a trailing button on the row, a sibling of the link, e.g. a
  pin. It needs a `label` (it is icon-only) and takes `pressed` for a toggle
  (`aria-pressed`). It is always in the tab order, shown on hover/focus and
  always on touch screens, and does not close the mobile drawer. When the action
  removes its own row, the hook moves focus to the same place in the list.

  As the button of a `popover` or a `dropdown` it opens a switcher or the menu of an account:

      <.popover>
        <.nav_item label={@org.name} description="Business plan">
          <:leading><.avatar size="sm" shape="square" initials="AC" /></:leading>
          <:trailing><.icon name="chevron-up-down" /></:trailing>
        </.nav_item>
        <:content>
          <.search id="orgs" placeholder="Find an organization">
            <:result :for={org <- @orgs} navigate={"/\#{org.slug}"}>{org.name}</:result>
          </.search>
        </:content>
      </.popover>

      <.nav_item
        id="project-acme"
        label="Acme"
        navigate={~p"/projects/acme"}
        storage_key={"u\#{@user.id}:o\#{@org.id}:project-acme"}
      >
        <:action label="Unpin Acme" icon="hero-bookmark" pressed phx-click="unpin" phx-value-id="acme" />
        <:subnav>
          <.nav_item label="Overview" navigate={~p"/projects/acme"} active />
        </:subnav>
      </.nav_item>
  """
  attr(:id, :string,
    default: nil,
    doc: "DOM id on the item's outer element; a subnav panel gets `<id>-subnav`."
  )

  attr(:label, :string, required: true, doc: "Nav label; becomes the collapsed-rail tooltip.")

  attr(:open, :boolean,
    default: false,
    doc: "Whether the `:subnav` is open, until a person toggles it. A change wins again."
  )

  attr(:icon, :string,
    default: nil,
    doc:
      "Leading icon. A lantern icon-set name (e.g. `chart-bar`), or a host heroicon " <>
        "name (`hero-*`) rendered as a CSS-mask span so an app can keep its own icons."
  )

  attr(:badge, :any,
    default: nil,
    doc:
      "A count or short marker for what is waiting behind this link. Sits at the end " <>
        "of the row, and shrinks to a dot on the collapsed rail. Pass `nil` for none — " <>
        "a badge reading `0` is a badge saying there is nothing to see."
  )

  attr(:badge_color, :string,
    default: nil,
    values: [nil | ~w(neutral primary accent info success warning danger promo)],
    doc: "Color of the `badge`, such as `danger` for what waits for this person."
  )

  attr(:description, :string, default: nil, doc: "A second, quiet line under the label.")
  attr(:active, :boolean, default: false, doc: "Highlight as the current page.")
  attr(:navigate, :string, default: nil, doc: "LiveView navigate target; renders as a link.")
  attr(:patch, :string, default: nil, doc: "LiveView patch target; renders as a link.")
  attr(:href, :string, default: nil, doc: "External or full-page href; renders as a link.")
  attr(:class, :any, default: nil, doc: "Extra classes merged onto the root element.")

  attr(:rest, :global,
    include: ~w(phx-click phx-value-id phx-target method target rel),
    doc: "Arbitrary HTML/`phx-*` attributes passed through."
  )

  attr(:storage_key, :string,
    default: nil,
    doc:
      "Persist a `:subnav`'s open state in localStorage under this key. Compose it " <>
        "server-side from trusted ids (user/org/group)."
  )

  attr(:disclosure_label, :string,
    default: nil,
    doc: "Accessible name of the split row's chevron button. Defaults to \"Toggle <label>\"."
  )

  slot(:leading, doc: "Your own icon or an avatar instead of `icon`. Hidden from screen readers.")
  slot(:trailing, doc: "A mark at the end of the row, such as an icon. Not on the icon rail.")
  slot(:subnav, doc: "Nested nav_items. When present the item becomes an expandable section.")

  slot :action, doc: "Trailing icon button on the row (e.g. pin), a sibling of the link." do
    attr(:label, :string, required: true, doc: "Accessible name (the button is icon-only).")
    attr(:icon, :string, doc: "Lantern icon name or host `hero-*` name.")
    attr(:pressed, :boolean, doc: "Toggle state, rendered as `aria-pressed`. Omit for none.")
    attr(:id, :string, doc: "DOM id of the button. Defaults to `<item id>-action-<n>`.")
    attr(:disabled, :boolean, doc: "Disable the button.")
    attr(:"phx-click", :any, doc: "LiveView event or JS command.")
    attr(:"phx-value-id", :string, doc: "phx-value-id sent with the click.")
    attr(:"phx-target", :any, doc: "LiveView target for the click.")
  end

  def nav_item(%{subnav: [_ | _]} = assigns) do
    assigns =
      assigns
      |> assign(:link?, assigns.navigate || assigns.patch || assigns.href)
      |> assign(:panel_id, assigns.id && "#{assigns.id}-subnav")

    ~H"""
    <div id={@id} class="lui-nav-sub">
      <div :if={@link?} class="lui-nav-row" data-part="nav-row">
        <.link
          class={Class.merge(["lui-nav-item", @active && "lui-nav-item-active", @class])}
          navigate={@navigate}
          patch={@patch}
          href={@href}
          aria-current={@active && "page"}
          {@rest}
        >
          {nav_item_body(assigns)}
        </.link>
        <button
          type="button"
          class="lui-nav-disclosure"
          aria-label={@disclosure_label || Shared.translate("Toggle %{name}", name: @label)}
          aria-expanded={to_string(!!@open)}
          aria-controls={@panel_id}
          data-expanded={@open || nil}
          data-storage-key={@storage_key}
          data-default-expanded={to_string(!!@open)}
          data-part="nav-disclosure"
          phx-click={toggle_disclosure()}
        >
          <Icon.icon name="chevron-right" class="lui-nav-sub-chevron" />
        </button>
        <.nav_item_actions id={@id} action={@action} />
      </div>
      <button
        :if={!@link?}
        type="button"
        class={Class.merge(["lui-nav-item", @active && "lui-nav-item-active", @class])}
        aria-expanded={to_string(!!@open)}
        aria-controls={@panel_id}
        data-expanded={@open || nil}
        data-storage-key={@storage_key}
        data-default-expanded={to_string(!!@open)}
        data-part="nav-disclosure"
        phx-click={toggle_disclosure()}
        {@rest}
      >
        {nav_item_body(assigns)}
        <Icon.icon name="chevron-right" class="lui-nav-sub-chevron" />
      </button>
      <div id={@panel_id} class="lui-nav-sub-panel" data-part="nav-subpanel">
        <div class="lui-nav-sub-inner">{render_slot(@subnav)}</div>
      </div>
    </div>
    """
  end

  def nav_item(%{action: [_ | _]} = assigns) do
    ~H"""
    <div id={@id} class="lui-nav-row" data-part="nav-row">
      {nav_item(assign(assigns, id: nil, action: []))}
      <.nav_item_actions id={@id} action={@action} />
    </div>
    """
  end

  def nav_item(%{navigate: nil, patch: nil, href: nil} = assigns) do
    ~H"""
    <button
      id={@id}
      type="button"
      class={Class.merge(["lui-nav-item", @active && "lui-nav-item-active", @class])}
      aria-current={@active && "page"}
      {@rest}
    >
      {nav_item_body(assigns)}
    </button>
    """
  end

  def nav_item(assigns) do
    ~H"""
    <.link
      id={@id}
      class={Class.merge(["lui-nav-item", @active && "lui-nav-item-active", @class])}
      navigate={@navigate}
      patch={@patch}
      href={@href}
      aria-current={@active && "page"}
      {@rest}
    >
      {nav_item_body(assigns)}
    </.link>
    """
  end

  defp nav_item_body(assigns) do
    ~H"""
    <.nav_item_icon :if={@icon} name={@icon} />
    <span :if={@leading != []} class="lui-nav-item-icon" aria-hidden="true">{render_slot(@leading)}</span>
    <%= if @description do %>
      <span class="lui-nav-item-text">
        <span class="lui-nav-item-label">{@label}</span>
        <span class="lui-nav-item-subtitle">{@description}</span>
      </span>
    <% else %>
      <span class="lui-nav-item-label">{@label}</span>
    <% end %>
    <span
      :if={@badge}
      class={["lui-nav-item-badge", @badge_color && "lui-badge"]}
      data-color={@badge_color}
      data-variant={@badge_color && "soft"}
    >{@badge}</span>
    <span :if={@trailing != []} class="lui-nav-item-trailing" aria-hidden="true">
      {render_slot(@trailing)}
    </span>
    """
  end

  @doc """
  A quieter `nav_item/1` for the shell's `:sidebar_footer`: support, legal, Sign out.
  It is never the current page. Without a target it is a button.

      <.nav_link label="Terms" href="/terms" external />
      <.nav_link label="Sign out" icon="arrow-right" href="/logout" method="delete" />
  """
  attr(:label, :string, required: true, doc: "Link text, and the tooltip on the icon rail.")

  attr(:icon, :string,
    default: nil,
    doc: "Leading icon: a lantern icon-set name or a host `hero-*` name."
  )

  attr(:navigate, :string, default: nil, doc: "LiveView navigate target.")
  attr(:patch, :string, default: nil, doc: "LiveView patch target.")
  attr(:href, :string, default: nil, doc: "Plain href.")

  attr(:external, :boolean,
    default: false,
    doc: "Opens in a new tab, with an arrow that says so."
  )

  attr(:class, :any, default: nil, doc: "Extra classes merged onto the root element.")

  attr(:rest, :global,
    include: ~w(method),
    doc: "Arbitrary HTML/`phx-*` attributes passed through."
  )

  def nav_link(assigns) do
    ~H"""
    <.nav_item
      label={@label}
      icon={@icon}
      navigate={@navigate}
      patch={@patch}
      href={@href}
      class={["lui-nav-link", @class]}
      target={@external && "_blank"}
      rel={@external && "noopener noreferrer"}
      {@rest}
    />
    """
  end

  defp toggle_disclosure do
    JS.toggle_attribute({"data-expanded", ""})
    |> JS.toggle_attribute({"aria-expanded", "true", "false"})
  end

  attr(:id, :string, default: nil)
  attr(:action, :list, required: true)

  # An action gets a stable id from its row (`<id>-action-<n>`), so a patch that
  # reorders rows moves the button instead of rebuilding it under the focus.
  defp nav_item_actions(assigns) do
    ~H"""
    <button
      :for={{action, index} <- Enum.with_index(@action)}
      id={action[:id] || (@id && "#{@id}-action-#{index}")}
      type="button"
      class="lui-nav-action"
      data-part="nav-action"
      aria-label={action.label}
      aria-pressed={if is_boolean(action[:pressed]), do: to_string(action[:pressed])}
      disabled={action[:disabled]}
      phx-click={action[:"phx-click"]}
      phx-value-id={action[:"phx-value-id"]}
      phx-target={action[:"phx-target"]}
    >
      <.nav_item_icon :if={action[:icon]} name={action[:icon]} />
    </button>
    """
  end

  # Renders a nav icon by name. A `hero-*` name is a host heroicon, rendered as a
  # CSS-mask span (same convention Phoenix apps use for `<.icon name="hero-…">`),
  # so an app can keep its own icon set without lantern owning every glyph. Any
  # other name resolves against lantern's built-in icon set.
  attr(:name, :string, required: true)

  defp nav_item_icon(%{name: "hero-" <> _} = assigns) do
    ~H"""
    <span class={["lui-nav-item-icon", "lui-nav-item-icon-mask", @name]} aria-hidden="true" />
    """
  end

  defp nav_item_icon(assigns) do
    ~H"""
    <Icon.icon name={@name} class="lui-nav-item-icon" />
    """
  end

  @doc """
  Compact sticky breadcrumb region for use outside `app_shell` (or when the
  host app still owns the outer shell). Same chrome `app_shell`'s
  `:breadcrumb` slot renders.

  With an `:actions` slot, the bar is the Linear-style action row: trail on
  the left, actions right-aligned. At most `:max_inline` entries (default 2)
  render as quick buttons; everything after that folds into a More menu (the
  `dropdown` — no extra JS).

  The cap is fixed, not width-based. A responsive cap would have to hide an
  inline button that is not in the menu, which makes that action unreachable
  at narrow widths; a fixed split keeps every action reachable at every size.

      <.breadcrumb_bar>
        <.breadcrumb home="/" items={@crumbs} />
        <:actions>
          <.button size="sm">New project</.button>
        </:actions>
      </.breadcrumb_bar>

      <.breadcrumb_bar>
        <.breadcrumb home="/" items={@crumbs} />
        <:actions><.button size="sm">New</.button></:actions>
        <:actions label="Import" phx-click="import">
          <.button size="sm" phx-click="import">Import</.button>
        </:actions>
        <:actions label="Export" phx-click="export">
          <.button size="sm" phx-click="export">Export</.button>
        </:actions>
      </.breadcrumb_bar>

  Without `:actions`, markup is unchanged from the trail-only chrome.
  """
  attr(:class, :any, default: nil, doc: "Extra classes merged onto the root element.")

  attr(:id, :string,
    default: nil,
    doc:
      "Stable id for the overflow menu when multi-entry actions collapse; auto-generated when omitted."
  )

  attr(:max_inline, :integer,
    default: 2,
    doc: "How many entries render as quick buttons before the rest fold into the More menu."
  )

  attr(:rest, :global, doc: "Arbitrary HTML/`phx-*` attributes passed through.")
  slot(:inner_block, required: true, doc: "Usually a single <.breadcrumb>.")

  slot :actions,
    doc:
      "Right-side actions. The first `:max_inline` entries render as quick " <>
        "buttons; the rest fold into a More menu." do
    attr(:label, :string,
      doc: "Label used for this entry when it is collapsed into the overflow menu."
    )

    attr(:"phx-click", :string, doc: "LiveView click event on the overflow menu item.")
    attr(:"phx-value-id", :string, doc: "Optional phx-value-id for the overflow menu item.")
    attr(:"phx-target", :any, doc: "LiveView target for the overflow menu item.")
    attr(:disabled, :boolean, doc: "Disable the overflow menu item.")

    attr(:navigate, :string,
      doc:
        "Destination for a NAVIGATING entry. REQUIRED on any entry whose inline " <>
          "button navigates: a folded item renders from these attrs, not from the " <>
          "slot body, so an entry carrying a path only on its inner button becomes " <>
          "a menu item with no click target and silently does nothing."
    )

    attr(:patch, :string, doc: "Live-patch destination for a folded navigating entry.")
    attr(:href, :any, doc: "Plain href for a folded navigating entry.")

    attr(:"data-confirm", :string,
      doc:
        "Confirmation prompt for the folded menu item. REQUIRED on destructive " <>
          "entries: a folded item renders from these attrs, not from the slot body, " <>
          "so a confirm set only on an inner button is lost once the entry passes " <>
          ":max_inline."
    )
  end

  # Trail-only clause keeps the original markup byte-identical when :actions is unused.
  def breadcrumb_bar(%{actions: []} = assigns) do
    ~H"""
    <div class={Class.merge(["lui-app-breadcrumb", @class])} {@rest}>
      {render_slot(@inner_block)}
    </div>
    """
  end

  def breadcrumb_bar(assigns) do
    inline_count = min(assigns.max_inline || 2, length(assigns.actions))

    assigns =
      assigns
      |> assign(:inline_actions, Enum.take(assigns.actions, inline_count))
      |> assign(:inline_count, inline_count)
      |> assign(:has_folded?, length(assigns.actions) > inline_count)
      |> Shared.put_id(:overflow_id, assigns.id, "bc-actions")

    ~H"""
    <div class={Class.merge(["lui-app-breadcrumb", @class])} {@rest}>
      <div class="lui-app-breadcrumb-trail">{render_slot(@inner_block)}</div>
      <div class="lui-app-breadcrumb-actions">
        <span :for={action <- @inline_actions} class="lui-app-breadcrumb-action">
          {render_slot(action)}
        </span>
        <%!-- The menu always carries EVERY action, not just the folded ones.
              Entries that are quick buttons at normal width are marked
              data-inline and hidden here by CSS; when the bar gets too narrow
              the quick buttons hide and those same entries appear, so nothing
              becomes unreachable at any width and no action is ever visible
              twice at once. --%>
        <div class="lui-app-breadcrumb-overflow" data-has-folded={to_string(@has_folded?)}>
          <Dropdown.dropdown id={@overflow_id} placement="bottom-end">
            <:toggle>
              <Button.button size="icon" aria-label={Shared.translate("More actions")}>
                <Icon.icon name="ellipsis-horizontal" />
              </Button.button>
            </:toggle>
            <Menu.menu_item
              :for={{action, i} <- Enum.with_index(@actions)}
              class="lui-app-breadcrumb-more-item"
              data-inline={to_string(i < @inline_count)}
              navigate={action[:navigate]}
              patch={action[:patch]}
              href={action[:href]}
              phx-click={action[:"phx-click"]}
              phx-value-id={action[:"phx-value-id"]}
              phx-target={action[:"phx-target"]}
              data-confirm={action[:"data-confirm"]}
              disabled={action[:disabled]}
            >
              {action[:label] || Shared.translate("Action")}
            </Menu.menu_item>
          </Dropdown.dropdown>
        </div>
      </div>
    </div>
    """
  end

  @doc """
  Page title row. Deprecated: use `page_shell/1`.

      <.page_header title="Buckets" description="Object storage." />
  """
  attr(:title, :string, default: nil, doc: "Page heading.")
  attr(:description, :string, default: nil, doc: "Optional supporting line under the title.")
  attr(:class, :any, default: nil, doc: "Extra classes merged onto the root element.")
  attr(:rest, :global, doc: "Arbitrary HTML/`phx-*` attributes passed through.")
  slot(:actions, doc: "Right-side actions (buttons, menus).")
  slot(:inner_block, doc: "Optional body under the title row (rarely needed).")

  @deprecated "Use page_shell/1 instead. page_header/1 is removed in 1.0."
  def page_header(assigns) do
    Deprecated.warn(:page_header, "<.page_shell>", "1.0")

    ~H"""
    <div class={Class.merge(["lui-page-header", @class])} {@rest}>
      <div :if={@title} class="lui-page-header-row">
        <div class="lui-page-header-text">
          <h1 class="lui-page-title">{@title}</h1>
          <p :if={@description} class="lui-page-desc">{@description}</p>
        </div>
        <div :if={@actions != []} class="lui-page-header-actions">
          {render_slot(@actions)}
        </div>
      </div>
      {render_slot(@inner_block)}
    </div>
    """
  end

  @doc """
  Vertical stack — one gap for a run of fields, sections, or cards, so a page
  never depends on margin collapsing or host utilities for its rhythm.

      <.stack gap="lg">
        <.card title="Profile">…</.card>
        <.card title="Notifications">…</.card>
      </.stack>
  """
  attr(:gap, :string,
    default: "md",
    values: ~w(sm md lg),
    doc: "Space between children: sm 0.5rem, md 0.75rem, lg 1.25rem."
  )

  attr(:class, :any, default: nil, doc: "Extra classes merged onto the root element.")
  attr(:rest, :global, doc: "Arbitrary HTML/`phx-*` attributes passed through.")
  slot(:inner_block, required: true, doc: "Stacked children.")

  def stack(assigns) do
    ~H"""
    <div class={Class.merge(["lui-stack", @class])} data-gap={@gap} {@rest}>
      {render_slot(@inner_block)}
    </div>
    """
  end
end
