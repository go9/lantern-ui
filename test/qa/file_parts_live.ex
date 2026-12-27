defmodule LanternUI.QA.SlowWriter do
  @moduledoc false
  # A slow line: the page itself stays quick.
  @behaviour Phoenix.LiveView.UploadWriter
  def init(_opts), do: {:ok, nil}
  def meta(_state), do: %{}

  def write_chunk(_data, state) do
    Process.sleep(20)
    {:ok, state}
  end

  def close(state, _reason), do: {:ok, state}
end

defmodule LanternUI.QA.FilePartsLive do
  @moduledoc false
  use Phoenix.LiveView
  use LanternUI

  @long "a-name-that-is-much-too-long-for-the-narrow-place-it-has-on-the-screen-of-a-phone.pdf"
  @csv "Item,Price,Note\nTent,\"1,200.00\",\"Says \"\"light\"\"\"\nStove,45.50,\n"
  @markdown "<h1>Returns</h1><p>Send it back within <strong>30 days</strong>.</p><ul><li>Unused</li></ul>"
  @nodes [
    %{id: "web", label: "web", column: "Repositories"},
    %{id: "lone", label: "docs", column: "Repositories"},
    %{id: "app", label: "Shop", column: "Apps"},
    %{id: "worker", label: "Worker", column: "Apps"},
    %{id: "pg", label: "main", column: "Databases and buckets"},
    %{id: "bucket", label: "media", column: "Databases and buckets"}
  ]
  @edges [
    %{source: "web", target: "app"},
    %{source: "app", target: "pg"},
    %{source: "worker", target: "bucket"}
  ]

  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(files: [%{id: 1, name: @long, size: "2 MB"}], new: [], theme: "light", n: 0)
     |> assign(csv: @csv, markdown: @markdown, nodes: @nodes, edges: @edges, long: @long)
     |> allow_upload(:files, upload_options())
     |> allow_upload(:more, upload_options())}
  end

  defp upload_options do
    [
      accept: :any,
      max_entries: 5,
      max_file_size: 3_000_000,
      auto_upload: true,
      chunk_size: 1_000,
      writer: fn _name, _entry, _socket -> {LanternUI.QA.SlowWriter, []} end,
      progress: &progress/3
    ]
  end

  defp progress(_name, %{done?: true} = entry, socket) do
    consume_uploaded_entry(socket, entry, fn _ -> {:ok, nil} end)
    file = %{id: entry.uuid, name: entry.client_name, size: "#{entry.client_size} B"}
    {:noreply, socket |> update(:files, &[file | &1]) |> update(:new, &[file.id | &1])}
  end

  defp progress(_name, _entry, socket), do: {:noreply, socket}

  def handle_event("cancel", %{"ref" => ref}, socket),
    do: {:noreply, cancel_upload(socket, :files, ref)}

  def handle_event("cancel-more", %{"ref" => ref}, socket),
    do: {:noreply, cancel_upload(socket, :more, ref)}

  def handle_event("tick", _params, socket), do: {:noreply, update(socket, :n, &(&1 + 1))}

  def handle_event("theme", %{"theme" => theme}, socket),
    do: {:noreply, assign(socket, theme: theme)}

  def handle_event(_event, _params, socket), do: {:noreply, socket}

  def render(assigns) do
    ~H"""
    <main style="max-width: 70rem; margin: auto; padding: 1rem; display: grid; grid-template-columns: minmax(0, 1fr); gap: 2rem">
      <form id="files-form" phx-change="validate"></form>
      <.button id="tick" phx-click="tick">Patch {@n}</.button>
      <.file_upload
        id="drop"
        variant="wrap"
        list={false}
        form="files-form"
        upload={@uploads.files}
        on_cancel="cancel"
      >
        <.table id="files" narrow="stack">
          <.table_head>
            <:col>Name</:col>
            <:col>Changed</:col>
            <:col numeric>Size</:col>
          </.table_head>
          <.table_body>
            <.upload_rows upload={@uploads.files} on_cancel="cancel" />
            <.table_row
              :for={file <- @files}
              id={"file-#{file.id}"}
              arrived={file.id in @new}
              href="#"
            >
              <:cell truncate>{file.name}</:cell>
              <:cell>Today</:cell>
              <:cell numeric>{file.size}</:cell>
            </.table_row>
          </.table_body>
        </.table>
      </.file_upload>

      <.file_upload
        id="drop-more"
        variant="wrap"
        list={false}
        form="files-form"
        upload={@uploads.more}
        on_cancel="cancel-more"
      >
        <.data_table
          id="data"
          rows={@files}
          meta={%{params: %{}, flop: %{}, page_size: 10, total_count: length(@files)}}
          path="/file_parts"
          row_arrived={&(&1.id in @new)}
        >
          <:first_rows :if={@uploads.more.entries != []}>
            <.upload_rows upload={@uploads.more} on_cancel="cancel-more" offset={1} />
          </:first_rows>
          <:bulk_action label="Delete" event="delete" />
          <:col :let={file} label="Name" main>{file.name}</:col>
          <:col :let={file} label="Size" numeric>{file.size}</:col>
        </.data_table>
      </.file_upload>

      <form id="themes" phx-change="theme">
        <.radio name="theme" value={@theme} variant="pictures" label="Theme">
          <:radio value="light" label="Light">
            <div style="background: white"></div>
          </:radio>
          <:radio value="dark" label="Dark" description="For the evening">
            <div style="background: black"></div>
          </:radio>
          <:radio value="system" label="Same as your computer" disabled>
            <img src="/qa-thumbnail.svg" alt="" />
          </:radio>
        </.radio>
      </form>

      <.flow_canvas id="flow" label="What runs" nodes={@nodes} edges={@edges} />
      <.flow_canvas
        id="flow-down"
        label="What runs, down"
        nodes={@nodes}
        edges={@edges}
        direction="down"
      />

      <.file_preview id="picture" name="tents.svg" src="/qa-thumbnail.svg" />
      <.file_preview id="csv" name="prices.csv" text={@csv} />
      <.file_preview id="markdown" name="guide.md">{Phoenix.HTML.raw(@markdown)}</.file_preview>
      <.file_preview id="text" name="notes.txt" text={String.duplicate(@long, 5)} />
      <.file_preview id="pdf" name="catalogue.pdf" src="/file_parts.pdf" />
      <.file_preview id="none" name="backup.zip" />
    </main>
    """
  end
end
