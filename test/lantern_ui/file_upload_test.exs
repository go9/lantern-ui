defmodule LanternUI.FileUploadTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]
  import LanternUI.Components.FileUpload

  alias Phoenix.LiveView.UploadConfig
  alias Phoenix.LiveView.UploadEntry

  defp parse(rendered), do: rendered |> rendered_to_string() |> Floki.parse_fragment!()
  defp text(doc, selector), do: doc |> Floki.find(selector) |> Floki.text(sep: " ") |> squish()
  defp squish(text), do: text |> String.split() |> Enum.join(" ")

  defp upload(opts \\ []) do
    config = %UploadConfig{name: :photos, ref: "up", accept: ".jpg,image/*", max_entries: 3}
    struct!(config, opts)
  end

  defp entry(ref, opts \\ []) do
    file = [ref: ref, upload_ref: "up", client_name: "#{ref}.jpg", client_size: 1_500_000]
    struct!(UploadEntry, file ++ opts)
  end

  test "an empty area says what it takes, and is one labelled file input" do
    assigns = %{upload: upload(), nothing: nil}

    doc =
      parse(~H"""
      <.file_upload
        upload={@upload}
        on_cancel="cancel"
        id={@nothing}
        label={@nothing}
        help_text={@nothing}
        error_text={@nothing}
        disabled={@nothing}
        class={@nothing}
      />
      """)

    assert text(doc, ".lui-drop-zone") == "Drop files here, or choose JPG, Images, up to 8 MB"
    assert Floki.attribute(doc, "label input[type=file]", "id") == ["up"]
    assert Floki.attribute(doc, "[phx-drop-target]", "phx-drop-target") == ["up"]
    assert Floki.find(doc, "ul, li, .lui-error") == []
    assert text(doc, "[role=status]") == ""

    assigns = %{upload: upload(accept: :any)}
    doc = parse(~H|<.file_upload upload={@upload} on_cancel="cancel" />|)
    assert text(doc, ".lui-help") == "Up to 8 MB"
  end

  test "as a button it has no area, and is still one file input" do
    assigns = %{upload: upload()}

    doc =
      parse(~H|<.file_upload upload={@upload} on_cancel="c" variant="button">Add</.file_upload>|)

    assert text(doc, "label.lui-btn") == "Add"
    assert Floki.find(doc, ".lui-drop-zone") == []
    assert length(Floki.find(doc, "input[type=file]")) == 1
  end

  test "around a list it adds a hidden input for a form elsewhere, and says where to drop" do
    assigns = %{upload: upload()}

    doc =
      parse(~H"""
      <.file_upload upload={@upload} on_cancel="c" variant="wrap" form="files">
        <p>report.pdf</p>
      </.file_upload>
      """)

    assert [{"input", attrs, _}] = Floki.find(doc, "input[type=file]")
    assert {"form", "files"} in attrs
    assert List.keymember?(attrs, "hidden", 0)
    assert text(doc, ".lui-file-upload-wrap > p") == "report.pdf"
    assert text(doc, ".lui-file-upload-over") == "Drop to upload"
    assert Floki.find(doc, ".lui-drop-zone") == []
  end

  test "disabled takes no files" do
    assigns = %{upload: upload()}
    doc = parse(~H|<.file_upload upload={@upload} on_cancel="cancel" disabled />|)
    assert Floki.attribute(doc, "input[type=file]", "disabled") != []

    for variant <- ~w(button wrap) do
      assigns = Map.put(assigns, :variant, variant)

      doc =
        parse(
          ~H|<.file_upload upload={@upload} on_cancel="c" variant={@variant} disabled>x</.file_upload>|
        )

      assert Floki.attribute(doc, "input[type=file]", "disabled") != [], variant
      assert Floki.attribute(doc, "[phx-drop-target]", "phx-drop-target") == []
    end
  end

  test "rows show progress, and count for a screen reader" do
    entries = [entry("a", progress: 40), entry("b", progress: 100, done?: true), entry("c")]
    assigns = %{upload: upload(entries: entries)}
    doc = parse(~H|<.file_upload upload={@upload} on_cancel="cancel" label="Photos" />|)

    assert text(doc, "#up-a") =~ "a.jpg 40%"
    assert Floki.attribute(doc, "#up-a [role=progressbar]", "aria-valuenow") == ["40"]
    assert text(doc, "#up-b") =~ "b.jpg 1.5 MB"
    assert Floki.find(doc, "#up-b [role=progressbar], #up-c [role=progressbar]") == []
    assert Floki.attribute(doc, "#up-a button", "aria-label") == ["Remove a.jpg"]
    assert Floki.attribute(doc, "#up-a button", "phx-value-ref") == ["a"]
    assert text(doc, "[role=status]") == "1 of 3 files uploaded."
  end

  test "errors have words, and only a broken upload can be tried again" do
    entries = [entry("a", client_last_modified: 7), entry("b"), entry("c")]
    failed = {:writer_failure, :enospc}

    errors = [
      {"a", :external_client_failure},
      {"b", :too_large},
      {"c", failed},
      {"up", :too_many_files}
    ]

    assigns = %{upload: upload(entries: entries, errors: errors)}
    doc = parse(~H|<.file_upload upload={@upload} on_cancel="cancel" />|)

    assert text(doc, "#up-a .lui-error") == "The upload failed."
    assert text(doc, "#up-b .lui-error") == "The file is too large."
    assert Floki.attribute(doc, "[data-retry]", "phx-value-ref") == ["a", "c"]
    assert doc |> Floki.attribute("button", "type") |> Enum.uniq() == ["button"]
    assert Floki.attribute(doc, "#up-a [data-retry]", "data-retry") == ["a.jpg:1500000:7"]
    assert text(doc, ".lui-file-upload > .lui-error") == "Too many files. Remove some of them."
    assert text(doc, "[role=status]") =~ "b.jpg: The file is too large."

    doc =
      parse(~H"""
      <.file_upload
        upload={@upload}
        on_cancel="cancel"
        error_text={&if(&1 == :too_large, do: "Te groot")}
      />
      """)

    assert text(doc, "#up-b .lui-error") == "Te groot"
    assert text(doc, "#up-a .lui-error") == "The upload failed."
  end

  test "types are named the way people see them" do
    word = "application/vnd.openxmlformats-officedocument.wordprocessingml.document"
    assigns = %{upload: upload(accept: "text/plain,#{word},.csv,application/x-own")}
    doc = parse(~H|<.file_upload upload={@upload} on_cancel="cancel" />|)
    assert text(doc, ".lui-help") == "TXT, DOCX, CSV, X-OWN, up to 8 MB"
  end

  test "a picture shows itself, any other file an icon" do
    entries = [entry("a", client_type: "image/png"), entry("b", client_type: "text/plain")]
    assigns = %{upload: upload(entries: entries)}
    doc = parse(~H|<.file_upload upload={@upload} on_cancel="cancel" />|)
    assert Floki.attribute(doc, "#up-a img", "alt") == [""]
    assert Floki.find(doc, "#up-b img, #up-a > svg") == []
    assert length(Floki.find(doc, "#up-b > svg")) == 1
  end
end
