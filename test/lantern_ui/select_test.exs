defmodule LanternUI.SelectTest do
  use ExUnit.Case, async: true

  use Phoenix.Component
  import ExUnit.CaptureLog
  import LanternUI.Components.Select
  import Phoenix.LiveViewTest, only: [render_component: 2, rendered_to_string: 1]
  alias LanternUI.Components.Select

  @control ~s(select[data-part="hidden-select"])
  @button ~s(button[data-part="trigger"])
  @options [{"Active", "active"}, {"Archived", "archived"}]

  defp parse(rendered), do: rendered |> rendered_to_string() |> Floki.parse_fragment!()
  defp html_attr(doc, selector, name), do: Floki.attribute(doc, selector, name)
  defp text(doc, selector), do: doc |> Floki.find(selector) |> Floki.text() |> String.trim()
  defp chosen(doc, select), do: html_attr(doc, "#{select} option[selected]", "value")

  test "is a labelled button, a list, and a form control with every option" do
    assigns = %{options: @options}

    doc =
      parse(~H|<.select name="status" label="Status" value="active" options={@options} />|)

    assert html_attr(doc, "label", "for") == html_attr(doc, @button, "id")
    assert text(doc, @button) == "Active"
    assert html_attr(doc, @control, "name") == ["status"]
    assert html_attr(doc, "#{@control} option", "value") == ["", "active", "archived"]
    assert chosen(doc, @control) == ["active"]
    assert html_attr(doc, "[role=listbox]", "aria-label") == ["Status"]
    assert html_attr(doc, "[role=option]", "data-value") == ["active", "archived"]
    assert html_attr(doc, "[role=option]", "aria-selected") == ["true", "false"]
    assert html_attr(doc, "[phx-hook=LanternSelect]", "data-value") == [~s(["active"])]
  end

  test "native is the browser's select, without a hook" do
    assigns = %{}

    doc =
      parse(~H"""
      <.select id="per" name="per" native value={25} options={[10, 25]} prompt="Any" errors={["no"]} />
      """)

    assert text(doc, "select#per option[value='']") == "Any"
    assert chosen(doc, "select#per") == ["25"]
    assert html_attr(doc, "select", "aria-invalid") == ["true"]
    assert html_attr(doc, "select", "aria-describedby") == ["per-error"]
    assert Floki.find(doc, "[phx-hook], button") == []
  end

  test "without errors nothing says invalid" do
    for native <- [false, true] do
      assigns = %{native: native}
      doc = parse(~H|<.select name="s" native={@native} />|)
      assert Floki.find(doc, "[aria-invalid], [data-invalid], .lui-invalid, .lui-error") == []
      assert Floki.find(doc, "[id$=-error], [aria-describedby]") == []
    end
  end

  test "label texts, size and class are on the field" do
    assigns = %{}

    for native <- [false, true] do
      assigns = %{native: native}

      doc =
        parse(~H"""
        <.select
          name="s"
          native={@native}
          label="Role"
          sublabel="optional"
          description="What they may do"
          size="lg"
          class={["wide", nil]}
        />
        """)

      assert html_attr(doc, ".lui-field", "data-size") == ["lg"]
      assert html_attr(doc, ".lui-field", "class") == ["lui-field wide"]
      assert text(doc, "label") =~ ~r/Role.*optional/s
      assert text(doc, ".lui-description") == "What they may do"
    end

    assert parse(~H|<.select name="s" />|) |> html_attr(".lui-field", "data-size") == ["md"]
  end

  test "options are values, tuples or maps, and may be missing" do
    assigns = %{options: ["bare", {"Tuple", :t}, %{label: "Map", value: 3}]}
    doc = parse(~H|<.select name="f" options={@options} value={3} />|)
    assert html_attr(doc, "[role=option]", "data-value") == ["bare", "t", "3"]

    assert doc |> Floki.find("[role=option]") |> Enum.map(&String.trim(Floki.text(&1))) ==
             ~w(bare Tuple Map)

    assert text(doc, @button) == "Map"
  end

  test "an option with an empty value is chosen while nothing else is" do
    assigns = %{options: [{"All", ""} | @options]}

    for native <- [false, true], {value, chosen} <- [{nil, ""}, {"", ""}, {"active", "active"}] do
      assigns = Map.merge(assigns, %{native: native, value: value})
      doc = parse(~H|<.select name="s" options={@options} native={@native} value={@value} />|)

      assert doc
             |> Floki.find("select option[selected]")
             |> List.last()
             |> Floki.attribute("value") == [chosen]

      unless native, do: assert(text(doc, @button) == if(chosen == "", do: "All", else: "Active"))
    end
  end

  test "the placeholder shows while nothing is chosen" do
    assigns = %{}
    doc = parse(~H|<.select name="s" options={["a"]} placeholder="Pick one" />|)
    assert text(doc, @button) == "Pick one"
    # What the hook shows after a clear.
    assert html_attr(doc, ".lui-select-value[data-empty]", "data-placeholder") == ["Pick one"]
  end

  test "multiple submits a list, whether or not its name brings the []" do
    for name <- ["tags", "tags[]"] do
      assigns = %{name: name}

      doc =
        parse(~H|<.select name={@name} multiple value={["a", "b"]} options={["a", "b", "c"]} />|)

      assert html_attr(doc, @control, "name") == ["tags[]"]
      assert html_attr(doc, @control, "multiple") != []
      # An empty option would be sent as a choice.
      assert html_attr(doc, "#{@control} option", "value") == ["a", "b", "c"]
      assert chosen(doc, @control) == ["a", "b"]
      assert text(doc, @button) == "a, b"
      assert html_attr(doc, "[phx-hook]", "data-multiple") != []
    end
  end

  test "searchable adds a search box and keywords that are not shown" do
    assigns = %{
      options: [%{label: "Bin 12", value: 12, keywords: ["LOC-12", "Attic"]}, {"Garage", 1}]
    }

    doc =
      parse(~H|<.select name="loc" label="Location" options={@options} searchable multiple />|)

    assert html_attr(doc, @button, "aria-haspopup") == ["dialog"]
    assert [list] = html_attr(doc, "input[role=combobox]", "aria-controls")
    assert html_attr(doc, "##{list}", "role") == ["listbox"]
    assert html_attr(doc, "##{list}", "aria-multiselectable") == ["true"]
    # Named after the field. The button would name them after the chosen value.
    for part <- ["[role=dialog]", "##{list}"],
        do: assert(html_attr(doc, part, "aria-label") == ["Location"])

    assert html_attr(doc, "[role=option]", "data-keywords") == ["loc-12\nattic"]
    refute Floki.text(doc) =~ ~r/loc-12/i
    assert html_attr(doc, "input[role=combobox]", "placeholder") == ["Search…"]
    assert html_attr(doc, "input[role=combobox]", "aria-label") == ["Search…"]
    assert text(doc, ".lui-select-noresults") == "No results"
    # A listbox holds options only.
    assert Floki.find(doc, "[role=listbox] [role=status]") == []
  end

  test "the description of an option is no part of its label, and the old name `hint` is gone" do
    assigns = %{
      options: [
        %{label: "Mint", value: "m", description: "12 left"},
        %{label: "Lime", value: "l", hint: "x"}
      ]
    }

    doc = parse(~H|<.select name="s" options={@options} value="m" />|)
    assert html_attr(doc, "[role=option]", "data-description") == ["12 left"]
    refute Floki.text(doc) =~ "12 left"
  end

  test "a disabled option says so, and a chosen one is still submitted" do
    assigns = %{options: ["a", %{label: "B", value: "b", disabled: true}]}

    doc = parse(~H|<.select name="s" options={@options} value="b" />|)
    assert html_attr(doc, "[role=option][data-off]", "data-value") == ["b"]
    # A browser leaves a disabled option out of the form.
    assert chosen(doc, @control) == ["b"]
    assert Floki.find(doc, "option[disabled]") == []

    doc = parse(~H|<.select name="s" options={@options} native />|)
    assert html_attr(doc, "option[disabled]", "value") == ["b"]
  end

  test "without a label, a searchable select's popup takes the caller's aria-label" do
    assigns = %{}
    doc = parse(~H|<.select name="s" options={["a"]} searchable aria-label="Bin" />|)
    assert html_attr(doc, "[role=dialog]", "aria-label") == ["Bin"]
    assert html_attr(doc, "[role=listbox]", "aria-label") == ["Bin"]
  end

  test "the clear button is there for the hook, and hidden while nothing is chosen" do
    for {value, hidden?} <- [{nil, true}, {[], true}, {"a", false}] do
      assigns = %{value: value}
      doc = parse(~H|<.select name="s" options={["a"]} value={@value} clearable />|)
      assert html_attr(doc, ".lui-select-clear", "hidden") != [] == hidden?
      assert html_attr(doc, ".lui-select-clear", "tabindex") == ["-1"]
    end
  end

  test "disabled reaches the button, the form control and the hook" do
    assigns = %{}
    doc = parse(~H|<.select name="s" options={["a"]} disabled />|)
    for selector <- [@button, @control], do: assert(html_attr(doc, selector, "disabled") != [])
    assert html_attr(doc, "[phx-hook]", "data-disabled") != []

    doc = parse(~H|<.select name="s" options={["a"]} native disabled />|)
    assert html_attr(doc, "select", "disabled") != []
  end

  test "errors replace the help text, and all of them describe the control" do
    assigns = %{}

    for native <- [false, true] do
      assigns = %{native: native}

      doc =
        parse(~H"""
        <.select id="s" name="s" native={@native} errors={["is off", "is old"]} help_text="Help" />
        """)

      assert text(doc, "#s-error") <> text(doc, "#s-error-2") == "is offis old"
      assert html_attr(doc, "#s", "aria-describedby") == ["s-error s-error-2"]
      assert [_] = Floki.find(doc, ".lui-invalid")
      refute Floki.text(doc) =~ "Help"
    end

    assert parse(~H|<.select name="s" help_text="Help" />|) |> Floki.text() =~ "Help"
  end

  test "required is on the form control, where the browser checks it" do
    assigns = %{}
    doc = parse(~H|<.select name="s" options={["a"]} required />|)
    assert html_attr(doc, @control, "required") != []
    assert html_attr(doc, "[phx-hook]", "data-required") != []
    assert html_attr(doc, @button, "required") == []

    assert parse(~H|<.select name="s" native required />|) |> html_attr("select", "required") !=
             []
  end

  test "form and phx-change go to the form control, the rest to the button" do
    assigns = %{}

    doc =
      parse(~H"""
      <.select name="s" form="f" phx-change="pick" phx-target="#t" aria-label="Status" data-tour="1" />
      """)

    for {name, value} <- [{"form", "f"}, {"phx-change", "pick"}, {"phx-target", "#t"}] do
      assert html_attr(doc, @control, name) == [value]
      assert html_attr(doc, @button, name) == []
    end

    assert html_attr(doc, @button, "aria-label") == ["Status"]
    assert html_attr(doc, @button, "data-tour") == ["1"]
  end

  test "the change events are told to the hook" do
    assigns = %{}
    doc = parse(~H|<.select name="s" on_change="picked" on_change_client="app:picked" />|)
    assert html_attr(doc, "[phx-hook]", "data-on-change") == ["picked"]
    assert html_attr(doc, "[phx-hook]", "data-on-change-client") == ["app:picked"]
  end

  describe "ids" do
    test "a field gives the id, name and value" do
      assigns = %{form: to_form(%{"status" => "active"}, as: :thing), options: @options}

      doc = parse(~H|<.select field={@form[:status]} options={@options} />|)
      assert html_attr(doc, @button, "id") == ["thing_status"]
      assert html_attr(doc, @control, "name") == ["thing[status]"]
      assert text(doc, @button) == "Active"

      doc = parse(~H|<.select field={@form[:status]} options={@options} native />|)
      assert html_attr(doc, "select", "id") == ["thing_status"]
    end

    test "two that share a name differ, and their label and error follow" do
      for {native, control} <- [{true, "select"}, {false, @button}] do
        assigns = %{native: native, options: @options}

        doc =
          parse(~H"""
          <.select
            :for={_ <- 1..2}
            native={@native}
            name="policy"
            label="Policy"
            options={@options}
            errors={["no"]}
          />
          """)

        ids = html_attr(doc, "[id]", "id")
        assert ids == Enum.uniq(ids)
        assert [a, b] = html_attr(doc, control, "id")
        assert html_attr(doc, "label", "for") == [a, b]
        # A generated id changes with the error, so the control holds the text itself.
        assert html_attr(doc, control, "aria-description") == ["no", "no"]
      end
    end
  end

  test "a deprecated attribute still works, and warns" do
    assigns = %{}

    keys =
      for attr <- [:search_threshold, :include_hidden, :controlled],
          do: {LanternUI.Deprecated, {:select, attr}}

    Enum.each(keys, &:persistent_term.erase/1)

    log =
      capture_log(fn ->
        doc = parse(~H|<.select name="s" options={["a", "b"]} search_threshold={2} />|)
        assert [_] = Floki.find(doc, "[data-part=search-input]")
        doc = parse(~H|<.select name="s" options={["a"]} search_threshold={2} searchable />|)
        assert [_] = Floki.find(doc, "[data-part=search-input]")
        doc = parse(~H|<.select name="s" options={["a"]} include_hidden={false} />|)
        assert Floki.find(doc, "select") == []
        doc = parse(~H|<.select name="s" options={["a"]} controlled />|)
        assert html_attr(doc, "[phx-hook]", "data-controlled") != []
      end)

    assert log =~ "select/1 search_threshold is deprecated"
    assert log =~ "select/1 include_hidden is deprecated"
    assert log =~ "select/1 controlled is deprecated"
  end

  test "phx-target is on the hook, which sends the event" do
    assigns = %{}
    doc = parse(~H|<.select name="s" options={["a"]} on_change="pick" phx-target="3" />|)
    assert html_attr(doc, "[phx-hook]", "phx-target") == ["3"]
  end

  # Callers pass `disabled={@x && ...}`, which can be nil. The types do not stop that.
  for %{required: false, type: type, name: attr} <- Select.__components__().select.attrs,
      type != :global and attr != :id do
    test "#{attr}={nil} is the default" do
      for base <- [%{}, %{native: true}, %{searchable: true, clearable: true, multiple: true}] do
        base = Map.merge(%{id: "s", label: "Status", options: @options, value: "active"}, base)

        without = render_component(&Select.select/1, Map.delete(base, unquote(attr)))
        assert render_component(&Select.select/1, Map.put(base, unquote(attr), nil)) == without
      end
    end
  end
end
