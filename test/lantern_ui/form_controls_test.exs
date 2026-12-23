defmodule LanternUI.FormControlsTest do
  use ExUnit.Case, async: true

  use Phoenix.Component
  use LanternUI
  import Phoenix.LiveViewTest

  alias LanternUI.Components.{Checkbox, ColorInput, Form, Radio, Slider, Switch, Textarea}

  @endpoint LanternUI.TestEndpoint

  defp parse(rendered), do: rendered |> rendered_to_string() |> Floki.parse_fragment!()
  defp values(doc, selector, name), do: Floki.attribute(doc, selector, name)
  defp has?(doc, selector), do: Floki.find(doc, selector) != []

  describe "input" do
    test "without an id the label is still the accessible name" do
      assigns = %{}
      doc = parse(~H|<.input name="email" label="Email" />|)
      assert values(doc, "input", "aria-label") == ["Email"]

      doc = parse(~H|<.input id="email" name="email" label="Email" />|)
      assert values(doc, "input", "aria-label") == []
      assert values(doc, "label", "for") == ["email"]
    end

    test "description, help and errors are read out with the field" do
      assigns = %{}

      doc =
        parse(
          ~H|<.input id="a" name="a" description="D" help_text="H" aria-describedby="mine" />|
        )

      assert values(doc, "input", "aria-describedby") == ["mine a-description a-help"]
      assert Floki.text(Floki.find(doc, "#a-help")) == "H"

      doc = parse(~H|<.input id="a" name="a" help_text="H" errors={["one", "two"]} />|)
      assert values(doc, "input", "aria-describedby") == ["a-error a-error-2"]
      assert values(doc, ".lui-error", "id") == ["a-error", "a-error-2"]
      assert values(doc, "input", "aria-invalid") == ["true"]
      refute has?(doc, ".lui-help")
    end

    test "value and disabled reach the input, also a hidden one" do
      assigns = %{}
      doc = parse(~H|<.input name="a" value="x" disabled />|)
      assert values(doc, "input", "value") == ["x"]
      assert values(doc, "input", "disabled") != []
      assert values(doc, ".lui-input-wrap", "data-disabled") != []

      doc = parse(~H|<.input type="hidden" name="a" value="x" disabled />|)
      assert values(doc, "input", "value") == ["x"]
      assert values(doc, "input", "disabled") != []
    end

    test "type=checkbox is a checkbox that follows the value" do
      form = to_form(%{"on" => "true", "off" => "false"}, as: :f)
      assigns = %{form: form}

      doc = parse(~H|<.input field={@form[:on]} type="checkbox" label="On" help_text="H" />|)
      assert values(doc, "input[type=checkbox]", "checked") != []
      assert values(doc, "input[type=checkbox]", "value") == ["true"]
      assert values(doc, "input[type=hidden]", "value") == ["false"]
      assert Floki.text(doc) =~ "H"

      doc = parse(~H|<.input field={@form[:off]} type="checkbox" />|)
      assert values(doc, "input[type=checkbox]", "checked") == []

      doc = parse(~H|<.input field={@form[:off]} type="checkbox" checked phx-click="go" />|)
      assert values(doc, "input[type=checkbox]", "checked") != []
      assert values(doc, "input[type=checkbox]", "phx-click") == ["go"]
    end

    test "type=textarea is a textarea" do
      assigns = %{}
      doc = parse(~H|<.input type="textarea" name="bio" value="Hi" rows="7" />|)
      assert values(doc, "textarea", "rows") == ["7"]
      assert doc |> Floki.find("textarea") |> Floki.text() |> String.trim() == "Hi"
      refute has?(doc, "input")
    end

    test "a type with a component of its own says to use it" do
      for type <- ~w(select switch radio slider) do
        assert_raise ArgumentError, ~r/<\.#{type} /, fn ->
          assigns = %{type: type}
          parse(~H|<.input type={@type} name="a" />|)
        end
      end
    end

    test "a checkbox in a list posts its own value, and nothing when it is off" do
      assigns = %{}
      doc = parse(~H|<.input type="checkbox" name="ids[]" value="42" />|)
      assert values(doc, "input", "type") == ["checkbox"]
      assert values(doc, "input", "value") == ["42"]
      assert values(doc, "input", "checked") == []
    end

    test "money and text take the default for an attribute that is nil" do
      assigns = %{}
      doc = parse(~H|<.input type={nil} name="a" size={nil} />|)
      assert values(doc, "input", "type") == ["text"]
      assert values(doc, ".lui-field", "data-size") == ["md"]
    end
  end

  describe "textarea" do
    test "max_rows grows from rows to the limit and keeps the caller's style" do
      assigns = %{}

      doc =
        parse(~H|<.textarea id="t" name="t" rows={2} max_rows={8} style="margin:0" />|)

      assert values(doc, "textarea", "data-grow") != []
      assert values(doc, "textarea", "style") == ["min-height:2lh;max-height:8lh;margin:0"]

      doc = parse(~H|<.textarea id="t" name="t" />|)
      assert values(doc, "textarea", "data-grow") == []
      assert values(doc, "textarea", "style") == []
    end

    test "<.input type=textarea> passes max_rows on" do
      assigns = %{}
      doc = parse(~H|<.input type="textarea" name="t" max_rows={6} />|)
      assert values(doc, "textarea", "style") == ["min-height:4lh;max-height:6lh;"]
      assert values(doc, "textarea", "max_rows") == []
    end

    test "value, disabled, errors" do
      assigns = %{}

      doc =
        parse(
          ~H|<.textarea id="t" name="t" value="x<y" help_text="H" errors={["no"]} disabled />|
        )

      # Escaped once: the parser leaves entities as they are inside a textarea.
      assert doc |> Floki.find("textarea") |> Floki.text() |> String.trim() == "x&lt;y"
      assert values(doc, "textarea", "disabled") != []
      assert values(doc, "textarea", "data-invalid") != []
      assert values(doc, "textarea", "aria-describedby") == ["t-error"]
    end

    test "without an id the label is still the accessible name" do
      assigns = %{}
      doc = parse(~H|<.textarea name="t" label="Note" />|)
      assert values(doc, "textarea", "aria-label") == ["Note"]
    end
  end

  # Checkbox and switch decide "on" the same way and post the same pair of inputs.
  for control <- [:checkbox, :switch] do
    describe "#{control}" do
      defp toggle(unquote(control), assigns) do
        assigns = Map.merge(%{__changed__: nil, id: "c", name: "c"}, assigns)
        fun = if unquote(control) == :checkbox, do: &Checkbox.checkbox/1, else: &Switch.switch/1
        render_component(fun, Map.delete(assigns, :__changed__)) |> Floki.parse_fragment!()
      end

      test "is on when checked, or when the value is the checked value" do
        for {attrs, on?} <- [
              {%{}, false},
              {%{value: "true"}, true},
              {%{value: true}, true},
              {%{value: false}, false},
              {%{value: "yes", checked_value: "yes"}, true},
              {%{checked: true}, true},
              {%{checked: false, value: "true"}, false}
            ] do
          doc = toggle(unquote(control), attrs)
          assert values(doc, "input[type=checkbox]", "checked") != [] == on?, inspect(attrs)
        end
      end

      test "posts the unchecked value unless it is disabled, inside the named form" do
        doc = toggle(unquote(control), %{unchecked_value: "no", form: "f"})
        assert values(doc, "input[type=hidden]", "value") == ["no"]
        assert values(doc, "input", "form") == ["f", "f"]
        assert values(doc, "input", "disabled") == []

        doc = toggle(unquote(control), %{disabled: true})
        assert length(values(doc, "input", "disabled")) == 2
      end

      test "errors and description are read out" do
        doc = toggle(unquote(control), %{errors: ["no"]})
        assert values(doc, "input[type=checkbox]", "aria-describedby") == ["c-error"]
        assert values(doc, "input[type=checkbox]", "aria-invalid") == ["true"]
      end
    end
  end

  test "checkbox: boxes in a list post only what is ticked" do
    assigns = %{}
    doc = parse(~H|<.checkbox name="tags[]" checked_value="a" />|)
    assert values(doc, "input", "value") == ["a"]
  end

  test "switch: the label and the description are tied to it" do
    assigns = %{}
    doc = parse(~H|<.switch id="s" name="s" checked description="D" />|)
    assert values(doc, ".lui-switch-field", "data-default-value") == ["true"]
    assert values(doc, ".lui-switch-field", "data-value") == []
    assert values(doc, "input[type=checkbox]", "aria-describedby") == ["s-description"]
    assert values(doc, "input[type=checkbox]", "aria-labelledby") == []

    # The empty wrapping label would otherwise win over the visible one.
    doc = parse(~H|<.switch id="s" name="s" label="Dark" />|)
    assert values(doc, "input[type=checkbox]", "aria-labelledby") == ["s-label"]
    assert values(doc, ".lui-switch-label", "id") == ["s-label"]

    doc = parse(~H|<.switch name="s" value="true" controlled disabled />|)
    assert values(doc, ".lui-switch-field", "data-value") == ["true"]
    assert values(doc, ".lui-switch-field", "data-default-value") == []
    assert values(doc, ".lui-switch-field", "data-disabled") != []
  end

  test "checkbox: a description shows without a label" do
    assigns = %{}
    doc = parse(~H|<.checkbox name="c" description="D" />|)
    assert Floki.text(doc) =~ "D"
  end

  describe "radio" do
    test "the value picks the option, also when it is false" do
      for {value, checked} <- [{"b", ["b"]}, {false, ["false"]}, {nil, []}] do
        assigns = %{value: value}

        doc =
          parse(~H"""
          <.radio name="r" value={@value}>
            <:radio value="b" />
            <:radio value={false} />
          </.radio>
          """)

        assert values(doc, "input[type=radio][checked]", "value") == checked
        assert values(doc, "fieldset", "data-default-value") == [to_string(value)]
      end
    end

    test "nothing chosen still posts the name" do
      assigns = %{}
      doc = parse(~H|<.radio name="r"><:radio value="a" /></.radio>|)
      assert values(doc, "input[type=hidden]", "name") == ["r"]
      assert values(doc, "input[type=hidden]", "value") == [""]
    end

    test "controlled and disabled" do
      assigns = %{}

      doc =
        parse(~H"""
        <.radio name="r" value="a" controlled disabled><:radio value="a" /></.radio>
        """)

      assert values(doc, "fieldset", "data-value") == ["a"]
      assert values(doc, "fieldset", "data-default-value") == []
      assert length(values(doc, "input", "disabled")) == 2

      doc =
        parse(~H"""
        <.radio name="r">
          <:radio value="a" disabled /><:radio value="b">More</:radio>
        </.radio>
        """)

      assert values(doc, "input[disabled]", "value") == ["a"]
      assert Floki.text(doc) =~ "More"
    end

    test "errors and description describe the group" do
      assigns = %{}

      doc =
        parse(~H"""
        <.radio id="r" name="r" description="D" errors={["pick one"]}><:radio value="a" /></.radio>
        """)

      assert values(doc, "fieldset", "aria-describedby") == ["r-description r-error"]
      assert values(doc, "input[type=radio]", "aria-invalid") == ["true"]
    end
  end

  describe "color_input" do
    test "an empty value is black, in the swatch and in the text" do
      for value <- [nil, ""] do
        assigns = %{value: value}
        doc = parse(~H|<.color_input name="c" value={@value} />|)
        assert values(doc, "input[type=color]", "value") == ["#000000"]
        assert Floki.text(Floki.find(doc, ".lui-color-hex")) == "#000000"
      end
    end

    test "disabled marks the input and its wrap" do
      assigns = %{}
      doc = parse(~H|<.color_input name="c" value="#123456" label="C" disabled />|)
      assert values(doc, "input", "disabled") != []
      assert values(doc, ".lui-color-wrap", "aria-disabled") == ["true"]
      assert values(doc, "input", "aria-label") == ["C"]
    end
  end

  test "slider: a label names the thumb, with an id or without" do
    assigns = %{}
    doc = parse(~H|<.slider name="v" label="Volume" />|)
    assert values(doc, "[role=slider]", "aria-labelledby") == ["v-label"]

    doc = parse(~H|<.slider label="Volume" />|)
    assert values(doc, "[role=slider]", "aria-label") == ["Volume"]
  end

  describe "slider" do
    test "the value is clamped and drives the thumb and the posted input" do
      assigns = %{}
      doc = parse(~H|<.slider name="v" value="130" min={nil} max={nil} />|)
      assert values(doc, "input", "value") == ["100"]
      assert values(doc, "[role=slider]", "aria-valuenow") == ["100"]
      assert values(doc, "[role=slider]", "aria-valuemin") == ["0"]
      assert values(doc, ".lui-slider", "data-default-value") == ["100"]
    end

    test "disabled leaves the tab order and posts nothing" do
      assigns = %{}
      doc = parse(~H|<.slider name="v" disabled />|)
      assert values(doc, "[role=slider]", "tabindex") == ["-1"]
      assert values(doc, "input", "disabled") != []
    end

    test "aria-label names a slider without a label" do
      assigns = %{}
      doc = parse(~H|<.slider name="f[v]" aria-label="Volume" />|)
      assert values(doc, "[role=slider]", "aria-label") == ["Volume"]
    end
  end

  # What the CSS and the hooks read. Each state reaches it, and is absent without it.
  test "disabled and invalid reach the parts that style them" do
    for {on?, assigns} <- [
          {true, %{disabled: true, errors: ["no"]}},
          {false, %{disabled: false, errors: []}}
        ] do
      doc =
        parse(~H"""
        <.input
          id="ic"
          name="ic"
          type="checkbox"
          disabled={@disabled}
          errors={@errors}
        />
        <.input id="it" name="it" type="textarea" disabled={@disabled} errors={@errors} />
        <.checkbox name="c" disabled={@disabled} />
        <.switch id="s" name="s" disabled={@disabled} errors={@errors} />
        <.radio name="r" disabled={@disabled} errors={@errors}><:radio value="a" /></.radio>
        <.color_input name="k" disabled={@disabled} />
        <.slider name="v" disabled={@disabled} errors={@errors} />
        """)

      for selector <- [
            "#ic[disabled]",
            "#it[disabled]",
            ".lui-checkbox-row[data-disabled]",
            ".lui-switch-field[data-disabled]",
            "label.lui-switch[data-disabled]",
            "fieldset[data-disabled]",
            "label.lui-radio[data-disabled]",
            "label.lui-radio[data-disabled-item]",
            ".lui-color-wrap[data-disabled]",
            ".lui-slider[data-disabled]"
          ] do
        assert has?(doc, selector) == on?, selector
      end

      for selector <- [
            "#ic[aria-invalid]",
            "#it[aria-invalid]",
            ".lui-switch-field[data-invalid]",
            "fieldset[data-invalid]",
            ".lui-slider[data-invalid]"
          ] do
        assert has?(doc, selector) == on?, selector
      end
    end
  end

  test "slider: the server owns the value only when controlled" do
    assigns = %{}
    doc = parse(~H|<.slider name="v" value={30} controlled />|)
    assert values(doc, ".lui-slider", "data-controlled") != []
    assert values(doc, ".lui-slider", "data-value") == ["30"]
    assert values(doc, ".lui-slider", "data-default-value") == []

    doc = parse(~H|<.slider name="v" value={30} />|)
    assert values(doc, ".lui-slider", "data-controlled") == []
    assert values(doc, ".lui-slider", "data-value") == []
    assert values(doc, ".lui-slider", "data-default-value") == ["30"]
  end

  defmodule Patched do
    use Phoenix.LiveView
    use LanternUI

    def mount(_params, _session, socket), do: {:ok, assign(socket, :tick, 0)}
    def handle_event("tick", _params, socket), do: {:noreply, update(socket, :tick, &(&1 + 1))}

    def render(assigns) do
      ~H"""
      <button phx-click="tick">Tick</button>
      <.slider label={"One #{@tick}"} errors={if @tick > 0, do: ["no"], else: []} />
      <.slider label={"Two #{@tick}"} />
      <.switch label={"S #{@tick}"} description={"D #{@tick}"} />
      <.switch label={"T #{@tick}"} />
      <.radio label={"R #{@tick}"} description={"D #{@tick}"}><:radio value="a" /></.radio>
      <.radio label={"Q #{@tick}"}><:radio value="a" /></.radio>
      <.input name="price" type="money" label={"Price #{@tick}"} />
      <.input name="cost" type="money" label={"Cost #{@tick}"} />
      """
    end
  end

  test "instances without id differ, and a patch keeps their ids" do
    {:ok, view, html} = live_isolated(Phoenix.ConnTest.build_conn(), Patched)

    ids = fn html ->
      html |> Floki.parse_fragment!() |> Floki.find("[phx-hook]") |> Floki.attribute("id")
    end

    before = ids.(html)
    assert length(before) == 8
    assert Enum.uniq(before) == before
    html = view |> element("button", "Tick") |> render_click()
    assert html =~ "One 1"
    assert ids.(html) == before

    # No reference may be left pointing at an id that is not there.
    doc = Floki.parse_fragment!(html)

    refs =
      for name <- ~w(aria-describedby aria-labelledby),
          value <- Floki.attribute(doc, "[#{name}]", name),
          id <- String.split(value),
          do: id

    assert Enum.reject(refs, &has?(doc, "[id='#{&1}']")) == []
  end

  # The least each component needs besides its slot.
  defp base(:input), do: %{name: "n", type: "text"}
  defp base(:radio), do: %{name: "n", radio: [%{__slot__: :radio, value: "a"}]}

  defp base(name) when name in [:textarea, :checkbox, :switch, :color_input, :slider],
    do: %{name: "n"}

  defp base(_chrome), do: %{}

  # Callers pass `errors={@x}` and `size={@y}`, which can be nil. The types do not stop that.
  @modules [Form, Textarea, Checkbox, Switch, Radio, ColorInput, Slider]

  for module <- @modules,
      {name, %{kind: :def, attrs: attrs}} <- module.__components__(),
      %{required: false, type: type, name: attr} when type != :global <- attrs do
    test "#{name} renders with #{attr}={nil}" do
      slot = fn inner -> [%{__slot__: inner, inner_block: fn _, _ -> "x" end}] end

      defaults =
        for %{name: n, opts: opts} <- unquote(Macro.escape(attrs)),
            Keyword.has_key?(opts, :default),
            into: %{},
            do: {n, opts[:default]}

      assigns =
        %{inner_block: slot.(:inner_block)}
        |> Map.merge(defaults)
        |> Map.merge(base(unquote(name)))
        |> Map.merge(%{
          __changed__: nil,
          rest: %{},
          inner_prefix: [],
          outer_prefix: [],
          inner_suffix: [],
          outer_suffix: []
        })
        |> Map.put(unquote(attr), nil)

      apply(unquote(module), unquote(name), [assigns]) |> rendered_to_string()
    end

    # The money input reads attrs of its own.
    if name == :input do
      test "a money input renders with #{attr}={nil}" do
        assigns = %{attr: unquote(attr)}
        rest = if unquote(attr) in [:name, :id], do: %{id: "m", name: "m"}, else: %{name: "m"}
        assigns = Map.put(assigns, :rest, Map.put(rest, unquote(attr), nil))
        parse(~H|<.input type="money" {@rest} />|)
      end
    end
  end
end
