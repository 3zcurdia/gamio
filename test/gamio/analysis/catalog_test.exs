defmodule Gamio.Analysis.CatalogTest do
  use ExUnit.Case, async: true

  alias Gamio.Analysis.Catalog
  alias Gamio.Test.AnalysisData

  @all_ids [
    "boundaries.cross_app",
    "boundaries.namespace_leaks",
    "complexity.hotspots",
    "coupling.compile_time_chains",
    "coupling.cycles",
    "coupling.hubs",
    "data.ecto_graph",
    "history.bug_clusters",
    "history.bus_factor",
    "history.churn_hotspots",
    "history.firefighting",
    "history.momentum",
    "hygiene.dead_candidates",
    "hygiene.undocumented_public",
    "risk.untested_complexity",
    "size.largest_modules"
  ]

  @universal_ids [
    "boundaries.cross_app",
    "complexity.hotspots",
    "coupling.cycles",
    "coupling.hubs",
    "history.bug_clusters",
    "history.bus_factor",
    "history.churn_hotspots",
    "history.firefighting",
    "history.momentum",
    "hygiene.dead_candidates",
    "hygiene.undocumented_public",
    "size.largest_modules"
  ]

  @finding_keys [
    "evidence",
    "id",
    "metrics",
    "rationale",
    "severity",
    "subject",
    "title"
  ]

  test "list/1 returns the nine analyses for elixir sorted by id" do
    entries = Catalog.list(["elixir"])
    assert Enum.map(entries, & &1["id"]) == @all_ids

    for entry <- entries do
      assert Enum.sort(Map.keys(entry)) == ["id", "languages", "parameters", "question"]
      assert is_binary(entry["question"])
      assert is_list(entry["parameters"])
      assert is_list(entry["languages"])
    end

    cycles = Enum.find(entries, &(&1["id"] == "coupling.cycles"))
    assert cycles["question"] == "Which modules form cycles, and what layering avoids them?"
    assert Enum.map(cycles["parameters"], & &1["name"]) == ["scope", "edge_kinds", "limit"]
    assert cycles["languages"] == ["*"]
  end

  test "list/1 keeps only universal analyses for a language without elixir" do
    assert Enum.map(Catalog.list(["go"]), & &1["id"]) == @universal_ids
    assert Enum.map(Catalog.list([]), & &1["id"]) == @universal_ids
    assert Enum.map(Catalog.list(["go", "elixir"]), & &1["id"]) == @all_ids
  end

  test "fetch/1 finds an analysis by id and returns an error tuple for an unknown id" do
    assert {:ok, module} = Catalog.fetch("coupling.cycles")
    assert module.id() == "coupling.cycles"
    assert module.languages() == ["*"]
    assert Catalog.fetch("nope") == :error
  end

  test "each analysis returns findings with the seven required fields on the sample" do
    for entry <- Catalog.list(["elixir"]) do
      data =
        if entry["id"] in ["data.ecto_graph", "risk.untested_complexity"],
          do: AnalysisData.sample_with_imports(),
          else: AnalysisData.sample()

      {:ok, module} = Catalog.fetch(entry["id"])
      assert {:ok, findings} = module.run(data, %{})
      assert findings != []

      for finding <- findings do
        assert Enum.sort(Map.keys(finding)) == @finding_keys
        assert finding["severity"] in ["low", "medium", "high"]
        assert is_binary(finding["id"])
        assert is_binary(finding["title"])
        assert is_binary(finding["subject"])
        assert is_map(finding["metrics"])
        assert is_list(finding["evidence"])
        assert is_binary(finding["rationale"])
      end
    end
  end

  test "each analysis returns identical findings when run twice on the sample" do
    for entry <- Catalog.list(["elixir"]) do
      data =
        if entry["id"] in ["data.ecto_graph", "risk.untested_complexity"],
          do: AnalysisData.sample_with_imports(),
          else: AnalysisData.sample()

      {:ok, module} = Catalog.fetch(entry["id"])
      assert module.run(data, %{}) == module.run(data, %{})
    end
  end

  test "list/1 includes the two imported-data analyses for elixir only" do
    elixir_ids = Enum.map(Catalog.list(["elixir"]), & &1["id"])
    go_ids = Enum.map(Catalog.list(["go"]), & &1["id"])

    assert "data.ecto_graph" in elixir_ids
    assert "risk.untested_complexity" in elixir_ids
    refute "data.ecto_graph" in go_ids
    refute "risk.untested_complexity" in go_ids

    assert {:ok, ecto} = Catalog.fetch("data.ecto_graph")
    assert ecto.id() == "data.ecto_graph"
    assert {:ok, risk} = Catalog.fetch("risk.untested_complexity")
    assert risk.id() == "risk.untested_complexity"
  end
end
