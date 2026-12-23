defmodule LanternUI.QA.FoundationLive do
  @moduledoc false
  # Host page for foundation.mjs: shared hook behaviour that only a real browser shows.
  use Phoenix.LiveView
  use LanternUI

  @options [{"Active", "active"}, {"Archived", "archived"}]

  def mount(_params, _session, socket) do
    {:ok,
     assign(socket, options: @options, submitted: nil, controlled: [], accept: true, tick: 0)}
  end

  def handle_event("submit", params, socket),
    do: {:noreply, assign(socket, :submitted, params |> Map.delete("_target") |> inspect())}

  def handle_event("controlled", %{"value" => value}, socket),
    do:
      {:noreply, if(socket.assigns.accept, do: assign(socket, :controlled, value), else: socket)}

  def handle_event("refuse", _params, socket), do: {:noreply, assign(socket, :accept, false)}
  def handle_event("tick", _params, socket), do: {:noreply, update(socket, :tick, &(&1 + 1))}
  def handle_event(_event, _params, socket), do: {:noreply, socket}

  def render(assigns) do
    ~H"""
    <button id="tick" phx-click="tick">Patch {@tick}</button>
    <output id="submitted">{@submitted}</output>

    <form id="live-form" phx-submit="submit">
      <.select id="one" name="one" options={@options} placeholder="Pick" />
      <.select id="many" name="many" options={@options} placeholder="Pick" multiple />
      <button type="submit">Submit</button>
    </form>
    <form id="plain-form">
      <.select id="plain" name="plain" options={@options} placeholder="Pick" />
    </form>
    <.select
      id="controlled"
      name="controlled"
      options={@options}
      value={@controlled}
      placeholder="Pick"
      on_change="controlled"
      controlled
    />
    <.dropdown id="dropdown" label="Dropdown">
      <.dropdown_button>First</.dropdown_button>
    </.dropdown>
    <.menu id="menu" label="Menu">
      <.menu_item>First</.menu_item>
    </.menu>
    <button id="refuse" phx-click="refuse">Refuse changes</button>
    """
  end
end
