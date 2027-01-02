defmodule LanternUI.Agent.PromptBarTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest

  alias LanternUI.Agent.PromptBar

  @endpoint LanternUI.TestEndpoint

  defmodule Live do
    use Phoenix.LiveView
    use LanternUI.Agent

    alias Phoenix.LiveView.JS

    def mount(_params, _session, socket) do
      {:ok,
       socket
       |> assign(error: nil, sent: [], picked: nil)
       |> allow_upload(:files,
         accept: ~w(.txt),
         max_entries: 2,
         max_file_size: 10,
         auto_upload: true
       )}
    end

    def render(assigns) do
      ~H"""
      <.prompt_bar
        id="p"
        on_send="send"
        on_change="typed"
        upload={@uploads.files}
        on_remove="remove"
        error={@error}
      >
        <:source name="Mail" connected={false} on_click={JS.push("source", value: %{is: "mail"})} />
        <:tools>
          <.model_picker
            id="m"
            value={@picked}
            on_change="model"
            levels={[{"High", "high"}]}
            on_level="level"
          >
            <:model value="a">Model A</:model>
          </.model_picker>
        </:tools>
        <:action value="queue">Later</:action>
      </.prompt_bar>
      <p id="sent">{inspect(@sent)}</p>
      """
    end

    def handle_event("typed", _params, socket), do: {:noreply, socket}

    def handle_event("send", %{"text" => "no"}, socket),
      do: {:noreply, assign(socket, error: "Not now")}

    def handle_event("send", params, socket) do
      files =
        consume_uploaded_entries(socket, :files, fn _, entry -> {:ok, entry.client_name} end)

      sent = {params["text"], params["message_id"], params["action"], files}
      {:noreply, assign(socket, sent: [sent | socket.assigns.sent], error: nil)}
    end

    def handle_event("remove", %{"ref" => ref}, socket),
      do: {:noreply, cancel_upload(socket, :files, ref)}

    def handle_event(event, params, socket),
      do:
        {:noreply,
         assign(socket,
           sent: [{event, params} | socket.assigns.sent],
           picked: params["model"] || socket.assigns.picked
         )}
  end

  defp draw(fun, assigns \\ %{}) do
    fun.(Map.put(assigns, :__changed__, nil)) |> rendered_to_string() |> Floki.parse_fragment!()
  end

  defp live, do: live_isolated(Phoenix.ConnTest.build_conn(), Live)
  defp sent(view), do: view |> element("#sent") |> render()

  defp add(view, files) do
    entries =
      for {name, content} <- files, do: %{name: name, content: content, type: "text/plain"}

    file_input(view, "#p", :files, entries)
  end

  test "it sends the text, the id of the message and the action" do
    {:ok, view, _html} = live()
    view |> form("#p", text: "Hello") |> render_submit(%{message_id: "1", action: "queue"})
    assert sent(view) =~ ~s({&quot;Hello&quot;, &quot;1&quot;, &quot;queue&quot;, []})
  end

  test "an error is read out and marks the form, so that the text stays" do
    {:ok, view, html} = live()
    assert html |> Floki.parse_document!() |> Floki.find("#p[data-error]") == []
    html = view |> form("#p", text: "no") |> render_submit() |> Floki.parse_document!()
    assert html |> Floki.find(~s(#p[data-error] [role="alert"])) |> Floki.text() =~ "Not now"
  end

  test "files show their progress, can be removed and go along" do
    {:ok, view, _html} = live()
    files = add(view, [{"a.txt", "0123456789"}, {"b.txt", "b"}])
    half = files |> render_upload("a.txt", 50) |> Floki.parse_document!()

    assert [_] =
             Floki.find(
               half,
               ~s([role="progressbar"][aria-valuenow="50"][aria-label="Uploading a.txt"])
             )

    assert [_] = Floki.find(half, "#p[data-hold]")
    render_upload(files, "a.txt", 50)
    done = files |> render_upload("b.txt") |> Floki.parse_document!()
    assert Floki.find(done, ~s([role="progressbar"])) == []
    assert Floki.find(done, "#p[data-hold]") == []

    left = view |> element(~s(button[aria-label="Remove a.txt"])) |> render_click()

    assert left |> Floki.parse_document!() |> Floki.find(".lui-agent-file-name") |> Floki.text() ==
             "b.txt"

    # A new page: the test client drops every file once one of them is cancelled.
    {:ok, view, _html} = live()
    view |> add([{"b.txt", "b"}]) |> render_upload("b.txt")
    view |> form("#p", text: "") |> render_submit()
    assert sent(view) =~ "b.txt"
  end

  test "a file that cannot be sent says why" do
    {:ok, view, _html} = live()
    big = add(view, [{"big.txt", "more than ten bytes"}])
    assert {:error, [[_, :too_large]]} = render_upload(big, "big.txt")

    assert [chip] =
             view
             |> render()
             |> Floki.parse_document!()
             |> Floki.find(~s([data-part="file"][data-error]))

    assert Floki.text(chip) =~ "Too large"
  end

  # LiveView 1.1 takes a part without an id for the file list that comes before it. Then the field goes with it.
  test "each part around the field has an id, or the field is lost when a file comes" do
    bar = fn assigns ->
      ~H|<PromptBar.prompt_bar id="p" on_send="s" on_change="c" upload={@upload} />|
    end

    entry = %Phoenix.LiveView.UploadEntry{ref: "0", client_name: "a.txt", valid?: true}
    upload = %Phoenix.LiveView.UploadConfig{ref: "r", name: :files, entries: [entry], errors: []}
    parts = bar |> draw(%{upload: upload}) |> Floki.find("#p > div")

    assert Floki.attribute(parts, "id") == ["p-files", "p-row"]
    assert length(parts) == 2
  end

  test "too many files hold Send, and so does one on its way, which without auto_upload is none" do
    bar = fn assigns ->
      ~H|<PromptBar.prompt_bar id="p" on_send="s" on_change="c" upload={@upload} />|
    end

    entry = %Phoenix.LiveView.UploadEntry{ref: "0", client_name: "a.txt", valid?: true}
    upload = %Phoenix.LiveView.UploadConfig{ref: "r", name: :files, entries: [entry], errors: []}
    holds = &(bar |> draw(%{upload: &1}) |> Floki.find("#p[data-hold]") |> length())

    assert holds.(upload) == 0
    assert holds.(%{upload | auto_upload?: true}) == 1
    assert holds.(%{upload | errors: [{"r", :too_many_files}]}) == 1
    html = draw(bar, %{upload: %{upload | errors: [{"r", :too_many_files}]}})
    assert [_] = Floki.find(html, "#p[data-full] [role=alert]")
  end

  test "sources, models and levels reach the server" do
    {:ok, view, _html} = live()
    view |> element("#p-source-0") |> render_click()
    view |> element(~s(#m [role="option"])) |> render_click()
    view |> element(~s(#m input[value="high"])) |> render_click()
    assert sent(view) =~ "mail"
    assert sent(view) =~ ~s(%{&quot;model&quot; =&gt; &quot;a&quot;)
    assert sent(view) =~ ~s(%{&quot;level&quot; =&gt; &quot;high&quot;)
    assert view |> element(".lui-agent-models-button") |> render() =~ "Model A"
  end

  test "only Send and the actions are submit buttons, and they wait for the hook" do
    {:ok, _view, html} = live()
    buttons = html |> Floki.parse_document!() |> Floki.find("#p button")
    submits = Enum.reject(buttons, &(Floki.attribute(&1, "type") == ["button"]))
    assert ["queue"] = submits |> Enum.flat_map(&Floki.attribute(&1, "value"))
    assert length(submits) == 2
    assert Enum.all?(submits, &(Floki.attribute(&1, "disabled") != []))
  end

  test "stop takes the place of send, and typing goes on" do
    bar = fn assigns ->
      ~H|<PromptBar.prompt_bar id="p" on_send="send" streaming={@on} on_stop={@stop} />|
    end

    html = draw(bar, %{on: true, stop: "stop"})
    assert [_] = Floki.find(html, ~s(#p[data-hold] #p-stop[type="button"][phx-click="stop"]))
    assert Floki.find(html, "#p-send") == []
    assert Floki.find(html, "textarea[disabled]") == []

    html = draw(bar, %{on: true, stop: nil})
    assert [_] = Floki.find(html, "#p[data-hold] #p-send")

    assert [_] =
             Floki.find(draw(bar, %{on: false, stop: "stop"}), "#p:not([data-hold]) #p-send")
  end

  test "disabled holds everything back" do
    html =
      draw(fn assigns ->
        ~H"""
        <PromptBar.prompt_bar id="p" on_send="send" disabled>
          <:source name="Mail" />
        </PromptBar.prompt_bar>
        """
      end)

    assert [_] = Floki.find(html, "#p[data-hold] #p-box[data-disabled] textarea[disabled]")
    assert [_] = Floki.find(html, ~s([data-part="plus"][disabled]))
  end

  test "the text to start with is inside, and a new one is handed to the hook" do
    html = draw(fn assigns -> ~H|<PromptBar.prompt_bar id="p" on_send="s" value="\nHi" />| end)
    assert [_] = Floki.find(html, "#p-box[data-value]")
    assert html |> Floki.find("textarea") |> Floki.text() =~ "Hi"
  end

  test "a draft has a name the hook keeps it under" do
    html = draw(fn assigns -> ~H|<PromptBar.prompt_bar id="p" on_send="s" draft="chat-1" />| end)
    assert [_] = Floki.find(html, "#p-box[data-draft='chat-1']")
  end

  test "what the hook needs" do
    html =
      draw(fn assigns ->
        ~H"""
        <PromptBar.prompt_bar
          id="p"
          on_send="send"
          variant="pill"
          size="lg"
          max_rows={8}
          max_length={100}
          paste_as_file={4000}
          dictation
          ready
          hold
          class="mine"
          phx-target="#x"
        >
          <:above><i>above</i></:above>
          <:source name="Mail" description="Threads" connected><b>M</b></:source>
          <:source name="Web" />
          <:command name="restock" description="Reorder" />
        </PromptBar.prompt_bar>
        """
      end)

    form =
      "form#p.mine[data-variant=pill][data-size=lg][data-max-length='100'][data-paste='4000']" <>
        "[data-ready][data-hold][phx-submit=send][phx-target='#x']"

    assert [_] = Floki.find(html, form)
    assert [_] = Floki.find(html, ~s([data-part="dictate"][hidden][aria-pressed="false"]))
    assert ["--rows: 8"] = html |> Floki.find(".lui-agent-prompt-row") |> Floki.attribute("style")

    assert ["Mail", "Web"] =
             html |> Floki.find("#p-sources [role=option]") |> Floki.attribute("data-name")

    assert ["/restock"] =
             html |> Floki.find("#p-commands [role=option]") |> Floki.attribute("data-name")

    assert html |> Floki.find("em") |> Floki.text() |> String.trim() == "Connected"
    assert length(Floki.find(html, ".lui-agent-prompt-mark")) == 1
    assert html |> Floki.find("form > i") |> Floki.text() == "above"
  end

  test "every optional attribute accepts nil" do
    html =
      draw(fn assigns ->
        ~H"""
        <PromptBar.prompt_bar
          id={nil}
          on_send="send"
          on_change={nil}
          value={nil}
          label={nil}
          placeholder={nil}
          variant={nil}
          size={nil}
          max_rows={nil}
          max_length={nil}
          error={nil}
          streaming={nil}
          on_stop={nil}
          hold={nil}
          ready={nil}
          disabled={nil}
          dictation={nil}
          upload={nil}
          on_remove={nil}
          paste_as_file={nil}
          class={nil}
        >
          <:source name="Mail" description={nil} on_click={nil} connected={nil} />
          <:command name="restock" description={nil} />
          <:tools>
            <PromptBar.model_picker
              id={nil}
              value={nil}
              on_change="model"
              label={nil}
              search={nil}
              levels={nil}
              level={nil}
              on_level={nil}
              class={nil}
            >
              <:model value="a" description={nil} group={nil} flagship={nil}>A</:model>
            </PromptBar.model_picker>
          </:tools>
          <:above>
            <PromptBar.prompt_file name="a.txt" progress={nil} error={nil} on_remove={nil} class={nil} />
          </:above>
        </PromptBar.prompt_bar>
        """
      end)

    assert [_] = Floki.find(html, ~s|[data-variant="rounded"][data-size="md"]:not([data-hold])|)
    assert [_] = Floki.find(html, ~s(textarea[aria-label="Prompt"]))
    assert html |> Floki.find(".lui-agent-models-button") |> Floki.text() =~ "Choose a model"
  end

  test "an upload needs on_change" do
    assert_raise ArgumentError, ~r/on_change/, fn ->
      draw(fn assigns ->
        ~H|<PromptBar.prompt_bar on_send="send" upload={%Phoenix.LiveView.UploadConfig{}} />|
      end)
    end
  end

  defp picker(assigns) do
    ~H"""
    <PromptBar.model_picker
      id="m"
      value={@value}
      on_change="model"
      search
      levels={[{"Low", "low"}, {"High", "high"}]}
      level={@level}
      on_level="level"
    >
      <:model value="a" group="One" flagship>Alpha</:model>
      <:model value="b" group="Two" description="Fast">Beta</:model>
      <:footer>For this chat</:footer>
    </PromptBar.model_picker>
    """
  end

  test "the picker shows the model and the level that are used" do
    html = draw(&picker/1, %{value: "b", level: "high"})
    assert html |> Floki.find(".lui-agent-models-button") |> Floki.text() =~ "Beta · High"
    assert ["Beta"] = html |> Floki.find("[aria-selected=true] b") |> Enum.map(&Floki.text/1)
    assert ["Two", "high"] = html |> Floki.find("input[checked]") |> Floki.attribute("value")
    assert [_] = Floki.find(html, "#m-models[data-value=b][data-wide]:not([data-flagship])")
    assert [_] = Floki.find(draw(&picker/1, %{value: "a", level: nil}), "[data-flagship]")
  end

  test "the fields of the picker are not part of the prompt" do
    inputs = draw(&picker/1, %{value: "a", level: "low"}) |> Floki.find("input")
    assert length(inputs) == 5
    assert Enum.all?(inputs, &(Floki.attribute(&1, "form") == [""]))
  end

  test "two of them without an id do not share one" do
    html =
      draw(fn assigns ->
        ~H"""
        <PromptBar.prompt_bar on_send="send">
          <:source name="Mail" />
          <:command name="go" />
          <:tools>
            <PromptBar.model_picker on_change="m" search>
              <:model value="a">A</:model>
            </PromptBar.model_picker>
          </:tools>
          <:action value="q">Queue</:action>
        </PromptBar.prompt_bar>
        <PromptBar.prompt_bar on_send="send">
          <:source name="Mail" />
          <:command name="go" />
          <:tools>
            <PromptBar.model_picker on_change="m" search>
              <:model value="a">A</:model>
            </PromptBar.model_picker>
          </:tools>
          <:action value="q">Queue</:action>
        </PromptBar.prompt_bar>
        """
      end)

    ids = html |> Floki.find("[id]") |> Enum.flat_map(&Floki.attribute(&1, "id"))
    assert ids != []
    assert ids == Enum.uniq(ids)
  end

  test "names that are missing, levels that are only names and a file that is gone do no harm" do
    html =
      draw(fn assigns ->
        ~H"""
        <PromptBar.prompt_bar id="p" on_send="send">
          <:source name={nil} />
          <:command name={nil} />
          <:tools>
            <PromptBar.model_picker id="m" value="a" on_change="m" levels={~w(Low High)} level="High">
              <:model value="a">A</:model>
            </PromptBar.model_picker>
            <PromptBar.model_picker id="n" value="gone" on_change="m" levels={["Low"]} level="gone">
              <:model value={nil}>A</:model>
            </PromptBar.model_picker>
          </:tools>
        </PromptBar.prompt_bar>
        """
      end)

    # The hook filters by it.
    assert ["", "/"] =
             html |> Floki.find("[role=option][data-name]") |> Floki.attribute("data-name")

    button = fn id ->
      html |> Floki.find("##{id} .lui-agent-models-button") |> Floki.text() |> String.split()
    end

    assert button.("m") == ~w(Model: A · High)
    assert button.("n") == ~w(Model: Choose a model)
  end

  test "the plus button says that it opens something only when it does" do
    bar = fn assigns ->
      ~H"""
      <PromptBar.prompt_bar id="p" on_send="send" on_change="c" upload={@upload}>
        <:source :for={name <- @names} name={name} />
      </PromptBar.prompt_bar>
      """
    end

    upload = %Phoenix.LiveView.UploadConfig{ref: "r", name: :files, entries: [], errors: []}

    plus = fn names ->
      draw(bar, %{upload: upload, names: names}) |> Floki.find("[data-part=plus]")
    end

    assert plus.(["Mail"]) |> Floki.attribute("aria-expanded") == ["false"]
    assert plus.([]) |> Floki.attribute("aria-expanded") == []
  end
end
