defmodule Mix.Tasks.Lantern.Gen.Page do
  @shortdoc "Write a page to start from: list, detail, settings or dashboard"

  @moduledoc """
  Write a working LiveView page and its test, to start a page of your app from:

      mix lantern.gen.page list Orders
      mix lantern.gen.page detail Orders
      mix lantern.gen.page settings Settings
      mix lantern.gen.page dashboard Overview

  The name is the page's title: `list` writes `OrdersLive.Index` for `/orders` and `detail`
  writes `OrdersLive.Show` for `/orders/:id`. The task prints the route to add.

  Each page keeps its state in the address, shows its empty, loading and error states, and runs
  on sample data. The private functions at the end hold that data: replace those with calls to
  your context, and the columns and fields with yours.
  """

  use Mix.Task

  # type => {suffix of the module, file under the page's folder, path of the route}
  @types %{
    "list" => {".Index", "/index", ""},
    "detail" => {".Show", "/show", "/:id"},
    "settings" => {"", "", ""},
    "dashboard" => {"", "", ""}
  }

  @impl Mix.Task
  def run(args) do
    {type, name} = parse!(args)
    Mix.Task.run("loadpaths")

    app = to_string(Mix.Project.config()[:app])
    web = web_module(app)
    {suffix, file, route} = @types[type]
    page = Macro.underscore(name)
    module = "#{name}Live#{suffix}"
    web_dir = Macro.underscore(web)
    layout = read("lib/#{web_dir}/components/layouts.ex")

    binding = [
      web: web,
      module: "#{web}.#{module}",
      title: page |> String.replace("_", " ") |> String.capitalize(),
      page: page,
      id: String.replace(page, "_", "-"),
      path: "/" <> String.replace(page, "_", "-"),
      # Marks the page in the menu, when the layout takes that.
      current: if(layout =~ ~r/^\s*attr[ (]:current,/m, do: " current=\"#{page}\"", else: ""),
      imports: imports(web, read("lib/#{web_dir}.ex"))
    ]

    copy(type, "page.ex", "lib/#{web_dir}/live/#{page}_live#{file}.ex", binding)
    copy(type, "test.exs", "test/#{web_dir}/live/#{page}_live#{file}_test.exs", binding)

    Mix.shell().info("""

    Add the route to the browser scope in lib/#{web_dir}/router.ex:

        live "#{binding[:path]}#{route}", #{module}
    """)

    unless layout =~ "app_shell" do
      Mix.shell().info("""
      `Layouts.app` has no `app_shell` yet, so the page has no menu and little room. The
      `lantern-page` skill has the layout to paste, in references/setup.md.
      """)
    end

    if type == "list" and not File.exists?("lib/#{web_dir}/live/#{page}_live/show.ex") do
      Mix.shell().info("""
      A row opens #{binding[:path]}/:id. For that page run:

          mix lantern.gen.page detail #{name}
      """)
    end
  end

  defp parse!(args) do
    with {[], [type, name], []} <- OptionParser.parse(args, strict: []),
         true <- Map.has_key?(@types, type) and name =~ ~r/^[A-Z][A-Za-z0-9]*$/ do
      {type, name}
    else
      _ ->
        Mix.raise("""
        mix lantern.gen.page expects a type and a name in CamelCase:

            mix lantern.gen.page list Orders

        Types: list, detail, settings, dashboard
        """)
    end
  end

  # `shop` has `ShopWeb`; the web app of an umbrella is `shop_web` itself.
  defp web_module(app) do
    module = Macro.camelize(app)
    if String.ends_with?(module, "Web"), do: module, else: module <> "Web"
  end

  # The `CoreComponents` of a new app has a `button`, an `input` and a `table` of its own.
  defp imports(web, source) do
    if source =~ ~r/^\s*use LanternUI\b/m,
      do: "",
      else: "  import #{web}.CoreComponents, only: []\n  use LanternUI\n"
  end

  defp read(path) do
    case File.read(path) do
      {:ok, source} -> source
      {:error, _} -> Mix.raise("mix lantern.gen.page found no #{path}; run it in a Phoenix app")
    end
  end

  defp copy(type, kind, target, binding) do
    template = Application.app_dir(:lantern_ui, "priv/templates/lantern.gen.page/#{type}.#{kind}")
    Mix.Generator.copy_template(template, target, binding, format_elixir: true)
  end
end
