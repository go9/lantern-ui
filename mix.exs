defmodule LanternUI.MixProject do
  use Mix.Project

  @version "0.13.0"
  @source_url "https://github.com/go9/lantern-ui"

  def project do
    [
      app: :lantern_ui,
      version: @version,
      elixir: "~> 1.15",
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      name: "LanternUI",
      description:
        "Phoenix LiveView components for whole apps: forms, tables, overlays, charts, page layout " <>
          "and the parts of an AI agent. Rendered on the server, plain CSS, no React.",
      package: package(),
      docs: docs(),
      source_url: @source_url
    ]
  end

  def application do
    [extra_applications: [:logger]]
  end

  # test/support carries the ARIA conformance gate; it is never packaged (see package/0).
  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp deps do
    [
      {:phoenix_live_view, "~> 1.1 and >= 1.1.18"},
      {:jason, "~> 1.0"},
      # Only an app that translates Lantern's words needs it: see `LanternUI`.
      {:gettext, "~> 0.26 or ~> 1.0", optional: true},
      {:floki, ">= 0.30.0", only: :test},
      # live_isolated/2 needs it
      {:lazy_html, ">= 0.1.0", only: :test},
      # test/qa floating-panel matrix host (never part of the package).
      {:bandit, "~> 1.5", only: :test},
      {:ex_doc, "~> 0.34", only: :dev, runtime: false}
    ]
  end

  defp package do
    [
      licenses: ["MIT"],
      links: %{"GitHub" => @source_url},
      files:
        ~w(lib priv docs/*.md skills .formatter.exs mix.exs README.md CHANGELOG.md LICENSE THIRD_PARTY_NOTICES.md llms.txt llms-full.txt),
      # A picture for the browser tests.
      exclude_patterns: ["qa-"]
    ]
  end

  defp docs do
    [
      main: "readme",
      # Its one-line summaries link to functions from the wrong page. The sidebar lists every module.
      api_reference: false,
      logo: "docs/images/logo.svg",
      assets: %{"docs/images" => "docs/images"},
      extras: ["README.md", "CHANGELOG.md", "LICENSE" | Path.wildcard("docs/*.md")],
      source_ref: "v#{@version}",
      source_url: @source_url
    ]
  end
end
