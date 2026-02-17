defmodule WidgexNew.MixProject do
  use Mix.Project

  @version "0.1.0"
  @github_url "https://github.com/JediLuke/widgex-new"

  def project do
    [
      app: :widgex_new,
      version: @version,
      elixir: "~> 1.14",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      description: description(),
      package: package(),
      docs: docs()
    ]
  end

  def application do
    [
      extra_applications: [:eex]
    ]
  end

  defp deps do
    [
      {:ex_doc, "~> 0.29", only: :dev, runtime: false}
    ]
  end

  defp description do
    """
    Mix task for generating new Scenic applications using Widgex patterns.
    Scaffolds apps with Fluxus state management, dual-mode startup, and
    Flamelex ecosystem integration patterns.
    """
  end

  defp package do
    [
      maintainers: ["Luke Taylor"],
      licenses: ["MIT"],
      links: %{"GitHub" => @github_url},
      files: ~w(lib templates .formatter.exs mix.exs README.md LICENSE)
    ]
  end

  defp docs do
    [
      main: "readme",
      extras: ["README.md"]
    ]
  end
end
