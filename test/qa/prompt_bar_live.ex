defmodule LanternUI.QA.PromptBarLive do
  @moduledoc false
  # Host page for prompt_bar.mjs. `?delay=700` makes the event slow, `?late=700` its answer,
  # `?upload=120` each part of a file, which without `auto_upload` is `?manual`. `?plain` leaves out the upload and `on_change`, `?size=sm` is the small one. What
  # arrived is kept outside of the LiveView, as in a database.
  use Phoenix.LiveView
  use LanternUI
  use LanternUI.Agent

  defmodule SlowWriter do
    @moduledoc false
    @behaviour Phoenix.LiveView.UploadWriter
    def init(delay), do: {:ok, delay}
    def meta(_delay), do: %{}
    def close(delay, _reason), do: {:ok, delay}

    def write_chunk(_data, delay) do
      Process.sleep(delay)
      {:ok, delay}
    end
  end

  def mount(params, _session, socket) do
    [delay, late, upload_delay] =
      for name <- ~w(delay late upload), do: String.to_integer(params[name] || "0")

    {:ok,
     socket
     |> assign(page: params["page"], delay: delay, late: late, plain: params["plain"] != nil)
     |> assign(size: params["size"], value: nil, error: nil, typed: nil, streaming: false)
     |> assign(sources: ~w(Sales Sonar Mail), model: "450")
     |> arrived()
     |> allow_upload(:files,
       accept: :any,
       max_entries: 2,
       max_file_size: 60_000,
       chunk_size: 10_000,
       auto_upload: params["manual"] == nil,
       writer: fn _, _, _ -> {SlowWriter, upload_delay} end
     )}
  end

  def handle_event("send", %{"text" => text, "message_id" => id}, socket) do
    if text == "crash", do: raise("as asked")
    Process.sleep(socket.assigns.delay)

    if text =~ "refuse" do
      {:noreply, assign(socket, error: "Not now.")}
    else
      files =
        consume_uploaded_entries(socket, :files, fn _, entry -> {:ok, entry.client_name} end)

      message = %{text: text, id: id, files: files}
      Application.put_env(:lantern_ui, key(socket), arrivals(socket) ++ [message])
      Process.sleep(socket.assigns.late)
      {:noreply, socket |> assign(error: nil) |> arrived()}
    end
  end

  def handle_event("typed", params, socket), do: {:noreply, assign(socket, typed: params["text"])}

  def handle_event("remove", %{"ref" => ref}, socket),
    do: {:noreply, cancel_upload(socket, :files, ref)}

  def handle_event("value", params, socket), do: {:noreply, assign(socket, value: params["to"])}
  def handle_event("model", %{"model" => id}, socket), do: {:noreply, assign(socket, model: id)}

  def handle_event("sources", %{"to" => to}, socket),
    do: {:noreply, assign(socket, sources: String.split(to))}

  defp key(socket), do: {__MODULE__, socket.assigns.page}
  defp arrivals(socket), do: Application.get_env(:lantern_ui, key(socket), [])
  defp arrived(socket), do: assign(socket, got: Jason.encode!(arrivals(socket)))

  def render(assigns) do
    ~H"""
    <button :for={to <- [nil, "First idea", "Second idea"]} phx-click="value" phx-value-to={to}>
      {to || "none"}
    </button>
    <button :for={to <- ["Sales Mail", "Mail"]} phx-click="sources" phx-value-to={to}>{to}</button>
    <button id="elsewhere">Elsewhere</button>
    <output id="got">{@got}</output>
    <output id="typed">{@typed}</output>
    <main style="padding: 20rem 1rem 1rem">
      <.prompt_bar
        id="p"
        size={@size}
        on_send="send"
        on_change={!@plain && "typed"}
        upload={!@plain && @uploads.files}
        on_remove="remove"
        value={@value}
        error={@error}
      >
        <:above>
          <.prompt_file name="a.pdf" error={"broken:" <> String.duplicate("x", 200)} />
        </:above>
        <:source :for={name <- @sources} name={name} />
        <:tools>
          <.model_picker id="models" value={@model} on_change="model" search>
            <:model :for={n <- 1..500} value={"#{n}"}>Model {n}</:model>
          </.model_picker>
          <button :if={@size == "sm"} type="button" id="plain">Plain</button>
        </:tools>
        <:action :if={@size != "sm"} value="later">Send later</:action>
      </.prompt_bar>
      <.search id="search" limit={500}>
        <:result :for={n <- 1..500}>Result {n}</:result>
      </.search>
    </main>
    """
  end
end
