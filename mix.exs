defmodule Gamio.MixProject do
  use Mix.Project

  def project do
    [
      app: :gamio,
      version: "0.1.0",
      elixir: "~> 1.18",
      description: "A software archaeology tool for Elixir projects",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      elixirc_paths: elixirc_paths(Mix.env()),
      escript: [main_module: Gamio.Interface.CLI, include_priv_for: [:exqlite]],
      package: [
        licenses: ["MIT"],
        links: %{"GitHub" => "https://github.com/3zcurdia/gamio"}
      ],
      docs: [main: "readme", extras: ["README.md"]]
    ]
  end

  # Run "mix help compile.app" to learn about applications.
  def application do
    [
      extra_applications: [:logger],
      mod: {Gamio.Application, []}
    ]
  end

  # Run "mix help deps" to learn about dependencies.
  defp deps do
    [
      {:exqlite, "~> 0.44"},
      {:jason, "~> 1.4"},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:ex_doc, "~> 0.40", only: :dev, runtime: false}
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]
end
