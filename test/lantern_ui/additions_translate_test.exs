defmodule LanternUI.AdditionsTranslateTest do
  # The translator is global.
  use ExUnit.Case, async: false

  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]
  use Phoenix.Component
  use LanternUI

  alias Phoenix.LiveView.UploadConfig
  alias Phoenix.LiveView.UploadEntry

  # Keeps the places for values, such as %{name}.
  def shout(text),
    do: Regex.replace(~r/%\{\w+\}|[^%]+/, text, &if(&1 =~ "%{", do: &1, else: String.upcase(&1)))

  setup do
    Application.put_env(:lantern_ui, :translate, {__MODULE__, :shout})
    on_exit(fn -> Application.delete_env(:lantern_ui, :translate) end)
  end

  test "the words of the smaller parts go through `translate`" do
    file = %UploadEntry{ref: "1", upload_ref: "up", client_name: "7.7", client_size: 1}
    errors = [{"1", :external_client_failure}, {"up", :too_many_files}]
    upload = %UploadConfig{name: :f, ref: "up", accept: :any, max_entries: 2}
    assigns = %{upload: %{upload | entries: [file], errors: errors}}

    html =
      rendered_to_string(~H"""
      <.copy_button value="1">2</.copy_button>
      <.copy_field value="1" label="3" secret />
      <.tags_input name="t" value={["4"]} />
      <.file_upload upload={@upload} on_cancel="x" />
      <.filter_bar on_change="x">
        <:filter key="1" label="2" options={["3"]} value="3" />
      </.filter_bar>
      <.gantt
        id="g"
        label="1"
        now={~U[2026-12-01 12:00:00Z]}
        from={~U[2026-12-01 10:00:00Z]}
        marks={[%{at: ~U[2026-12-01 11:00:00Z]}]}
      >
        <.gantt_heading>1</.gantt_heading>
      </.gantt>
      <.setting for="s" label="5" on_change="x" saved>6</.setting>
      <.alert_dialog id="d" confirm="7" on_confirm="x">
        <:title>8</:title>
        <:description>9</:description>
        <:cancel>0</:cancel>
        <:actions>0</:actions>
      </.alert_dialog>
      """)

    doc = Floki.parse_document!(html)

    names =
      ~w(aria-label placeholder data-placeholder data-now-text data-zoom-text data-copied-text data-failed-text data-added data-removed data-there)

    words = [
      Floki.text(doc, sep: " ") | Enum.flat_map(names, &Floki.attribute(doc, "[#{&1}]", &1))
    ]

    english =
      words
      |> Enum.join(" ")
      |> String.replace(~r/%\{\w+\}/, "")
      |> then(&Regex.scan(~r/[a-z]{2,}/, &1))

    assert english == []
    assert Floki.attribute(doc, "li button", "aria-label") |> hd() == "REMOVE 4"
  end
end
