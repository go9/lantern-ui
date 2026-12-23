defmodule LanternUI.Inventory do
  @moduledoc false
  # The text of `mix lantern.inventory`.

  alias LanternUI.Llms

  # The function components of `app`, then those of Lantern.
  def render(app) do
    """
    # Components

    Written by `mix lantern.inventory`. Look here before you build a part. `!` marks what is
    required; `mix lantern.inventory button card` prints every attribute, value and slot.

    ## In this app

    #{app |> app_components() |> Enum.map_join("\n\n", &app_section/1) |> or_none()}

    ## In Lantern

    #{Enum.map_join(Llms.catalog(), "\n", &lantern_lines/1)}
    """
  end

  # The full reference of components by name, of the app or of Lantern.
  def details(app, names) do
    all =
      for %{module: module, components: components} <- app_components(app) ++ Llms.catalog(),
          component <- components,
          do:
            {component.name, "In `#{inspect(module)}`.\n\n" <> Llms.component_section(component)}

    Enum.map(names, fn name ->
      case for({^name, text} <- all, do: text) do
        [] -> {:error, name}
        found -> {:ok, Enum.join(found, "\n\n")}
      end
    end)
  end

  # Only what is compiled from `lib`, so that the list is the same in every Mix environment.
  defp app_components(app) do
    Application.load(app)

    for module <- app |> Application.spec(:modules) |> List.wrap() |> Enum.sort(),
        Code.ensure_loaded?(module) and function_exported?(module, :__components__, 0),
        file = Path.relative_to_cwd(to_string(module.__info__(:compile)[:source])),
        String.starts_with?(file, "lib/"),
        components = declared(module) ++ undeclared(module),
        components != [] do
      %{module: module, file: file, components: Enum.sort_by(components, & &1.name)}
    end
  end

  defp declared(module) do
    docs = Llms.fetch_docs(module)

    for {name, %{kind: :def} = spec} <- module.__components__(),
        name != :root,
        do: Llms.component_entry(name, spec, docs[{name, 1}] || "")
  end

  # `def card(assigns)` without an `attr` or a `slot`. Pages have that form too: the templates of
  # a `...HTML` module and the `render/1` of a LiveView. So is the root layout.
  defp undeclared(module) do
    with false <- module |> inspect() |> String.ends_with?("HTML"),
         {:docs_v1, _, _, _, _, _, docs} <- Code.fetch_docs(module) do
      for {{:function, name, 1}, _, [signature], doc, _} <- docs,
          signature == "#{name}(assigns)",
          name not in [:render, :root],
          not is_map_key(module.__components__(), name) do
        text = if is_map(doc), do: doc["en"] || "", else: ""
        Llms.component_entry(name, %{attrs: [], slots: []}, text)
      end
    else
      _ -> []
    end
  end

  defp app_section(%{module: module, file: file, components: components}) do
    "`#{inspect(module)}` in `#{file}`\n\n" <> Enum.map_join(components, "\n", &app_line/1)
  end

  defp app_line(%{name: name, doc: doc, attrs: attrs, slots: slots}) do
    parts =
      for {kind, [_ | _] = items} <- [attrs: attrs, slots: slots],
          do:
            "#{kind}: " <>
              Enum.map_join(items, ", ", &(&1.name <> if(&1.required, do: "!", else: "")))

    ["- `#{name}`", doc | parts] |> Enum.reject(&(&1 == "")) |> Enum.join(" · ")
  end

  defp lantern_lines(%{components: components}) do
    Enum.map_join(components, "\n", fn %{name: name, doc: doc} -> "- `#{name}` · #{doc}" end)
  end

  defp or_none(""), do: "None yet."
  defp or_none(text), do: text
end
