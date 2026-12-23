defmodule LanternUI.QA.FormsLive do
  @moduledoc false
  # Host page for forms.mjs: every form control, in a form that sends each change and in one
  # that only submits. `tick` patches every control, `server` gives each a new value.
  use Phoenix.LiveView
  use LanternUI

  @old %{
    "name" => "Ann",
    "count" => "1",
    "bio" => "old",
    "amount" => "1000",
    "agree" => "false",
    "color" => "#112233",
    "notify" => "true",
    "plan" => "basic",
    "volume" => "30"
  }
  @new %{
    "name" => "Server",
    "count" => "7",
    "bio" => "new",
    "amount" => "2000",
    "agree" => "true",
    "color" => "#ff0000",
    "notify" => "false",
    "plan" => "pro",
    "volume" => "70"
  }

  def mount(_params, _session, socket) do
    {:ok,
     assign(socket,
       tick: 0,
       mount: System.unique_integer([:positive]),
       changes: 0,
       saved: nil,
       errors: [],
       live: @old,
       quiet: @old
     )}
  end

  def handle_event("tick", _params, socket), do: {:noreply, update(socket, :tick, &(&1 + 1))}

  def handle_event("server", _params, socket),
    do: {:noreply, assign(socket, live: @new, quiet: @new)}

  def handle_event("change", %{"live" => params}, socket),
    do: {:noreply, socket |> assign(:live, params) |> update(:changes, &(&1 + 1))}

  # "Ann" is refused; anything else is saved and the form starts over from it.
  def handle_event("save", %{"quiet" => %{"name" => "Ann"} = params}, socket),
    do: {:noreply, assign(socket, quiet: params, saved: "no", errors: [name: {"is taken", []}])}

  def handle_event("save", %{"quiet" => params}, socket),
    do: {:noreply, assign(socket, quiet: params, saved: "yes", errors: [])}

  def handle_event(_event, _params, socket), do: {:noreply, socket}

  def render(assigns) do
    ~H"""
    <button id="tick" phx-click="tick">Patch {@tick}</button>
    <button id="server" phx-click="server">Server</button>
    <output id="mount">{@mount}</output>
    <output id="changes">{@changes}</output>
    <output id="saved">{@saved}</output>
    <form
      id="live"
      phx-change="change"
      phx-submit="change"
      style="display:grid;gap:1rem;max-width:30rem"
    >
      <.fields form={to_form(@live, as: :live)} tick={@tick} />
      <button type="reset">Reset</button>
    </form>
    <form id="quiet" phx-submit="save" style="display:grid;gap:1rem;max-width:30rem">
      <.fields form={to_form(@quiet, as: :quiet, errors: @errors, action: :save)} tick={@tick} />
      <button type="reset">Reset</button>
      <button type="submit">Save</button>
    </form>
    <.layout />
    """
  end

  # Where a control has little room: a flex row, a word that does not break, one line of text.
  defp layout(assigns) do
    assigns = assign(assigns, :long, String.duplicate("long", 40))

    ~H"""
    <section id="layout" style="display:grid;gap:1rem;max-width:20rem">
      <div style="display:flex;gap:1rem">
        <.slider id="in-row" name="r" label="In a row" /><button type="button">Mute</button>
      </div>
      <.textarea :for={rows <- 1..3} id={"rows-#{rows}"} name="t" rows={rows} />
      <.color_input :for={size <- ~w(xs sm md lg xl)} id={"c-#{size}"} name="c" size={size} />
      <.input id="long" name="l" label={@long} description={@long} errors={[@long]}>
        <:inner_prefix>{@long}</:inner_prefix>
      </.input>
      <.textarea name="l" label={@long} help_text={@long} />
      <.checkbox name="l" label={@long} description={@long} errors={[@long]} />
      <.switch name="l" label={@long} description={@long} errors={[@long]} />
      <.radio name="l" label={@long} description={@long} errors={[@long]}>
        <:radio value="a" label={@long} description={@long} sublabel={@long} />
      </.radio>
      <.radio name="k" label="Cards" variant="cards">
        <:radio value="a" label={@long} description={@long} />
      </.radio>
      <.slider name="l" label={@long} description={@long} errors={[@long]} />
      <.color_input name="l" label={@long} description={@long} errors={[@long]} />
    </section>
    """
  end

  defp fields(assigns) do
    ~H"""
    <.input field={@form[:name]} label={"Name #{@tick}"} />
    <.input field={@form[:count]} type="number" label={"Count #{@tick}"} />
    <.textarea field={@form[:bio]} label={"Bio #{@tick}"} />
    <.input field={@form[:amount]} type="money" submit="raw" label={"Amount #{@tick}"} />
    <.checkbox field={@form[:agree]} label={"Agree #{@tick}"} />
    <.color_input field={@form[:color]} label={"Color #{@tick}"} />
    <.switch field={@form[:notify]} label={"Notify #{@tick}"} />
    <.radio field={@form[:plan]} label={"Plan #{@tick}"}>
      <:radio value="basic" label="Basic" />
      <:radio value="pro" label="Pro" />
      <:radio value="max" label="Max" />
    </.radio>
    <.slider field={@form[:volume]} label={"Volume #{@tick}"} />
    """
  end
end
