defmodule LanternUI.AutocompleteTest do
  use ExUnit.Case, async: true

  use Phoenix.Component
  import LanternUI.Components.Autocomplete
  import Phoenix.LiveViewTest, only: [render_component: 2, rendered_to_string: 1]
  alias LanternUI.Components.Autocomplete

  @hook "[phx-hook=LanternAutocomplete]"
  @input "input[role=combobox]"
  @control "input[type=hidden]"
  @options [{"SKU One", "sku-1"}, {"SKU Two", 2}]

  defp parse(rendered), do: rendered |> rendered_to_string() |> Floki.parse_fragment!()
  defp html_attr(doc, selector, name), do: Floki.attribute(doc, selector, name)
  defp text(doc, selector), do: doc |> Floki.find(selector) |> Floki.text() |> String.trim()

  test "is a labelled text input over a hidden one that holds the value" do
    assigns = %{options: @options}
    doc = parse(~H|<.autocomplete name="sku" label="SKU" value="2" options={@options} />|)

    assert html_attr(doc, "label", "for") == html_attr(doc, @input, "id")
    assert html_attr(doc, @input, "value") == ["SKU Two"]
    assert html_attr(doc, @input, "name") == []
    assert html_attr(doc, @control, "name") == ["sku"]
    assert html_attr(doc, @control, "value") == ["2"]
    assert html_attr(doc, @hook, "data-value") == ["2"]
    assert html_attr(doc, "[role=option][data-part=item]", "data-value") == ["sku-1", "2"]
    assert html_attr(doc, "[role=option]", "aria-selected") == ["false", "true"]
    assert [list] = html_attr(doc, @input, "aria-controls")
    assert html_attr(doc, "##{list}", "role") == ["listbox"]
    assert Floki.find(doc, "[role=listbox] [role=status]") == []
  end

  test "an option can be disabled" do
    assigns = %{options: ["a", %{label: "B", value: "b", disabled: true}]}
    doc = parse(~H|<.autocomplete name="s" options={@options} />|)
    assert html_attr(doc, "[role=option][aria-disabled=true]", "data-value") == ["b"]
  end

  test "two that share a name in different forms have their own ids" do
    assigns = %{options: @options}
    doc = parse(~H|<.autocomplete :for={_ <- 1..2} name="sku" options={@options} />|)
    ids = html_attr(doc, "[id]", "id")
    assert ids == Enum.uniq(ids)
    assert html_attr(parse(~H|<.autocomplete id="a" name="sku" />|), @input, "id") == ["a"]
  end

  test "looks like a text field, with the spinner of a search inside" do
    assigns = %{}
    doc = parse(~H|<.autocomplete name="s" on_search="find" />|)
    assert Floki.find(doc, "svg, .lui-icon") == []
    assert [_] = Floki.find(doc, ".lui-autocomplete-control [data-part=loading][hidden]")
  end

  test "a field gives the id, name, value and errors" do
    form = to_form(%{"sku" => "2"}, as: :item, errors: [sku: {"is sold out", []}])
    assigns = %{form: form, options: @options}
    doc = parse(~H|<.autocomplete field={@form[:sku]} options={@options} help_text="Help" />|)

    assert html_attr(doc, @input, "id") == ["item_sku"]
    assert html_attr(doc, @control, "name") == ["item[sku]"]
    assert html_attr(doc, @input, "value") == ["SKU Two"]
    assert html_attr(doc, @input, "aria-invalid") == ["true"]
    assert html_attr(doc, @input, "aria-describedby") == ["item_sku-error"]
    assert text(doc, "#item_sku-error") == "is sold out"
    refute Floki.text(doc) =~ "Help"
  end

  test "without errors nothing says invalid, and the help text shows" do
    assigns = %{}
    doc = parse(~H|<.autocomplete name="s" help_text="Help" />|)
    assert Floki.find(doc, "[aria-invalid], .lui-invalid, [id$=-error], [aria-describedby]") == []
    assert text(doc, ".lui-help") == "Help"
  end

  test "label texts, size, placeholder and class" do
    assigns = %{}

    doc =
      parse(~H"""
      <.autocomplete
        name="s"
        label="SKU"
        sublabel="optional"
        description="From the box"
        placeholder="Scan it"
        size="lg"
        class={["wide", nil]}
      />
      """)

    assert html_attr(doc, ".lui-field", "data-size") == ["lg"]
    assert html_attr(doc, ".lui-field", "class") == ["lui-field wide"]
    assert text(doc, "label") =~ ~r/SKU.*optional/s
    assert text(doc, ".lui-description") == "From the box"
    assert html_attr(doc, @input, "placeholder") == ["Scan it"]
    assert html_attr(doc, "[role=listbox]", "aria-label") == ["SKU"]

    doc = parse(~H|<.autocomplete name="s" placeholder="Scan it" />|)
    assert html_attr(doc, "[role=listbox]", "aria-label") == ["Scan it"]
  end

  test "without a value everything is empty, and the clear button is hidden" do
    for value <- [nil, ""] do
      assigns = %{value: value, options: @options}
      doc = parse(~H|<.autocomplete name="s" value={@value} options={@options} clearable />|)
      for selector <- [@input, @control], do: assert(html_attr(doc, selector, "value") == [])
      assert html_attr(doc, "[data-part=clear]", "hidden") != []
    end

    assigns = %{options: @options}
    doc = parse(~H|<.autocomplete name="s" value={2} options={@options} clearable />|)
    assert html_attr(doc, "[data-part=clear]", "hidden") == []
    doc = parse(~H|<.autocomplete name="s" value={2} options={@options} />|)
    assert Floki.find(doc, "[data-part=clear]") == []
  end

  test "disabled reaches both inputs and the clear button" do
    assigns = %{}
    doc = parse(~H|<.autocomplete name="s" value="a" options={["a"]} disabled clearable />|)

    for selector <- [@input, @control, "[data-part=clear]"],
        do: assert(html_attr(doc, selector, "disabled") != [])
  end

  test "the search is told to the hook" do
    assigns = %{}

    doc =
      parse(~H"""
      <.autocomplete name="s" options={[]} on_search="find" debounce={350} search_threshold={2} />
      """)

    assert html_attr(doc, @hook, "data-server-search") == ["find"]
    assert html_attr(doc, @hook, "data-debounce") == ["350"]
    assert html_attr(doc, @hook, "data-search-threshold") == ["2"]
  end

  test "form and phx-change go to the form control, the rest to the text input" do
    assigns = %{}

    doc =
      parse(~H|<.autocomplete name="s" form="f" phx-change="pick" aria-label="SKU" autofocus />|)

    assert html_attr(doc, @control, "form") == ["f"]
    assert html_attr(doc, @control, "phx-change") == ["pick"]
    assert html_attr(doc, @input, "phx-change") == []
    assert html_attr(doc, @input, "aria-label") == ["SKU"]
    assert html_attr(doc, @input, "autofocus") != []
  end

  # The browser checks no hidden input. The text is empty exactly when nothing is chosen.
  test "required is on the text input" do
    assigns = %{}
    doc = parse(~H|<.autocomplete name="s" required />|)
    assert html_attr(doc, @input, "required") != []
    assert html_attr(doc, @control, "required") == []
  end

  test "slots fill the control, the options and the empty state" do
    assigns = %{options: @options}

    doc =
      parse(~H"""
      <.autocomplete name="s" options={@options} value={2}>
        <:inner_prefix>before</:inner_prefix>
        <:inner_suffix>after</:inner_suffix>
        <:option :let={{label, value}}><b>{label}</b> {value}</:option>
        <:empty>Add one</:empty>
      </.autocomplete>
      """)

    assert doc |> Floki.find(".lui-autocomplete-control") |> Floki.text() =~ ~r/before.*after/s
    assert text(doc, "[role=option] b") == "SKU OneSKU Two"
    # The label is what the input shows, not all the text of the option.
    assert html_attr(doc, "[role=option]", "data-label") == ["SKU One", "SKU Two"]
    assert text(doc, "[data-part=no-results]") == "Add one"
    assert html_attr(doc, "[data-part=no-results]", "data-text") == []
  end

  test "the empty text is a template for the hook" do
    assigns = %{}
    doc = parse(~H|<.autocomplete name="s" no_results_text="No %{query}" />|)
    assert html_attr(doc, "[data-part=no-results]", "data-text") == ["No %{query}"]
  end

  test "phx-target is on the hook, which sends the event" do
    assigns = %{}
    doc = parse(~H|<.autocomplete name="s" on_search="find" phx-target="3" />|)
    assert html_attr(doc, "[phx-hook]", "phx-target") == ["3"]
  end

  # Callers pass `disabled={@x && ...}`, which can be nil. The types do not stop that.
  for %{required: false, type: type, name: attr} <-
        Autocomplete.__components__().autocomplete.attrs,
      type != :global and attr != :id do
    test "#{attr}={nil} is the default" do
      base = %{id: "s", label: "SKU", options: @options, value: 2, clearable: true}
      without = render_component(&Autocomplete.autocomplete/1, Map.delete(base, unquote(attr)))
      assigns = Map.put(base, unquote(attr), nil)
      assert render_component(&Autocomplete.autocomplete/1, assigns) == without
    end
  end
end
