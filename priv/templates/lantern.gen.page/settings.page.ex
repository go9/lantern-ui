defmodule <%= @module %> do
  use <%= @web %>, :live_view
<%= @imports %>
  @areas %{"general" => "General", "notifications" => "Notifications"}

  @impl true
  def mount(_params, _session, socket) do
    {:ok, socket |> assign(page_title: "<%= @title %>", saved: get_settings()) |> assign_form(%{})}
  end

  # The open area is in the address: `<%= @path %>?area=notifications`.
  @impl true
  def handle_params(params, _uri, socket) do
    area = if Map.has_key?(@areas, params["area"]), do: params["area"], else: "general"
    {:noreply, socket |> assign(area: area) |> assign_form(%{})}
  end

  @impl true
  def handle_event("change", %{"settings" => params}, socket) do
    {:noreply, assign_form(socket, params, :validate)}
  end

  def handle_event("save", %{"settings" => params}, socket) do
    case Ecto.Changeset.apply_action(changeset(socket.assigns.saved, params), :update) do
      {:ok, settings} ->
        {:noreply,
         socket
         |> assign(saved: settings)
         |> assign_form(%{})
         |> LanternUI.send_toast(:success, "Settings saved.")}

      {:error, changeset} ->
        {:noreply, assign(socket, form: to_form(changeset, as: :settings))}
    end
  end

  def handle_event("delete", _params, socket) do
    {:noreply, LanternUI.send_toast(socket, :info, "This is where the workspace is deleted.")}
  end

  # Save is on only while the form differs from what is saved.
  defp assign_form(socket, params, action \\ nil) do
    changeset = changeset(socket.assigns.saved, params)

    assign(socket,
      dirty: changeset.changes != %{} or changeset.errors != [],
      form: to_form(changeset, as: :settings, action: action)
    )
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash}<%= @current %>>
      <.page_shell id="<%= @id %>-page" title="<%= @title %>" layout="strip">
        <.settings_page layout="stacked">
          <:nav patch={~p"<%= @path %>"} active={@area == "general"}>General</:nav>
          <:nav patch={~p"<%= @path %>?area=notifications"} active={@area == "notifications"}>
            Notifications
          </:nav>

          <.settings_form
            :if={@area == "general"}
            id="general"
            for={@form}
            title="Workspace"
            description="People see this on every page and invoice."
            dirty={@dirty}
            phx-change="change"
            phx-submit="save"
          >
            <.input field={@form[:name]} label="Name" />
            <.input field={@form[:email]} type="email" label="Contact email" />
          </.settings_form>

          <.danger_zone :if={@area == "general"}>
            <.danger_zone_item
              title="Delete the workspace"
              description="Removes every record. This cannot be undone."
            >
              <:action>
                <.button color="danger" phx-click={LanternUI.open_dialog("delete-dialog")}>
                  Delete
                </.button>
              </:action>
            </.danger_zone_item>
          </.danger_zone>

          <.settings_form
            :if={@area == "notifications"}
            id="notifications"
            for={@form}
            title="Email"
            description="Sent to the contact email."
            dirty={@dirty}
            phx-change="change"
            phx-submit="save"
          >
            <.switch field={@form[:mentions]} label="When someone mentions me" />
            <.switch field={@form[:weekly_digest]} label="A summary every Monday" />
          </.settings_form>
        </.settings_page>

        <.alert_dialog id="delete-dialog">
          <:title>Delete the workspace?</:title>
          <:description>Every record goes with it. This cannot be undone.</:description>
          <:cancel>
            <.button phx-click={LanternUI.close_dialog("delete-dialog")}>Cancel</.button>
          </:cancel>
          <:action>
            <.button
              variant="solid"
              color="danger"
              phx-click={LanternUI.close_dialog("delete-dialog") |> JS.push("delete")}
            >
              Delete
            </.button>
          </:action>
        </.alert_dialog>
      </.page_shell>
    </Layouts.app>
    """
  end

  # Sample data, to replace with a schema and your context.
  @types %{name: :string, email: :string, mentions: :boolean, weekly_digest: :boolean}

  defp get_settings do
    %{name: "Acme", email: "team@acme.example", mentions: true, weekly_digest: false}
  end

  defp changeset(settings, params) do
    {settings, @types}
    |> Ecto.Changeset.cast(params, Map.keys(@types))
    |> Ecto.Changeset.validate_required([:name, :email])
    |> Ecto.Changeset.validate_format(:email, ~r/@/, message: "must have an @ sign")
  end
end
