defmodule LanternUI.Components.FileUpload do
  @moduledoc """
  A drop area and a row per file, for an upload from `Phoenix.LiveView.allow_upload/3`.

  People drop files on it, choose them, or paste them on the page. A paste in a text field counts
  only when that field is in the same form. With more areas on a page, a paste goes to the one
  people are at, or else to the first. A row shows the picture, how far its file is and what went
  wrong. After a broken connection, one button tries the same file again.
  """
  use Phoenix.Component

  alias LanternUI.Class
  alias LanternUI.Components.Button
  alias LanternUI.Components.Form
  alias LanternUI.Components.Icon
  alias LanternUI.Components.Progress
  alias LanternUI.Shared

  @doc """
  Goes in a form with a `phx-change`, as `live_file_input` does:

      <.form for={@form} phx-change="validate" phx-submit="save">
        <.file_upload upload={@uploads.photos} on_cancel="cancel-upload" label="Photos" />
      </.form>

  `on_cancel` gets the ref of the file in `"ref"`:

      def handle_event("cancel-upload", %{"ref" => ref}, socket) do
        {:noreply, cancel_upload(socket, :photos, ref)}
      end

  It sends that event before it tries a file again too. That works for uploads to another server
  (`:external`) and for a writer that failed.

  Give your own texts for errors, also for those of a `:validator`:

      <.file_upload
        upload={@uploads.photos}
        on_cancel="cancel-upload"
        error_text={&if(&1 == :too_large, do: "Choose a photo under 8 MB.")}
      />

  To make a whole list take files, put it inside with `variant="wrap"`. It shows where to drop only
  while files are over it. A button anywhere on the page opens the dialog to choose:

      <form id="files-form" phx-change="validate"></form>
      <.button phx-click={JS.dispatch("click", to: "#\#{@uploads.photos.ref}")}>Upload</.button>
      <.file_upload variant="wrap" form="files-form" upload={@uploads.photos} on_cancel="cancel-upload">
        <.table>…</.table>
      </.file_upload>

  Files on their way can be rows of that table, with `list={false}` here and `upload_rows/1` there.

  ### Straight to your storage

  Lantern has an uploader that sends each file with a `PUT` to an address your server signed, such as
  one of S3. Name it where the page starts:

      import LanternHooks, { LanternPut } from "../../deps/lantern_ui/priv/static/lantern_ui_hooks.js"
      new LiveSocket("/live", Socket, { hooks: LanternHooks, uploaders: { LanternPut } })

  and give the address in `allow_upload(:photos, external: &sign/2, …)`. `headers` can stay out:

      defp sign(entry, socket) do
        url = MyStorage.signed_url(:put, entry.uuid)
        {:ok, %{uploader: "LanternPut", url: url, headers: %{"content-type" => entry.client_type}}, socket}
      end

  A refused file has the error `:external_client_failure`. When the storage does not allow your site
  (CORS), the console of the browser says so.
  """
  attr(:upload, Phoenix.LiveView.UploadConfig, required: true, doc: "One of `@uploads`.")

  attr(:on_cancel, :any,
    required: true,
    doc: "Event name, or a `JS.push/2`, for the button that takes a file away."
  )

  attr(:variant, :string,
    default: "area",
    values: ~w(area button wrap),
    doc:
      "`button` is only a button, for one more picture or a new logo. `wrap` goes around your own " <>
        "content, such as a list of files."
  )

  attr(:form, :string,
    default: nil,
    doc: "Id of the form of the upload, when it cannot be around the area."
  )

  attr(:id, :string, default: nil, doc: "DOM id. From the upload, when left out.")
  attr(:label, :string, default: nil, doc: "Label above the area.")

  attr(:help_text, :string,
    default: nil,
    doc: "Line in the area. The types and size of `allow_upload/3`, when left out."
  )

  attr(:error_text, :any,
    default: nil,
    doc: "Function from an error, such as `:too_large`, to text. On `nil` the own text shows."
  )

  attr(:list, :boolean,
    default: true,
    doc: "`false` leaves out the list of files, for a page that shows them with `upload_rows/1`."
  )

  attr(:disabled, :boolean, default: false, doc: "Takes no more files.")
  attr(:class, :any, default: nil, doc: "Extra classes.")
  attr(:rest, :global, doc: "HTML and `phx-*` attributes.")
  slot(:inner_block, doc: "Text in the area or on the button, or the content of `wrap`.")

  def file_upload(assigns) do
    upload = assigns.upload
    text = &error_text(&1, assigns.error_text)

    assigns =
      assign(assigns,
        files: files(upload),
        errors: upload |> upload_errors() |> Enum.map(text),
        text: text
      )

    ~H"""
    <div
      id={@id || "#{@upload.ref}-upload"}
      class={Class.merge(["lui-field lui-file-upload", @class])}
      phx-hook="LanternFileUpload"
      phx-drop-target={!@disabled && @upload.ref}
      tabindex={@variant == "wrap" && "-1"}
      {@rest}
    >
      <Form.label :if={@label} for={@upload.ref}>{@label}</Form.label>
      <label :if={@variant == "button"} class="lui-btn" data-variant="outline" data-size="sm">
        <.live_file_input upload={@upload} form={@form} class="lui-sr-only" disabled={@disabled} />
        <Icon.icon name="arrow-up-tray" />
        {render_slot(@inner_block) || Shared.translate("Upload")}
      </label>
      <div :if={@variant == "wrap"} class="lui-file-upload-wrap">
        <.live_file_input upload={@upload} form={@form} hidden disabled={@disabled} />
        {render_slot(@inner_block)}
        <div class="lui-file-upload-over" aria-hidden="true">
          {Shared.translate("Drop to upload")}
        </div>
      </div>
      <label :if={@variant not in ~w(button wrap)} class="lui-drop-zone">
        <.live_file_input upload={@upload} form={@form} class="lui-sr-only" disabled={@disabled} />
        <Icon.icon name="arrow-up-tray" class="lui-drop-zone-icon" />
        <span class="lui-drop-zone-label">
          {render_slot(@inner_block) || prompt(@upload)}
          <span class="lui-help">{@help_text || limits(@upload)}</span>
        </span>
      </label>
      <Form.error :for={error <- @errors}>{error}</Form.error>
      <ul :if={@files != [] and @list != false} aria-label={@label || Shared.translate("Files")}>
        <li :for={{entry, errors} <- @files} :key={entry.ref} id={"#{@upload.ref}-#{entry.ref}"}>
          <%!-- The name is beside it. `alt` is not among its attributes. --%>
          <.live_img_preview :if={image?(entry)} entry={entry} {[alt: ""]} />
          <Icon.icon :if={entry.done?} name="check-circle" />
          <Icon.icon :if={!entry.done? && !image?(entry)} name="document" />
          <div>
            <span title={entry.client_name}>{entry.client_name}</span>
            <Form.error :for={error <- errors}>{@text.(error)}</Form.error>
            <Progress.progress
              :if={errors == [] and entry.progress in 1..99}
              value={entry.progress}
              label={Shared.translate("Upload of %{file}", file: entry.client_name)}
              size="sm"
            />
          </div>
          <span class="lui-help">
            {if errors == [] and entry.progress in 1..99,
              do: "#{entry.progress}%",
              else: size(entry.client_size)}
          </span>
          <.buttons entry={entry} errors={errors} stop={false} on_cancel={@on_cancel} />
        </li>
      </ul>
      <span class="lui-sr-only" role="status">{status(@files, @errors, @text)}</span>
    </div>
    """
  end

  @doc """
  The files of an upload as rows of your own table, above the files that are there already. They go
  inside a `file_upload` with `variant="wrap"`, which takes the files and tries one again:

      <.file_upload
        variant="wrap"
        list={false}
        form="files-form"
        upload={@uploads.files}
        on_cancel="cancel-upload"
      >
        <.table>
          <.table_head>
            <:col>Name</:col>
            <:col>Size</:col>
          </.table_head>
          <.table_body>
            <.upload_rows upload={@uploads.files} on_cancel="cancel-upload" />
            <.table_row :for={file <- @files} arrived={file.id in @new}>
              <:cell>{file.name}</:cell>
              <:cell>{file.size}</:cell>
            </.table_row>
          </.table_body>
        </.table>
      </.file_upload>

  A row fills a ring, and has a button to stop. One that broke off says why and stays, with a button
  to try again. When you consume the file its row goes away: show the file itself, with `arrived`
  of `table_row`. In a `data_table` they go in `:first_rows`.
  """
  attr(:upload, Phoenix.LiveView.UploadConfig, required: true, doc: "One of `@uploads`.")

  attr(:on_cancel, :any,
    required: true,
    doc: "Event name, or a `JS.push/2`, as in `file_upload`."
  )

  attr(:error_text, :any, default: nil, doc: "As in `file_upload`.")

  attr(:offset, :integer,
    default: 0,
    doc: "Columns before the one with the names, such as 1 for checkboxes."
  )

  attr(:class, :any, default: nil, doc: "Extra classes for each row.")
  attr(:rest, :global, doc: "HTML attributes for each row.")

  def upload_rows(assigns) do
    ~H"""
    <tr
      :for={{entry, errors} <- files(@upload)}
      :key={entry.ref}
      id={"#{@upload.ref}-#{entry.ref}-row"}
      class={Class.merge(["lui-tr lui-tr-upload", @class])}
      role="row"
      {@rest}
    >
      <td :if={(@offset || 0) > 0} class="lui-td" role="cell" colspan={@offset} aria-hidden="true">
      </td>
      <td class="lui-td" role="cell" colspan="100" data-main>
        <div>
          <Icon.icon :if={entry.done?} name="check-circle" />
          <Progress.progress
            :if={!entry.done?}
            shape="ring"
            size="sm"
            value={entry.progress}
            color={if errors == [], do: "primary", else: "danger"}
            label={Shared.translate("Upload of %{file}", file: entry.client_name)}
          />
          <span class="lui-tr-upload-name" title={entry.client_name}>{entry.client_name}</span>
          <Form.error :for={error <- errors}>{error_text(error, @error_text)}</Form.error>
          <span :if={errors == []} class="lui-help">
            {if entry.progress in 1..99,
              do:
                Shared.translate("%{percent} of %{size}",
                  percent: "#{entry.progress}%",
                  size: size(entry.client_size)
                ),
              else: size(entry.client_size)}
          </span>
          <.buttons
            entry={entry}
            errors={errors}
            stop={errors == [] and not entry.done?}
            on_cancel={@on_cancel}
          />
        </div>
      </td>
    </tr>
    """
  end

  # Try again, for what broke off on the way, and the button that takes the file away.
  defp buttons(assigns) do
    ~H"""
    <Button.button
      :if={Enum.any?(@errors, &retry?/1)}
      type="button"
      size="sm"
      phx-click={@on_cancel}
      phx-value-ref={@entry.ref}
      data-retry={"#{@entry.client_name}:#{@entry.client_size}:#{@entry.client_last_modified}"}
      aria-label={Shared.translate("Try %{file} again", file: @entry.client_name)}
    >
      {Shared.translate("Try again")}
    </Button.button>
    <Button.button
      type="button"
      variant="ghost"
      size="icon-sm"
      label={
        if @stop,
          do: Shared.translate("Stop %{file}", file: @entry.client_name),
          else: Shared.translate("Remove %{file}", file: @entry.client_name)
      }
      phx-click={@on_cancel}
      phx-value-ref={@entry.ref}
    >
      <Icon.icon name="x-mark" />
    </Button.button>
    """
  end

  defp files(upload), do: for(entry <- upload.entries, do: {entry, upload_errors(upload, entry)})

  defp prompt(%{max_entries: 1}), do: Shared.translate("Drop a file here, or choose one")
  defp prompt(_upload), do: Shared.translate("Drop files here, or choose")

  defp limits(%{accept: accept} = upload) when is_binary(accept) do
    values = [types: types(accept), size: size(upload.max_file_size)]
    Shared.translate("%{types}, up to %{size}", values)
  end

  defp limits(upload), do: Shared.translate("Up to %{size}", size: size(upload.max_file_size))

  defp types(accept) do
    accept
    |> String.split(",", trim: true)
    |> Enum.map_join(", ", &(&1 |> String.trim() |> type()))
  end

  defp type("audio/*"), do: Shared.translate("Audio")
  defp type("image/*"), do: Shared.translate("Images")
  defp type("video/*"), do: Shared.translate("Videos")
  defp type("." <> extension), do: String.upcase(extension)

  defp type(mime) do
    name = mime |> MIME.extensions() |> List.first()
    String.upcase(name || Path.basename(mime))
  end

  defp image?(entry), do: String.starts_with?(entry.client_type || "", "image/")

  defp size(bytes) when bytes < 1000, do: "#{bytes || 0} B"
  defp size(bytes) when bytes < 1_000_000, do: "#{round(bytes / 1000)} KB"

  defp size(bytes) do
    number = :erlang.float_to_binary(bytes / 1_000_000, decimals: 1)
    String.replace_suffix(number, ".0", "") <> " MB"
  end

  defp status([], errors, _text), do: Enum.join(errors, " ")

  defp status(files, errors, text) do
    done = Enum.count(files, fn {entry, _errors} -> entry.done? end)

    broken =
      for {entry, errors} <- files, error <- errors, do: "#{entry.client_name}: #{text.(error)}"

    counted =
      Shared.translate("%{done} of %{all} files uploaded.", done: done, all: length(files))

    Enum.join([counted | errors ++ broken], " ")
  end

  defp retry?(:external_client_failure), do: true
  defp retry?({:writer_failure, _reason}), do: true
  defp retry?(_error), do: false

  defp error_text(error, nil), do: error_text(error)
  defp error_text(error, own), do: own.(error) || error_text(error)

  defp error_text(text) when is_binary(text), do: text
  defp error_text(:too_large), do: Shared.translate("The file is too large.")
  defp error_text(:not_accepted), do: Shared.translate("This type of file is not allowed.")
  defp error_text(:too_many_files), do: Shared.translate("Too many files. Remove some of them.")
  defp error_text(_error), do: Shared.translate("The upload failed.")
end
