defmodule LanternUI.QA.PagePartsLive do
  @moduledoc false
  use Phoenix.LiveView
  use LanternUI
  use LanternUI.Agent

  @long "A value that is much too long for the narrow place that it has on the screen of a phone"
  @asks for id <- 1..4,
            do: %{id: id, title: "Merge change #{id}?", why: "Nothing merges without your OK."}

  def mount(_params, _session, socket) do
    {:ok,
     assign(socket,
       open: nil,
       saved: nil,
       error: nil,
       name: "Acme",
       asks: @asks,
       long: @long,
       n: 0
     )}
  end

  def handle_event("open", %{"what" => what}, socket),
    do: {:noreply, assign(socket, open: what, error: nil)}

  def handle_event("cancel", _params, socket), do: {:noreply, assign(socket, open: nil)}
  def handle_event("tick", _params, socket), do: {:noreply, update(socket, :n, &(&1 + 1))}

  def handle_event("delete", %{"confirm" => name}, socket) do
    if socket.assigns.n > 0,
      do: {:noreply, assign(socket, open: nil)},
      else: {:noreply, assign(socket, error: "#{name} still has apps.", n: 1)}
  end

  def handle_event("create", _params, socket),
    do: {:noreply, socket |> assign(open: nil) |> LanternUI.show_secret("key", "sk_live_51H8")}

  def handle_event("reveal", _params, socket),
    do: {:noreply, LanternUI.show_secret(socket, "inside-key", "sk_live_51H8")}

  def handle_event("save", %{"setting" => name} = params, socket),
    do: {:noreply, assign(socket, saved: name, name: params["name"] || socket.assigns.name)}

  def handle_event("answer", %{"id" => id}, socket),
    do: {:noreply, update(socket, :asks, &Enum.reject(&1, fn ask -> ask.id == id end))}

  def handle_event(_event, _params, socket), do: {:noreply, socket}

  def render(assigns) do
    ~H"""
    <div style="display: grid; gap: 2rem; padding: 1rem">
      <.agent_asks id="asks" variant="block" title={"#{length(@asks)} things need you"}>
        <:actions><.button size="sm" variant="ghost">Show all</.button></:actions>
        <:ask :for={ask <- @asks} id={ask.id} title={ask.title}>
          <.agent_ask
            id={"ask-#{ask.id}"}
            variant="plain"
            title={ask.title}
            submit_label="Merge"
            decline={false}
            on_submit={Phoenix.LiveView.JS.push("answer", value: %{id: ask.id})}
          >
            {ask.why}
            <:actions><.button size="sm" variant="ghost">Open it</.button></:actions>
          </.agent_ask>
        </:ask>
      </.agent_asks>

      <div id="steps">
        <.steps size="lg" label="Domain">
          <:step title="Yours" description="Since October" state="done" />
          <:step title="App" description="depot-web answers on it" state="current" />
          <:step title="Mail" description="2 records are missing" state="waiting">
            <.button size="sm">Check now</.button>
          </:step>
          <:step title="Backup" description={@long} state="failed" />
        </.steps>
      </div>

      <div id="new">
        <.button id="open-new" phx-click="open" phx-value-what="new">New key</.button>
        <.inline_form
          :if={@open == "new"}
          id="new-form"
          title="New key."
          description="It can read everything in Acme."
          submit_label="Create"
          on_submit="create"
          on_cancel="cancel"
        >
          <.input name="name" value="" label="Name" />
          <.select
            id="ends"
            name="ends"
            value="30"
            label="Ends"
            options={[{"In 30 days", "30"}, {"Never", "never"}]}
          />
        </.inline_form>
        <.inline_secret id="key" title="Copy your new key.">
          You will not see it again.
        </.inline_secret>
      </div>

      <.settings_table id="settings">
        <.setting_row for="name" label="Name" on_change="save" saved={@saved == "name"}>
          <.input id="name" name="name" value={@name} phx-debounce="blur" />
        </.setting_row>
        <.setting_row label="Address">acme.example.com</.setting_row>
        <.setting_row
          for="two"
          label="Everyone signs in with two steps"
          description="Others set it up at their next visit."
          on_change="save"
          saved={@saved == "two"}
        >
          <.switch id="two" name="two" />
        </.setting_row>
        <.setting_row label="Disk">
          <.meter value={81} high={90} optimum={0} target={85} quiet label="Disk" />
        </.setting_row>
        <.setting_row id="row-delete" label="Website">
          12 tickets
          <:actions>
            <.button id="open-delete" size="sm" phx-click="open" phx-value-what="delete">Delete</.button>
          </:actions>
          <:detail :if={@open == "delete"}>
            <.inline_form
              id="delete"
              title="Delete Website?"
              description="Its 12 tickets are deleted too. This cannot be undone."
              confirm="Website"
              error={@error}
              submit_label="Delete"
              color="danger"
              on_submit="delete"
              on_cancel="cancel"
            />
          </:detail>
        </.setting_row>
      </.settings_table>

      <.table id="kinds">
        <.table_head>
          <:col>Name</:col>
          <:col>State</:col>
          <:col>Note</:col>
          <:col>Model</:col>
        </.table_head>
        <.table_body title="Delete these first">
          <.table_row>
            <:cell>Apps</:cell>
            <:cell>
              <.steps size="sm" label="App">
                <:step state="done">Built</:step>
                <:step state="waiting">Mail</:step>
                <:step>Live</:step>
              </.steps>
            </:cell>
            <:cell label="Note">{@long}</:cell>
            <:cell>
              <.select
                id="model"
                name="model"
                value="a"
                variant="text"
                wide_list
                aria-label="Model"
                options={[{"Small", "a"}, {"A model with a name that is long", "b"}]}
              />
            </:cell>
          </.table_row>
        </.table_body>
        <.table_body title="Goes with it">
          <.table_row>
            <:cell>Members</:cell>
            <:cell>
              <.status_dot icon="user" color="warning" description="with production">
                Shared
              </.status_dot>
            </:cell>
            <:cell label="Note">Short</:cell>
            <:cell>None</:cell>
          </.table_row>
        </.table_body>
      </.table>

      <.modal id="around" title="Around">
        <.inline_form id="inside" title="Sure?" on_submit="tick" on_cancel="tick" />
        <.button id="reveal" phx-click="reveal">New key</.button>
        <.inline_secret id="inside-key" title="Copy your new key." />
      </.modal>
      <.button id="open-around" phx-click={LanternUI.open("around")}>Open</.button>
      <output id="n">{@n}</output>
    </div>
    """
  end
end
