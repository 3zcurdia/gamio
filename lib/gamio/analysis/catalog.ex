defmodule Gamio.Analysis.Catalog do
  @moduledoc """
  The list of analyses available for a run's languages.

  The catalog holds the sixteen analyses of features 004, 005 and 006, each implementing
  `Gamio.Analysis`.
  """

  alias Gamio.Analysis.{
    BoundariesCrossApp,
    BoundariesNamespaceLeaks,
    ComplexityHotspots,
    CouplingCompileTimeChains,
    CouplingCycles,
    CouplingHubs,
    DataEctoGraph,
    HistoryBugClusters,
    HistoryBusFactor,
    HistoryChurnHotspots,
    HistoryFirefighting,
    HistoryMomentum,
    HygieneDeadCandidates,
    HygieneUndocumentedPublic,
    RiskUntestedComplexity,
    SizeLargestModules
  }

  @analyses [
    BoundariesCrossApp,
    BoundariesNamespaceLeaks,
    ComplexityHotspots,
    CouplingCompileTimeChains,
    CouplingCycles,
    CouplingHubs,
    DataEctoGraph,
    HistoryBugClusters,
    HistoryBusFactor,
    HistoryChurnHotspots,
    HistoryFirefighting,
    HistoryMomentum,
    HygieneDeadCandidates,
    HygieneUndocumentedPublic,
    RiskUntestedComplexity,
    SizeLargestModules
  ]

  @doc """
  Returns the analyses matching `languages`, sorted by id.

  An analysis is included when it applies to every language (`["*"]`) or
  when any of its languages is in `languages`. Each entry carries its
  id, question, parameters and languages.
  """
  @spec list([String.t()]) :: [map()]
  def list(languages) do
    @analyses
    |> Enum.filter(&applies?(&1, languages))
    |> Enum.map(&entry/1)
    |> Enum.sort_by(& &1["id"])
  end

  @doc """
  Returns `{:ok, module}` for the analysis with `id`, or `:error` when
  no catalog analysis has that id.
  """
  @spec fetch(String.t()) :: {:ok, module()} | :error
  def fetch(id) do
    case Enum.find(@analyses, &(&1.id() == id)) do
      nil -> :error
      module -> {:ok, module}
    end
  end

  defp applies?(module, languages) do
    "*" in module.languages() or
      Enum.any?(module.languages(), fn language -> language in languages end)
  end

  defp entry(module) do
    description = module.describe()

    %{
      "id" => module.id(),
      "question" => description["question"],
      "parameters" => description["parameters"],
      "languages" => module.languages()
    }
  end
end
