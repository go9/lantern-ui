defmodule LanternUI.InstallSkillsTest do
  use ExUnit.Case, async: true

  alias LanternUI.InstallSkills

  @skill ".claude/skills/lantern-page/SKILL.md"

  setup do
    dir =
      Path.join(
        System.tmp_dir!(),
        "lantern-skills-#{System.pid()}-#{System.unique_integer([:positive])}"
      )

    target = Path.join(dir, "app")
    File.mkdir_p!(target)
    on_exit(fn -> File.rm_rf!(dir) end)
    {:ok, dir: dir, source: File.cwd!(), target: target}
  end

  defp read(target, path), do: File.read!(Path.join(target, path))

  test "installs the skill for both kinds of agent, and the rules", ctx do
    assert {:ok, lines} = InstallSkills.run(ctx.source, ctx.target)
    assert "AGENTS.md: created" in lines

    for folder <- [".claude/skills", ".agents/skills"],
        file <- ~w(SKILL.md references/pages.md references/setup.md references/look.md) do
      assert File.exists?(Path.join([ctx.target, folder, "lantern-page", file]))
    end

    assert read(ctx.target, "AGENTS.md") =~ "lantern-ui:rules:start"
  end

  test "every path the installed skill names in the package exists", ctx do
    {:ok, _} = InstallSkills.run(ctx.source, ctx.target)
    # The app has no deps/lantern_ui, so the copy names the real folder.
    refute read(ctx.target, @skill) =~ "deps/lantern_ui"
    pages = read(ctx.target, ".claude/skills/lantern-page/references/pages.md")
    assert [_, path] = Regex.run(~r/`([^`]*docs\/recipes\.md)`/, pages)
    assert File.exists?(Path.expand(path, ctx.target))
  end

  test "a second run changes nothing, and keeps what is around the rules", ctx do
    File.write!(Path.join(ctx.target, "AGENTS.md"), "# My app\n")
    assert {:ok, lines} = InstallSkills.run(ctx.source, ctx.target)
    assert "AGENTS.md: rules added" in lines
    first = read(ctx.target, "AGENTS.md")

    assert {:ok, _} = InstallSkills.run(ctx.source, ctx.target)
    assert read(ctx.target, "AGENTS.md") == first
    assert first =~ "# My app"
  end

  test "points at what a new Phoenix app says against the rules", ctx do
    File.write!(Path.join(ctx.target, "AGENTS.md"), """
    # My app
    - **Always** manually write your own tailwind-based components instead of using daisyUI
    """)

    assert {:ok, lines} = InstallSkills.run(ctx.source, ctx.target)
    assert Enum.any?(lines, &(&1 =~ "AGENTS.md:2 says the opposite, delete it"))
  end

  test "stops at a changed file unless forced", ctx do
    {:ok, _} = InstallSkills.run(ctx.source, ctx.target)
    File.write!(Path.join(ctx.target, @skill), "mine")

    assert {:error, [problem | _]} = InstallSkills.run(ctx.source, ctx.target)
    assert problem =~ @skill
    assert read(ctx.target, @skill) == "mine"

    assert {:ok, _} = InstallSkills.run(ctx.source, ctx.target, force: true)
    assert read(ctx.target, @skill) =~ "name: lantern-page"
  end

  test "fails before writing when the skill names a file that is gone", ctx do
    source = Path.join(ctx.dir, "package")
    File.mkdir_p!(Path.join(source, "skills/lantern-page"))

    File.write!(
      Path.join(source, "skills/lantern-page/SKILL.md"),
      "[a](references/gone.md) and `lantern_ui/docs/gone.md`"
    )

    assert {:error, problems} = InstallSkills.run(source, ctx.target)
    assert Enum.any?(problems, &(&1 =~ "names references/gone.md, which does not exist"))
    assert Enum.any?(problems, &(&1 =~ "names docs/gone.md, which does not exist"))
    refute File.exists?(Path.join(ctx.target, @skill))
  end

  test "fails when the app's instructions name a skill that is not there", ctx do
    File.write!(Path.join(ctx.target, "CLAUDE.md"), """
    Read skills/our-design/SKILL.md first.
    Use the phoenix-page-design skill.
    """)

    File.mkdir_p!(Path.join(ctx.target, "skills/lantern-recipes"))

    assert {:error, problems} = InstallSkills.run(ctx.source, ctx.target)
    text = Enum.join(problems, "\n")
    assert text =~ "CLAUDE.md:1 names skills/our-design/SKILL.md, which does not exist"
    assert text =~ "CLAUDE.md:2 names phoenix-page-design, which lantern-page replaces"
    assert text =~ "skills/lantern-recipes is replaced by lantern-page; delete it"
  end

  test "the old task name warns and runs the new one with the same options" do
    Mix.Task.reenable("lantern.install_skills")

    warning =
      ExUnit.CaptureIO.capture_io(:stderr, fn ->
        assert_raise Mix.Error, ~r/--nope/, fn ->
          Mix.Task.rerun("lantern_ui.install_skills", ["--nope"])
        end
      end)

    assert warning =~ "is now mix lantern.install_skills"
  end
end
