# A2: prints the body of a page with one of each basic component, for rubric/install.mjs.
defmodule Rubric.Gallery do
  use Phoenix.Component
  use LanternUI

  def page(assigns) do
    ~H"""
    <div style="box-sizing:border-box;padding:24px;display:grid;gap:16px;width:720px">
      <div style="display:flex;gap:8px;flex-wrap:wrap">
        <.button>Solid</.button>
        <.button variant="outline">Outline</.button>
        <.button variant="ghost">Ghost</.button>
        <.button color="danger">Danger</.button>
        <.button size="sm">Small</.button>
        <.button disabled>Disabled</.button>
      </div>
      <.input name="email" value="a@b.co" label="Email" help_text="Used for billing." />
      <.input name="bad" value="" label="Name" errors={["can't be blank"]} />
      <.textarea name="notes" value="Hello" label="Notes" />
      <.select name="country" native options={[{"Italy", "it"}]} value="it" label="Country" />
      <.checkbox name="ok" label="Accept terms" checked />
      <.switch name="on" label="Notifications" checked />
      <div style="display:flex;gap:8px">
        <.badge>Neutral</.badge>
        <.badge color="success">Success</.badge>
        <.badge color="danger">Danger</.badge>
      </div>
      <.alert color="info" title="Heads up">Something happened.</.alert>
      <.table>
        <.table_head>
          <:col>Name</:col>
          <:col>Qty</:col>
        </.table_head>
        <.table_body>
          <.table_row :for={i <- 1..3}>
            <:cell>Row {i}</:cell>
            <:cell>{i}</:cell>
          </.table_row>
        </.table_body>
      </.table>
    </div>
    """
  end
end

%{__changed__: nil} |> Rubric.Gallery.page() |> Phoenix.HTML.Safe.to_iodata() |> IO.puts()
