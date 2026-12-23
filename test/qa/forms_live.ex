defmodule LanternUI.QA.FormsLive do
  @moduledoc false
  # Host page for forms.mjs: the same forms with Lantern's controls, or with `?plain` the browser's
  # own, under the same ids and names. `tick` patches them all, `server` gives each a new value.
  use Phoenix.LiveView
  use LanternUI

  @old %{
    "name" => "Ann",
    "count" => "1",
    "bio" => "old",
    "note" => "",
    "amount" => "1000",
    "agree" => "false",
    "color" => "#112233",
    "shade" => "#fff",
    "none" => "",
    "notify" => "true",
    "plan" => "basic",
    "volume" => "30"
  }
  @new %{
    "name" => "Server",
    "count" => "7",
    "bio" => "new",
    "note" => "stored",
    "amount" => "2000",
    "agree" => "true",
    "color" => "#ff0000",
    "shade" => "#abc",
    "none" => "#00f",
    "notify" => "false",
    "plan" => "pro",
    "volume" => "70"
  }
  # Without a value a range is halfway, and a slider at its minimum, as its docs say.
  @blank @old |> Map.new(fn {name, _} -> {name, ""} end) |> Map.put("volume", "0")

  def mount(_params, _session, socket) do
    {:ok,
     assign(socket,
       tick: 0,
       mount: System.unique_integer([:positive]),
       saved: 0,
       picked: [],
       rows: ["one", "two"],
       live: @old,
       lossy: @old,
       quiet: @old
     )}
  end

  def handle_params(params, _uri, socket),
    do: {:noreply, assign(socket, :plain, is_map_key(params, "plain"))}

  def handle_event("tick", _params, socket), do: {:noreply, update(socket, :tick, &(&1 + 1))}

  def handle_event("server", _params, socket),
    do: {:noreply, assign(socket, live: @new, lossy: @new, quiet: @new)}

  def handle_event("change", %{"live" => params}, socket),
    do: {:noreply, assign(socket, :live, params)}

  def handle_event("pick", params, socket) do
    picked = [params["_target"], params["in"], params["out"]]
    {:noreply, update(socket, :picked, &(&1 ++ [picked]))}
  end

  # Hears about each change and stores none.
  def handle_event("change", _params, socket), do: {:noreply, update(socket, :tick, &(&1 + 1))}

  # Like a chat box: sent, and the form is empty again.
  def handle_event("save", _params, socket),
    do: {:noreply, socket |> assign(:quiet, @blank) |> update(:saved, &(&1 + 1))}

  def handle_event("prepend", _params, socket),
    do: {:noreply, update(socket, :rows, &["new" | &1])}

  def render(assigns) do
    ~H"""
    <button id="tick" phx-click="tick">Patch {@tick}</button>
    <button id="server" phx-click="server">Server</button>
    <button id="prepend" phx-click="prepend">Prepend</button>
    <output id="mount">{@mount}</output>
    <output id="saved">{@saved}</output>
    <.form
      :let={form}
      :for={{id, data} <- [live: @live, lossy: @lossy, quiet: @quiet]}
      for={to_form(data, as: id)}
      id={id}
      phx-change={id != :quiet && "change"}
      phx-submit="save"
      style="display:grid;gap:1rem;max-width:30rem"
    >
      <.fields form={form} tick={@tick} plain={@plain} />
      <button type="reset">Reset</button>
      <button type="submit">Save</button>
    </.form>
    <form id="rows" phx-submit="save">
      <div :for={row <- @rows}>
        <.control plain={@plain} type="checkbox" name="rows[]" value={row} label={row} />
        <.control plain={@plain} type="text" name="text[]" value="" label={row} />
        <.control plain={@plain} type="range" name="size[]" value="10" label={row} />
      </div>
    </form>
    <.layout :if={!@plain} />
    <form :if={!@plain} id="picks" phx-change="pick">
      <.select id="in" name="in" label="In the form" options={~w(a b)} value="a" />
    </form>
    <.select
      :if={!@plain}
      id="out"
      name="out"
      form="picks"
      label="Outside"
      options={~w(a b)}
      value="a"
    />
    <output id="picked">{inspect(@picked)}</output>
    """
  end

  defp fields(assigns) do
    ~H"""
    <.control
      :for={
        {name, type} <- [
          name: "text",
          count: "number",
          bio: "textarea",
          note: "textarea",
          amount: "money",
          agree: "checkbox",
          color: "color",
          shade: "color",
          none: "color",
          notify: "switch",
          plan: "radio",
          volume: "range"
        ]
      }
      plain={@plain}
      type={type}
      id={@form[name].id}
      name={@form[name].name}
      field={@form[name]}
      value={@form[name].value}
      label={"#{name} #{@tick}"}
    />
    """
  end

  # What a Phoenix developer writes without Lantern, as in the generated core_components.ex.
  defp control(%{plain: true} = assigns) do
    assigns = assign_new(assigns, :id, fn -> nil end)

    ~H"""
    <div>
      <label for={@id}>{@label}</label>
      <%= cond do %>
        <% @type == "textarea" -> %>
          <textarea id={@id} name={@name}>{Phoenix.HTML.Form.normalize_value("textarea", @value)}</textarea>
        <% @type == "radio" -> %>
          <fieldset id={@id}>
            <input type="hidden" name={@name} value="" />
            <input
              :for={option <- ~w(basic pro max)}
              type="radio"
              id={"#{@id}_#{option}"}
              name={@name}
              value={option}
              checked={option == @value}
            />
          </fieldset>
        <% @type in ["checkbox", "switch"] and @id -> %>
          <input type="hidden" name={@name} value="false" />
          <input type="checkbox" id={@id} name={@name} value="true" checked={@value == "true"} />
        <% true -> %>
          <input
            type={if @type in ["money", "color"], do: "text", else: @type}
            id={@id}
            name={@name}
            value={@value}
          />
      <% end %>
    </div>
    """
  end

  defp control(%{field: field} = assigns) when field != nil do
    ~H"""
    <%= case @type do %>
      <% "textarea" -> %>
        <.textarea field={@field} label={@label} />
      <% "money" -> %>
        <.input field={@field} type="money" submit="raw" label={@label} />
      <% "checkbox" -> %>
        <.checkbox field={@field} label={@label} />
      <% "color" -> %>
        <.color_input field={@field} label={@label} />
      <% "switch" -> %>
        <.switch field={@field} label={@label} />
      <% "radio" -> %>
        <.radio field={@field} label={@label}>
          <:radio :for={option <- ~w(basic pro max)} value={option} label={option} />
        </.radio>
      <% "range" -> %>
        <.slider field={@field} label={@label} />
      <% type -> %>
        <.input field={@field} type={type} label={@label} />
    <% end %>
    """
  end

  defp control(%{type: "range"} = assigns),
    do: ~H|<.slider name={@name} value={@value} label={@label} />|

  defp control(assigns),
    do: ~H|<.input type={@type} name={@name} value={@value} label={@label} />|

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
