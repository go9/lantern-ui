defmodule LanternUI.Components.Page do
  @moduledoc """
  What goes in the body of a page, under the title that `page_shell/1` shows: a width, sections,
  a toolbar and a column at the side. `auth_shell/1` is a whole page without the app around it.

      <.page_shell id="order" title={@order.name} breadcrumbs={@crumbs}>
        <.detail_layout>
          <.page_section id="about" title="About">{@order.about}</.page_section>
          <:rail>
            <.page_section id="details" title="Details">
              <.description_list layout="dense">
                <:item label="Owner">{@order.owner}</:item>
              </.description_list>
            </.page_section>
          </:rail>
        </.detail_layout>
      </.page_shell>

  The widths of `page_container/1` are tokens (`--lui-page-w-*`): `narrow` for a form,
  `default`, `wide` and `full`.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Deprecated

  attr(:width, :string,
    default: "default",
    values: ~w(narrow default wide full),
    doc: "Named max width; `full` removes the cap."
  )

  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")
  slot(:inner_block, required: true, doc: "Page content: toolbar, sections, a form.")

  @doc """
  Gives the body of a page its width, its edges and the space between its parts.

      <.page_container width="narrow">
        <.form for={@form} id="order-form" class="lui-form-stack" phx-submit="save">
          <.input field={@form[:name]} label="Name" />
        </.form>
      </.page_container>
  """
  def page_container(assigns) do
    ~H"""
    <div class={Class.merge(["lui-page-container", @class])} data-page-width={@width} {@rest}>
      {render_slot(@inner_block)}
    </div>
    """
  end

  attr(:title, :string, required: true, doc: "The heading, an `h2`.")
  attr(:lead, :string, default: nil, doc: "One supporting sentence under the title.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")
  slot(:actions, doc: "The page's primary action(s), right-aligned.")

  @doc """
  A title in the body of a page. Deprecated: `page_shell/1` shows the title.

      <.page_heading title="Orders" lead="Everything that has to leave today." />

  Write this instead:

      <.page_shell id="orders" title="Orders" actions={@actions}>…</.page_shell>
  """
  @deprecated "Use the title and the actions of page_shell/1 instead. page_heading/1 is removed in 1.0."
  def page_heading(assigns) do
    Deprecated.warn(:page_heading, "the title and the actions of <.page_shell>", "1.0")

    ~H"""
    <header class={Class.merge(["lui-page-heading", @class])} data-page-heading {@rest}>
      <div class="lui-page-heading-text">
        <h2 class="lui-page-heading-title">{@title}</h2>
        <p :if={@lead} class="lui-page-heading-lead">{@lead}</p>
      </div>
      <div :if={@actions != []} class="lui-page-heading-actions">{render_slot(@actions)}</div>
    </header>
    """
  end

  attr(:title, :string, required: true, doc: "Section heading.")
  attr(:count, :integer, default: nil, doc: "How many it holds, muted after the heading.")

  attr(:size, :string,
    default: "md",
    values: ~w(sm md lg),
    doc:
      "`sm` is a small grey label, for a side column or many short lists. `lg` names what the " <>
        "whole page is about."
  )

  attr(:description, :string, default: nil, doc: "One supporting line.")
  attr(:id, :string, default: nil, doc: "Element id; also labels the section.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")
  slot(:leading, doc: "A logo or an avatar before the heading.")
  slot(:actions, doc: "Quiet actions beside the heading.")
  slot(:inner_block, doc: "The section's content.")

  @doc """
  A part of a page under its own small heading. With an `id`, the heading names the section.

      <.page_section id="people" title="People" description="Who can see this order.">
        <:actions><.button size="sm" phx-click="invite">Invite</.button></:actions>
        <.list_row :for={person <- @people} title={person.name} />
      </.page_section>

      <.page_section size="sm" title="Waiting" count={length(@waiting)}>
        <.list_row :for={order <- @waiting} title={order.name} />
      </.page_section>

  At the top of a page about one app, team or person, with its logo:

      <.page_section size="lg" title={@app.name} description="Reads tables and views.">
        <:leading><.avatar flush><img src={@app.logo_url} alt="" /></.avatar></:leading>
      </.page_section>
  """
  def page_section(assigns) do
    ~H"""
    <section
      id={@id}
      class={Class.merge(["lui-page-section", @class])}
      data-size={@size in ~w(sm lg) && @size}
      aria-labelledby={@id && "#{@id}-title"}
      {@rest}
    >
      <div class="lui-page-section-head">
        <div :if={@leading != []} class="lui-page-section-leading">{render_slot(@leading)}</div>
        <div class="lui-page-section-text">
          <h3 id={@id && "#{@id}-title"} class="lui-page-section-title">
            {@title} <span :if={@count} class="lui-page-section-count">{@count}</span>
          </h3>
          <p :if={@description} class="lui-page-section-desc">{@description}</p>
        </div>
        <div :if={@actions != []} class="lui-page-section-actions">{render_slot(@actions)}</div>
      </div>
      {render_slot(@inner_block)}
    </section>
    """
  end

  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")
  slot(:search, doc: "The search input (a fixed, compact width).")
  slot(:views, doc: "A view toggle (`tabs_list variant=\"segmented\"`).")
  slot(:filters, doc: "Filter controls; keep to one button or chip row.")

  slot(:actions,
    doc: "More controls, at the right. The actions of the page go in `page_shell/1`."
  )

  @doc """
  One row of controls over a list that is not a `data_table/1`, which has its own.

      <.index_toolbar>
        <:search><.input id="q" name="q" type="search" size="sm" aria-label="Search" /></:search>
        <:actions><.button size="sm" phx-click="export">Export</.button></:actions>
      </.index_toolbar>
  """
  def index_toolbar(assigns) do
    ~H"""
    <div class={Class.merge(["lui-index-toolbar", @class])} {@rest}>
      <div :if={@search != []} class="lui-index-toolbar-search">{render_slot(@search)}</div>
      <div :if={@views != []} class="lui-index-toolbar-views">{render_slot(@views)}</div>
      <div :if={@filters != []} class="lui-index-toolbar-filters">{render_slot(@filters)}</div>
      <div :if={@actions != []} class="lui-index-toolbar-actions">{render_slot(@actions)}</div>
    </div>
    """
  end

  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")
  slot(:inner_block, required: true, doc: "Main column: `page_section`s.")
  slot(:rail, doc: "Optional right rail (properties). Stacks under the main column when narrow.")

  @doc """
  A main column, and a narrow one at the side that goes under it on a small screen.

      <.detail_layout>
        <.page_section id="about" title="About">{@order.about}</.page_section>
        <:rail>
          <.page_section id="details" title="Details">Paid on Monday</.page_section>
        </:rail>
      </.detail_layout>
  """
  def detail_layout(assigns) do
    ~H"""
    <div
      class={Class.merge(["lui-detail-layout", @rail != [] && "lui-detail-layout-rail", @class])}
      {@rest}
    >
      <div class="lui-detail-main">{render_slot(@inner_block)}</div>
      <aside :if={@rail != []} class="lui-detail-rail">{render_slot(@rail)}</aside>
    </div>
    """
  end

  attr(:title, :string, required: true, doc: "The page's `h1`.")
  attr(:description, :string, default: nil, doc: "One line under the title.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")
  slot(:logo, doc: "Your mark, above the title.")
  slot(:inner_block, required: true, doc: "The form, or a few links.")
  slot(:footer, doc: "A small line under a rule, such as who is signed in.")

  @doc """
  A whole page without the app around it: a narrow column with your mark, a title and a form.
  For signing in, an invitation, the first steps or a page that was not found. It is the page's
  `<main>`.

      <.auth_shell title="Sign in" description="Use your work email.">
        <:logo><img src="/images/logo.svg" alt="Acme" height="32" /></:logo>
        <.form for={@form} phx-submit="sign-in">
          <.input field={@form[:email]} type="email" label="Email" />
          <.button variant="solid">Continue</.button>
        </.form>
        <:footer>New here? <.link navigate="/register">Create an account</.link></:footer>
      </.auth_shell>
  """
  def auth_shell(assigns) do
    ~H"""
    <main class={Class.merge(["lui-auth-shell", @class])} {@rest}>
      <div class="lui-auth-shell-head">
        <div :if={@logo != []} class="lui-auth-shell-logo">{render_slot(@logo)}</div>
        <h1 class="lui-page-heading-title">{@title}</h1>
        <p :if={@description} class="lui-page-heading-lead">{@description}</p>
      </div>
      {render_slot(@inner_block)}
      <div :if={@footer != []} class="lui-auth-shell-foot">{render_slot(@footer)}</div>
    </main>
    """
  end
end
