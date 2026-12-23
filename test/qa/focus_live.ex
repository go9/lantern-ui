defmodule LanternUI.QA.FocusLive do
  @moduledoc false
  # Host page for focus.mjs: each dialog has a field with `autofocus`. One of each kind is opened by
  # the browser; the other one is in the page only while the server has it open.
  use Phoenix.LiveView
  use LanternUI

  alias Phoenix.LiveView.JS

  @kinds ~w(modal alert sheet beside command)

  def mount(_params, _session, socket), do: {:ok, assign(socket, kinds: @kinds, open: nil)}

  def handle_event("open", %{"kind" => kind}, socket), do: {:noreply, assign(socket, :open, kind)}
  def handle_event("close", _params, socket), do: {:noreply, assign(socket, :open, nil)}

  def render(assigns) do
    ~H"""
    <button id="first">First</button>
    <div :for={kind <- @kinds}>
      <button id={"open-#{kind}"} phx-click={LanternUI.open(kind)}>{kind}</button>
      <button id={"open-server-#{kind}"} phx-click="open" phx-value-kind={kind}>server {kind}</button>
      <.dialog kind={kind} id={kind} open={false} />
      <.dialog :if={@open == kind} kind={kind} id={"server-#{kind}"} open />
    </div>
    <.dropdown id="menu" label="Menu">
      <.dropdown_button id="open-from-menu" phx-click={LanternUI.open("modal")}>Modal</.dropdown_button>
    </.dropdown>
    """
  end

  defp dialog(%{kind: "modal"} = assigns) do
    ~H"""
    <.modal id={@id} open={@open} on_close={JS.push("close")} title="Modal">
      <.field id={@id} />
    </.modal>
    """
  end

  defp dialog(%{kind: "alert"} = assigns) do
    ~H"""
    <.alert_dialog id={@id} open={@open} on_close={JS.push("close")}>
      <:title>Alert</:title>
      <:description><.field id={@id} /></:description>
      <:cancel><.button>Cancel</.button></:cancel>
      <:actions><.button>Go</.button></:actions>
    </.alert_dialog>
    """
  end

  defp dialog(%{kind: "command"} = assigns) do
    ~H"""
    <.command id={@id} open={@open} label="Command" hotkey={nil} on_search={nil}>
      <:page><button>Back</button><.field id={@id} /></:page>
    </.command>
    """
  end

  defp dialog(assigns) do
    ~H"""
    <.sheet
      id={@id}
      open={@open}
      modal={@kind == "sheet"}
      on_close={JS.push("close")}
      title="Sheet"
    >
      <.field id={@id} />
    </.sheet>
    """
  end

  defp field(assigns), do: ~H|<input id={"#{@id}-field"} aria-label="Name" autofocus />|
end
