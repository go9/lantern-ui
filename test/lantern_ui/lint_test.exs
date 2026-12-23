defmodule LanternUI.LintTest do
  use ExUnit.Case, async: true

  alias LanternUI.Lint

  setup do
    dir =
      Path.join(
        System.tmp_dir!(),
        "lantern-lint-#{System.pid()}-#{System.unique_integer([:positive])}"
      )

    File.mkdir_p!(dir)
    on_exit(fn -> File.rm_rf!(dir) end)
    {:ok, dir: dir}
  end

  test "flags text-[Npx], pixel boxes, palette colors, and hex greys", %{dir: dir} do
    File.write!(Path.join(dir, "page.ex"), """
    ~H\"\"\"
    <span class="font-mono text-[11px] text-gray-500">#12</span>
    <div class="w-[220px] h-[32px] bg-red-500 text-[#71717a]">x</div>
    \"\"\"
    """)

    rules = dir |> Lint.scan() |> Enum.map(&{&1.rule, &1.match}) |> MapSet.new()

    assert MapSet.member?(rules, {:arbitrary_text_size, "text-[11px]"})
    assert MapSet.member?(rules, {:arbitrary_box, "w-[220px]"})
    assert MapSet.member?(rules, {:arbitrary_box, "h-[32px]"})
    assert MapSet.member?(rules, {:palette_color, "text-gray-500"})
    assert MapSet.member?(rules, {:palette_color, "bg-red-500"})
    assert MapSet.member?(rules, {:hex_color, "text-[#71717a]"})
  end

  test "allows semantic grey roles and named sizes", %{dir: dir} do
    File.write!(Path.join(dir, "ok.heex"), """
    <span class="text-meta text-foreground-softest">3m</span>
    <span class="text-caption text-foreground-soft">label</span>
    <span class="text-mono-meta text-foreground">#12</span>
    <span class="text-muted-foreground">disabled</span>
    <span class="text-foreground-softer">deprecated alias, still legal</span>
    <span class="text-xs text-danger bg-success">ok</span>
    """)

    assert Lint.scan(dir) == []
  end

  test "lantern-lint:ignore skips the marked line", %{dir: dir} do
    File.write!(Path.join(dir, "ignored.ex"), """
    # lantern-lint:ignore
    ~H[<span class="text-[11px]">kept</span>]
    ~H[<span class="text-[11px]">flagged</span>]
    """)

    [finding] = Lint.scan(dir)
    assert finding.line == 3
  end

  test ".lantern-lint.json allow globs skip a file", %{dir: dir} do
    File.mkdir_p!(Path.join(dir, "lib/vendor"))
    File.write!(Path.join(dir, "lib/vendor/old.ex"), ~s|class="text-[11px] bg-red-500"|)
    File.write!(Path.join(dir, "lib/page.ex"), ~s|class="text-[11px]"|)

    File.write!(
      Path.join(dir, ".lantern-lint.json"),
      ~s|{"allow": ["lib/vendor/**"]}|
    )

    [finding] = Lint.scan(dir)
    assert finding.path == "lib/page.ex"
  end

  test "skips deps and _build directories", %{dir: dir} do
    File.mkdir_p!(Path.join(dir, "deps/foo"))
    File.write!(Path.join(dir, "deps/foo/x.ex"), ~s|class="text-[11px]"|)
    File.write!(Path.join(dir, "app.ex"), ~s|class="text-meta"|)

    assert Lint.scan(dir) == []
  end

  test "11px hint names text-meta", %{dir: dir} do
    File.write!(Path.join(dir, "a.ex"), ~s|class="text-[11px]"|)
    [finding] = Lint.scan(dir)
    assert finding.hint =~ "text-meta"
  end

  test "flags grouped-list markup", %{dir: dir} do
    File.write!(Path.join(dir, "page.ex"), """
    <.group_band title="Open">
    <GroupBand />
    <div class="group-band">x</div>
    """)

    rules = dir |> Lint.scan() |> Enum.map(& &1.rule) |> Enum.uniq()
    assert rules == [:group_band]
  end

  test "flags a hand-rolled table only without a lantern table", %{dir: dir} do
    File.write!(Path.join(dir, "hand.ex"), "<table><tr><td>x</td></tr></table>")

    File.write!(Path.join(dir, "lantern.ex"), """
    <.data_table id="t" rows={@rows}>
    <table><tr><td>legacy</td></tr></table>
    """)

    findings = Lint.scan(dir)
    assert [%{rule: :hand_table, path: "hand.ex"}] = findings
  end

  test "flags hand-rolled buttons, including multiline tags", %{dir: dir} do
    File.write!(Path.join(dir, "page.heex"), """
    <button>Save</button>
    <button
      type="button"
      phx-click="close"
    >×</button>
    """)

    findings = Lint.scan(dir)
    assert length(findings) == 2
    assert Enum.all?(findings, &(&1.rule == :hand_button))
    assert Enum.map(findings, & &1.line) == [1, 2]
  end

  test "flags deprecated components with their replacement", %{dir: dir} do
    File.write!(Path.join(dir, "page.heex"), """
    <.menu label="Actions" />
    <.page_header title="Users" />
    """)

    findings = Lint.scan(dir)

    assert Enum.map(findings, &{&1.rule, &1.match}) == [
             {:deprecated_component, "<.menu"},
             {:deprecated_component, "<.page_header"}
           ]

    assert hd(findings).hint =~ "dropdown"
    assert hd(findings).hint =~ "deprecated"
  end

  test "unknown components get did-you-mean from the eval confusables", %{dir: dir} do
    File.write!(Path.join(dir, "page.heex"), """
    <.stat label="Open" value={3} />
    <.toast message="hi" />
    """)

    findings = Lint.scan(dir)
    assert length(findings) == 2
    assert Enum.all?(findings, &(&1.rule == :unknown_component))
    assert hd(findings).hint =~ "stat_card"
    assert List.last(findings).hint =~ "toast_group"
  end

  test "unknown components get a generic did-you-mean; custom names stay silent", %{dir: dir} do
    File.write!(Path.join(dir, "page.heex"), """
    <.buton>Save</.buton>
    <.my_modal id="m" />
    <.form :let={f} for={@changeset} />
    """)

    findings = Lint.scan(dir)
    assert [%{rule: :unknown_component, match: "<.buton", hint: hint}] = findings
    assert hint =~ "<.button>"
  end

  test "names defined in the same file are local, not guesses", %{dir: dir} do
    File.write!(Path.join(dir, "helpers.ex"), """
    defp sep(assigns), do: ~H|<span />|
    def render(assigns), do: ~H|<.sep />|
    """)

    assert Lint.scan(dir) == []
  end

  describe "components the app defines in another file" do
    test "a sibling module's attr-declared component is not an unknown", %{dir: dir} do
      File.write!(Path.join(dir, "stat_bits.ex"), """
      defmodule MyApp.StatBits do
        attr :label, :string, required: true
        def stat(assigns), do: ~H|<span>{@label}</span>|
      end
      """)

      File.write!(Path.join(dir, "page.heex"), "<.stat label=\"Open\" />\n")

      assert Lint.scan(dir) == []
    end

    test "every def in a Phoenix.Component module counts, even without attrs", %{dir: dir} do
      File.write!(Path.join(dir, "core.ex"), """
      defmodule MyAppWeb.CoreComponents do
        use Phoenix.Component
        def buton(assigns), do: ~H|<span />|
      end
      """)

      File.write!(Path.join(dir, "page.heex"), "<.buton>Save</.buton>\n")

      assert Lint.scan(dir) == []
    end

    test "an app's `use MyAppWeb, :html` module counts too", %{dir: dir} do
      File.write!(Path.join(dir, "layouts.ex"), """
      defmodule MyAppWeb.Layouts do
        use MyAppWeb, :html
        def toast(assigns), do: ~H|<div />|
      end
      """)

      File.write!(Path.join(dir, "page.heex"), "<.toast message=\"hi\" />\n")

      assert Lint.scan(dir) == []
    end

    test "a plain module's undecorated def is not a component, so true unknowns still report", %{
      dir: dir
    } do
      File.write!(Path.join(dir, "util.ex"), """
      defmodule MyApp.Util do
        def stat(x), do: x
      end
      """)

      File.write!(
        Path.join(dir, "page.heex"),
        "<.stat label=\"Open\" />\n<.buton>Save</.buton>\n"
      )

      assert [%{match: "<.stat", hint: stat_hint}, %{match: "<.buton", hint: hint}] =
               Lint.scan(dir)

      assert stat_hint =~ "stat_card"
      assert hint =~ "<.button>"
    end

    test "a locally defined name does not hide a deprecated lantern component", %{dir: dir} do
      [%{component: deprecated} | _] = LanternUI.Deprecated.deprecated()

      File.write!(Path.join(dir, "core.ex"), """
      defmodule MyAppWeb.CoreComponents do
        use Phoenix.Component
        def #{deprecated}(assigns), do: ~H|<div />|
      end
      """)

      File.write!(Path.join(dir, "page.heex"), "<.#{deprecated} />\n")

      assert [%{rule: :deprecated_component}] = Lint.scan(dir)
    end

    test "lantern-lint:ignore and excluded dirs still behave", %{dir: dir} do
      File.mkdir_p!(Path.join(dir, "vendor"))

      File.write!(Path.join(dir, "vendor/core.ex"), """
      defmodule Vendor.Core do
        use Phoenix.Component
        def stat(assigns), do: ~H|<i />|
      end
      """)

      File.write!(Path.join(dir, ".lantern-lint.json"), ~s({"exclude": ["vendor/**"]}))

      File.write!(Path.join(dir, "page.heex"), """
      <.stat label="Open" />
      <%!-- lantern-lint:ignore --%>
      <.buton>Save</.buton>
      <.buton>Again</.buton>
      """)

      # vendor is excluded from linting but still defines `stat`; the ignore
      # comment covers only the line below it.
      assert [%{match: "<.buton", line: 4}] = Lint.scan(dir)
    end
  end

  test "unknown attrs on strict components get did-you-mean", %{dir: dir} do
    File.write!(Path.join(dir, "page.heex"), """
    <.theme presets="shadcn" />
    """)

    assert [
             %{
               rule: :unknown_attr,
               match: "presets",
               hint: hint
             }
           ] = Lint.scan(dir)

    assert hint =~ "preset"
  end

  test "attrs pass through on components with :rest, and phx/data attrs are exempt", %{
    dir: dir
  } do
    File.write!(Path.join(dir, "page.heex"), """
    <.badge color="success" phx-click="x" data-part="y" class="z">Hi</.badge>
    <.stat_card
      label="Open"
      value={3}
      data-lantern-list-item
    />
    """)

    assert Lint.scan(dir) == []
  end

  test "allow_rules scopes one rule off matching files", %{dir: dir} do
    File.mkdir_p!(Path.join(dir, "lib/internal"))
    File.write!(Path.join(dir, "lib/internal/chrome.ex"), "<button>x</button>")
    File.write!(Path.join(dir, "lib/page.ex"), "<button>y</button>")

    File.write!(
      Path.join(dir, ".lantern-lint.json"),
      ~s|{"allow_rules": {"hand_button": ["lib/internal/**"]}}|
    )

    assert [%{path: "lib/page.ex", rule: :hand_button}] = Lint.scan(dir)
  end

  test "flags hand-rolled inputs, textareas, and selects; hidden inputs are exempt", %{dir: dir} do
    File.write!(Path.join(dir, "form.heex"), """
    <input type="text" name="q" />
    <input
      type="email"
    />
    <textarea name="body"></textarea>
    <select name="kind"></select>
    <input type="hidden" name="id" value="1" />
    <.input field={@form[:name]} />
    """)

    findings = Lint.scan(dir)

    assert Enum.map(findings, &{&1.rule, &1.line}) == [
             {:hand_input, 1},
             {:hand_input, 2},
             {:hand_input, 5},
             {:hand_input, 6}
           ]

    assert hd(findings).hint =~ "input/1"
  end

  test "what Phoenix generates in core_components.ex is not hand-rolled", %{dir: dir} do
    File.mkdir_p!(Path.join(dir, "components"))

    for file <- ["components/core_components.ex", "components/other.ex"] do
      File.write!(Path.join(dir, file), "<button>x</button>")
    end

    assert [%{path: "components/other.ex"}] = Lint.scan(dir)
  end

  test "hand_input allow_rules skip a component's own controls", %{dir: dir} do
    File.mkdir_p!(Path.join(dir, "lib/components"))
    File.write!(Path.join(dir, "lib/components/field.ex"), ~s|<input name="x" />|)
    File.write!(Path.join(dir, "lib/page.ex"), ~s|<input name="y" />|)

    File.write!(
      Path.join(dir, ".lantern-lint.json"),
      ~s|{"allow_rules": {"hand_input": ["lib/components/**"]}}|
    )

    assert [%{path: "lib/page.ex", rule: :hand_input}] = Lint.scan(dir)
  end

  test "a second <.page_shell> in one file is flagged on every occurrence", %{dir: dir} do
    File.write!(Path.join(dir, "one.heex"), ~s|<.page_shell id="a" title="A" />\n|)

    File.write!(Path.join(dir, "two.heex"), """
    <.page_shell id="b" title="B" />
    <.page_shell id="c" title="C" />
    """)

    findings = Enum.filter(Lint.scan(dir), &(&1.rule == :single_page_shell))

    assert Enum.map(findings, &{&1.path, &1.line}) == [{"two.heex", 1}, {"two.heex", 2}]
    assert hd(findings).hint =~ "one <.page_shell>"
  end

  test "hand_input reads the whole tag: a `>` inside braces does not hide type=hidden", %{
    dir: dir
  } do
    File.write!(Path.join(dir, "form.heex"), """
    <input value={@a |> String.trim()} type="hidden" name="x" />
    <input type={"hidden"} value={@b} />
    <input value={@c |> String.trim()} name="visible" />
    """)

    assert [%{rule: :hand_input, line: 3}] =
             Enum.filter(Lint.scan(dir), &(&1.rule == :hand_input))
  end

  test "single_page_shell: shells in separate function clauses or case arms are alternatives", %{
    dir: dir
  } do
    File.write!(Path.join(dir, "live.ex"), """
    defmodule MyAppWeb.Live do
      def render(%{live_action: :index} = assigns) do
        ~H\"\"\"
        <.page_shell id="a" title="A" />
        \"\"\"
      end

      def render(assigns) do
        ~H\"\"\"
        <.page_shell id="b" title="B" />
        \"\"\"
      end
    end
    """)

    File.write!(Path.join(dir, "case.heex"), """
    <%= case @live_action do %>
      <% :index -> %>
        <.page_shell id="c" title="C" />
      <% :edit -> %>
        <.page_shell id="d" title="D" />
    <% end %>
    """)

    File.write!(Path.join(dir, "conditional.heex"), """
    <.page_shell :if={@a} id="e" title="E" />
    <.page_shell :if={!@a} id="f" title="F" />
    """)

    assert Enum.filter(Lint.scan(dir), &(&1.rule == :single_page_shell)) == []
  end

  test "single_page_shell: two shells in one template are flagged; allow_rules skips them", %{
    dir: dir
  } do
    File.mkdir_p!(Path.join(dir, "lib/legacy"))

    File.write!(
      Path.join(dir, "lib/legacy/two.heex"),
      ~s|<.page_shell id="a" title="A" />\n<.page_shell id="b" title="B" />\n|
    )

    assert length(Enum.filter(Lint.scan(dir), &(&1.rule == :single_page_shell))) == 2

    File.write!(
      Path.join(dir, ".lantern-lint.json"),
      ~s|{"allow_rules": {"single_page_shell": ["lib/legacy/**"]}}|
    )

    assert Enum.filter(Lint.scan(dir), &(&1.rule == :single_page_shell)) == []
  end

  describe "single_page_shell regions" do
    defp shell_findings(dir, source) do
      File.write!(Path.join(dir, "region.heex"), source)
      Enum.filter(Lint.scan(dir), &(&1.rule == :single_page_shell))
    end

    test "a multi-line :if pair is an if/else pair, not a duplicate", %{dir: dir} do
      assert shell_findings(dir, """
             <.page_shell
               :if={@a}
               id="a"
               title="A"
             />
             <.page_shell
               :if={!@a}
               id="b"
               title="B"
             />
             """) == []
    end

    test "a conditional shell next to an unconditional one is a duplicate", %{dir: dir} do
      findings =
        shell_findings(dir, """
        <.page_shell
          :if={@a}
          id="a"
          title="A"
        />
        <.page_shell id="b" title="B" />
        """)

      assert Enum.map(findings, & &1.line) == [1, 6]
    end

    test "aliased shells (Layout.page_shell, fully qualified) count as shells", %{dir: dir} do
      findings =
        shell_findings(dir, """
        <Layout.page_shell id="a" title="A" />
        <LanternUI.Components.Layout.page_shell id="b" title="B" />
        """)

      assert length(findings) == 2
    end

    test "an HTML comment is not a branch between two shells", %{dir: dir} do
      findings =
        shell_findings(dir, """
        <.page_shell id="a" title="A" />
        <!-- kept for the legacy breadcrumb -->
        <.page_shell id="b" title="B" />
        """)

      assert length(findings) == 2
    end

    test "a fn arrow inside an attribute between two shells is not a branch", %{dir: dir} do
      findings =
        shell_findings(dir, """
        <.page_shell id="a" title="A" />
        <.button phx-click={JS.push("x", value: %{f: fn r -> r end})}>Go</.button>
        <.page_shell id="b" title="B" />
        """)

      assert length(findings) == 2
    end

    test "prose that starts with if or else between two shells is not a branch", %{dir: dir} do
      findings =
        shell_findings(dir, """
        <.page_shell id="a" title="A" />
        if you need help, ask your admin.
        else nothing to see here.
        <.page_shell id="b" title="B" />
        """)

      assert length(findings) == 2
    end

    test "a shell's own body does not hide a duplicate after it", %{dir: dir} do
      findings =
        shell_findings(dir, """
        <.page_shell id="a" title="A">
          <%= if @x do %>
            one
          <% end %>
        </.page_shell>
        <.page_shell id="b" title="B" />
        """)

      assert length(findings) == 2
    end

    test "a case arm between shells still separates them", %{dir: dir} do
      assert shell_findings(dir, """
             <%= case @live_action do %>
               <% :index -> %>
                 <.page_shell id="a" title="A" />
               <% :edit -> %>
                 <.page_shell id="b" title="B" />
             <% end %>
             """) == []
    end
  end

  describe "how a page is put together" do
    defp page_rules(dir, name \\ "page.html.heex", source) do
      File.write!(Path.join(dir, name), source)

      for %{rule: rule, line: line} <- Lint.scan(dir),
          rule in ~w(title_twice card_in_card solid_buttons form_without_id toggle_click)a,
          do: {rule, line}
    end

    test "title_twice: an h1 or the same title inside page_shell", %{dir: dir} do
      assert [title_twice: 2, title_twice: 3] =
               page_rules(dir, """
               <.page_shell title={@order.name}>
                 <h1>Order</h1>
                 <.settings_page title={@order.name} description="x" />
                 <.page_section title="Items">…</.page_section>
                 <.modal id="edit" title={@order.name}><h1>Edit</h1></.modal>
               </.page_shell>
               <h1>Outside</h1>
               """)
    end

    test "card_in_card: also through other tags, not in a dialog or next to it", %{dir: dir} do
      assert [card_in_card: 4] =
               page_rules(dir, """
               <.card title="A">
                 <img src="x">
                 <div :if={@a > 1}>
                   <.chart_card title="B" />
                 </div>
                 <.modal id="m"><.card title="C" /></.modal>
               </.card>
               <%!-- <.card> --%>
               <.card title="D" />
               """)
    end

    test "solid_buttons: two that are always there together", %{dir: dir} do
      assert [solid_buttons: 3] =
               page_rules(dir, """
               <:actions>
                 <.button variant="solid">New</.button>
                 <.button variant="solid" phx-click={fn -> 1 > 0 end}>Import</.button>
                 <.button>Export</.button>
               </:actions>
               """)

      assert [] ==
               page_rules(dir, """
               <.button :if={@new?} variant="solid">New</.button>
               <%= if @edit? do %>
                 <.button variant="solid">Save</.button>
               <% else %>
                 <.button variant="solid">Edit</.button>
               <% end %>
               <li :for={row <- @rows}><.button variant="solid">Open</.button></li>
               <form id="a"><.button variant="solid">Save</.button></form>
               <.button variant="solid" form="b">Save</.button>
               <.alert_dialog id="d"><.button variant="solid">Delete</.button></.alert_dialog>
               <.button variant="solid">Create</.button>
               """)
    end

    test "form_without_id: only for phx-change, which is what LiveView restores", %{dir: dir} do
      assert [form_without_id: 1, form_without_id: 5] =
               page_rules(dir, """
               <.form for={@form} phx-change="validate">…</.form>
               <.form for={@form} id="a" phx-change="validate">…</.form>
               <.form for={@form} {@rest} phx-change="validate">…</.form>
               <form phx-submit="save">…</form>
               <form
                 phx-change="search"
               >…</form>
               """)
    end

    test "toggle_click: a handler that only shows or hides", %{dir: dir} do
      assert [toggle_click: 2, toggle_click: 5] =
               page_rules(dir, "live.ex", ~S'''
               defmodule Live do
                 def handle_event("menu", _params, socket) do
                   {:noreply, assign(socket, :menu_open, !socket.assigns.menu_open)}
                 end
                 def handle_event("more", _, socket), do: {:noreply, update(socket, :expanded, &(!&1))}
                 def handle_event("pause", _, socket), do: {:noreply, update(socket, :paused, &(!&1))}
                 def handle_event("show", _, socket) do
                   {:noreply, socket |> assign(:show, !socket.assigns.show) |> load()}
                 end
               end
               ''')
    end

    test "templates inside ~H are read, and allow_rules works", %{dir: dir} do
      source = ~S'''
      defmodule Page do
        def render(assigns) do
          ~H"""
          <.card><.card /></.card>
          """
        end
      end
      '''

      assert [card_in_card: 4] = page_rules(dir, "page.ex", source)

      File.write!(
        Path.join(dir, ".lantern-lint.json"),
        ~s({"allow_rules": {"card_in_card": ["**"]}})
      )

      assert [] = page_rules(dir, "page.ex", source)
    end
  end

  test "page_header is deprecated in favour of page_shell", %{dir: dir} do
    File.write!(Path.join(dir, "page.heex"), ~s|<.page_header title="Tickets" />\n|)

    assert [%{rule: :deprecated_component, match: "<.page_header"} = finding] = Lint.scan(dir)
    assert finding.hint =~ "<.page_shell>"
  end

  test "shipped CSS custom properties are not defined in terms of themselves" do
    cycle = ~r/--(lantern-[a-z0-9-]+)\s*:[^;{}]*var\(\s*--\1(?=[\s,)])/i

    for path <- Path.wildcard("priv/static/lantern_ui*.css") do
      hits =
        path
        |> File.read!()
        |> then(&Regex.scan(cycle, &1))
        |> Enum.map(fn [full | _] -> full end)

      assert hits == [], "#{path} has self-referencing custom properties: #{inspect(hits)}"
    end
  end

  test "ships named type utilities and tokens" do
    css = File.read!(Path.expand("../../assets/css/lantern_ui.css", __DIR__))
    theme = File.read!(Path.expand("../../assets/css/lantern_ui_theme.css", __DIR__))

    assert css =~ ".text-meta"
    assert css =~ ".text-caption"
    assert css =~ ".text-mono-meta"
    assert theme =~ "--lantern-text-meta: 11px"
    assert theme =~ "--lantern-text-caption: 12px"
  end
end
