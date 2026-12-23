defmodule LanternUI.Blocks do
  @moduledoc false
  use Phoenix.Component
  # `app_shell/1` is this module's own embedded template below, so drop the
  # Layout import and call it fully qualified inside that template. Hosts with
  # plain `use LanternUI` write `<.app_shell>` (see docs/recipes.md).
  use LanternUI, except: [app_shell: 1]

  @names ~w(
    app_shell
    form_page
    login
    destructive
  )a

  embed_templates("blocks/*")

  def names, do: @names

  def fixture_assigns do
    params = %{"title" => "", "body" => "", "status" => "todo"}

    %{
      shell_crumbs: [%{label: "Acme", navigate: "/"}],
      form:
        to_form(params, as: :ticket, action: :validate, errors: [title: {"can't be blank", []}])
    }
  end
end
