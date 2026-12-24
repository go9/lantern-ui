defmodule LanternUI.SlotTextTest do
  # Text in a slot that comes from the LiveView, and not from the row or the option, changes too.
  # LiveView looks up by the slot's own name whether what is inside it changed.
  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest

  @endpoint LanternUI.TestEndpoint

  defmodule Live do
    use Phoenix.LiveView
    use LanternUI
    use LanternUI.Agent

    def mount(_params, %{"part" => part}, socket),
      do: {:ok, assign(socket, part: part, word: "Before")}

    def handle_event("change", _params, socket), do: {:noreply, assign(socket, word: "After")}

    def render(assigns) do
      ~H"""
      <button id="change" phx-click="change">Change</button>
      <div id="part">{part(assigns)}</div>
      """
    end

    defp part(%{part: "data_table"} = assigns) do
      ~H"""
      <.data_table id="orders" rows={[%{id: 1}]} meta={%{}} path="/">
        <:col :let={row} label="Order">{row.id}</:col>
        <:stacked>{@word}</:stacked>
      </.data_table>
      """
    end

    defp part(%{part: "log_line"} = assigns) do
      ~H"""
      <.log_view id="log">
        <.log_line id="line">{@word}</.log_line>
      </.log_view>
      """
    end

    defp part(%{part: "select"} = assigns) do
      ~H"""
      <.select id="role" name="role" options={["admin", "member"]} aria-label="Role">
        <:option :let={option}>{option.label} {@word}</:option>
      </.select>
      """
    end

    defp part(%{part: "model_picker"} = assigns) do
      ~H"""
      <.model_picker id="models" value="small" on_change="model">
        <:model value="small">Small {@word}</:model>
        <:model value="large">Large {@word}</:model>
      </.model_picker>
      """
    end

    defp part(%{part: "sidebar_nav"} = assigns) do
      ~H"""
      <.sidebar_nav id="places">
        <:item label="Inbox" navigate="/inbox">{@word}</:item>
        <:chat label="Refunds" navigate="/chats/1">{@word}</:chat>
      </.sidebar_nav>
      """
    end
  end

  for {part, places} <- [data_table: 1, log_line: 1, select: 2, model_picker: 3, sidebar_nav: 2] do
    test "#{part} shows the new text" do
      {:ok, view, html} =
        live_isolated(Phoenix.ConnTest.build_conn(), Live,
          session: %{"part" => "#{unquote(part)}"}
        )

      assert length(String.split(html, "Before")) - 1 == unquote(places)
      html = view |> element("#change") |> render_click()
      refute html =~ "Before"
      assert length(String.split(html, "After")) - 1 == unquote(places)
    end
  end
end
