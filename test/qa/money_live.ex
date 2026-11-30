defmodule LanternUI.QA.MoneyLive do
  @moduledoc false
  # `<.input type="money">` demo: live grouping, the submitted params, errors.
  #   MIX_ENV=test PORT=4013 mix run --no-halt test/qa/server.exs  →  /money
  use Phoenix.LiveView
  use LanternUI

  def mount(_params, _session, socket) do
    params = %{"amount" => "4000", "price" => "1234.5", "fixed" => 250_000}
    {:ok, assign(socket, params: params, form: to_form(params, as: :deal))}
  end

  def handle_event("change", %{"deal" => params}, socket) do
    # Disabled inputs are not submitted; keep their values.
    params = Map.merge(Map.take(socket.assigns.params, ["fixed"]), params)

    errors =
      case LanternUI.Money.parse(params["amount"]) do
        nil -> [amount: {"can't be blank", []}]
        n when byte_size(n) > 9 -> [amount: {"must be under a billion", []}]
        _ -> []
      end

    {:noreply,
     assign(socket,
       params: params,
       form: to_form(params, as: :deal, errors: errors, action: :validate)
     )}
  end

  def render(assigns) do
    ~H"""
    <main style="max-width: 28rem; margin: 3rem auto; display: grid; gap: 1.5rem;">
      <.form for={@form} id="money-form" phx-change="change" phx-submit="change">
        <.form_group legend="Settlement">
          <.input field={@form[:amount]} type="money" label="Amount" help_text="Whole dollars." />
          <.input
            field={@form[:price]}
            type="money"
            label="Price"
            decimals={2}
            submit="raw"
            help_text="Cents allowed; posts the plain number."
          />
          <.input field={@form[:fixed]} type="money" label="Fixed" disabled />
        </.form_group>
      </.form>
      <pre
        id="money-params"
        style="font-size: var(--lantern-text-sm); color: var(--lantern-fg-muted);"
      >{inspect(@params)}</pre>
    </main>
    """
  end
end
