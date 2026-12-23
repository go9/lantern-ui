defmodule <%= @module %> do
  use <%= @web %>, :live_view
<%= @imports %>
  @impl true
  def mount(_params, _session, socket), do: {:ok, socket}

  # The record comes first; what is slow loads after the page is there.
  @impl true
  def handle_params(%{"id" => id}, _uri, socket) do
    record = get_record(id)

    {:noreply,
     socket
     |> assign(record: record, page_title: if(record, do: record.name, else: "Not found"))
     |> load_activity()}
  end

  @impl true
  def handle_event("retry", _params, socket), do: {:noreply, load_activity(socket)}

  def handle_event("archive", _params, socket) do
    {:noreply,
     socket
     |> put_flash(:info, "#{socket.assigns.record.name} is archived.")
     |> push_navigate(to: ~p"<%= @path %>")}
  end

  defp load_activity(%{assigns: %{record: nil}} = socket), do: socket

  defp load_activity(%{assigns: %{record: record}} = socket) do
    assign_async(socket, :activity, fn -> {:ok, %{activity: list_activity(record)}} end)
  end

  @impl true
  def render(%{record: nil} = assigns) do
    ~H"""
    <Layouts.app flash={@flash}<%= @current %>>
      <.page_shell id="<%= @id %>-detail" title={@page_title} breadcrumbs={crumbs()} layout="strip">
        <.empty_state kind="no_match" title="This page does not exist or was removed">
          <:action><.button navigate={~p"<%= @path %>"}>Back to <%= String.downcase(@title) %></.button></:action>
        </.empty_state>
      </.page_shell>
    </Layouts.app>
    """
  end

  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash}<%= @current %>>
      <.page_shell
        id="<%= @id %>-detail"
        title={@record.name}
        breadcrumbs={crumbs()}
        layout="strip"
        actions={[
          %{
            id: "archive",
            label: "Archive",
            "phx-click": "archive",
            "data-confirm": "Archive #{@record.name}?"
          }
        ]}
      >
        <.detail_layout>
          <.page_section id="about" title="About">
            <p>{@record.about}</p>
          </.page_section>

          <.page_section id="activity" title="Activity">
            <.async_result :let={events} assign={@activity}>
              <:loading><.skeleton label="Loading activity" style="height: 8rem" /></:loading>
              <:failed>
                <.empty_state kind="error" title="The activity did not load">
                  <:action><.button phx-click="retry">Try again</.button></:action>
                </.empty_state>
              </:failed>
              <.timeline :if={events != []}>
                <.timeline_item :for={event <- events} title={event.title} at={event.at} />
              </.timeline>
              <.empty_state :if={events == []} title="No activity yet" />
            </.async_result>
          </.page_section>

          <:rail>
            <.page_section id="details" title="Details">
              <.description_list layout="dense">
                <:item label="Status">
                  <.badge color={status_color(@record.status)}>{@record.status}</.badge>
                </:item>
                <:item label="Owner">{@record.owner}</:item>
                <:item label="Created">
                  {Calendar.strftime(@record.created_on, "%-d %b %Y")}
                </:item>
              </.description_list>
            </.page_section>
          </:rail>
        </.detail_layout>
      </.page_shell>
    </Layouts.app>
    """
  end

  defp status_color("Active"), do: "success"
  defp status_color("Paused"), do: "warning"
  defp status_color(_), do: "neutral"

  defp crumbs, do: [%{label: "<%= @title %>", navigate: ~p"<%= @path %>"}]

  # Sample data, to replace with your context.
  @names ~w(Aspen Birch Cedar Dogwood Elm Fir Ginkgo Hazel Ivy Juniper Larch Maple Oak Pine)

  defp get_record(id) do
    with {number, ""} when number > 0 <- Integer.parse(id),
         name when is_binary(name) <- Enum.at(@names, number - 1) do
      %{
        id: number,
        name: name,
        status: "Active",
        owner: "Ada Lovelace",
        created_on: ~D[2026-01-05],
        about: "What a reader needs to know first, in a sentence or two."
      }
    else
      _ -> nil
    end
  end

  defp list_activity(_record) do
    [
      %{title: "Ada changed the status to Active", at: "20 Jan"},
      %{title: "Grace added a note", at: "12 Jan"},
      %{title: "Ada created it", at: "5 Jan"}
    ]
  end
end
