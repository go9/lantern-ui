defmodule LanternUI.GenPageTest do
  # Changes the working directory of the VM and the Mix shell.
  use ExUnit.Case, async: false

  alias Mix.Tasks.Lantern.Gen.Page

  test "writes pages that parse, are formatted and pass the lint" do
    dir =
      Path.join(
        System.tmp_dir!(),
        "lantern-gen-#{System.pid()}-#{System.unique_integer([:positive])}"
      )

    on_exit(fn -> File.rm_rf!(dir) end)
    shell = Mix.shell()
    Mix.shell(Mix.Shell.Process)
    on_exit(fn -> Mix.shell(shell) end)

    File.mkdir_p!(Path.join(dir, "lib/lantern_ui_web/components"))
    File.write!(Path.join(dir, "lib/lantern_ui_web.ex"), "defmodule LanternUIWeb do\nend\n")

    File.write!(
      Path.join(dir, "lib/lantern_ui_web/components/layouts.ex"),
      "attr :current, :string\n<.app_shell>"
    )

    File.cd!(dir, fn ->
      for {type, name} <- [
            {"list", "SalesOrders"},
            {"detail", "SalesOrders"},
            {"settings", "Settings"},
            {"dashboard", "Overview"}
          ],
          do: Page.run([type, name])
    end)

    assert_received {:mix_shell, :info, ["\nAdd the route" <> route]}
    assert route =~ ~s(live "/sales-orders", SalesOrdersLive.Index)

    files = Path.wildcard(Path.join(dir, "{lib,test}/lantern_ui_web/live/**/*.{ex,exs}"))
    assert length(files) == 8

    for file <- files do
      source = File.read!(file)
      assert Code.string_to_quoted!(source)
      refute source =~ "<%= @"
    end

    page = File.read!(Path.join(dir, "lib/lantern_ui_web/live/sales_orders_live/index.ex"))
    assert page =~ ~s(current="sales_orders")
    assert page =~ "import LanternUiWeb.CoreComponents, only: []"

    assert [] = LanternUI.Lint.scan(dir)
  end

  test "says what it expects" do
    for args <- [[], ["list"], ["wizard", "Orders"], ["list", "orders"]] do
      assert_raise Mix.Error, ~r/Types: list, detail, settings, dashboard/, fn ->
        Page.run(args)
      end
    end
  end
end
