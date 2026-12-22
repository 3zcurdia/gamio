defmodule Gamio.Analysis.RiskUntestedComplexity do
  @moduledoc """
  Ranks complex functions with poor line coverage by risk score:
  cyclomatic complexity multiplied by uncovered lines.
  """

  @behaviour Gamio.Analysis

  alias Gamio.Analysis.{Finding, Params}

  @impl true
  @spec id() :: String.t()
  def id, do: "risk.untested_complexity"

  @impl true
  @spec languages() :: [String.t()]
  def languages, do: ["elixir"]

  @impl true
  @spec describe() :: map()
  def describe do
    %{
      "question" => "Which code is complex and poorly covered?",
      "parameters" => [Params.scope_meta(), Params.limit_meta(10)]
    }
  end

  @impl true
  @spec run(Gamio.Analysis.run_data(), map()) ::
          {:ok, [Gamio.Analysis.finding()]} | {:error, String.t()}
  def run(data, params) do
    with :ok <- Params.validate_keys(params, id(), ["scope", "limit"]),
         {:ok, scope} <- Params.scope(params, id()),
         :ok <- require_coverage(data) do
      {:ok, findings(data, scope)}
    end
  end

  defp require_coverage(data) do
    phases = Map.get(data, "phases")

    available? =
      is_list(phases) and
        Enum.any?(phases, fn phase ->
          is_map(phase) and phase["name"] == "coverage" and phase["status"] == "ok"
        end)

    if available? do
      :ok
    else
      {:error, "This run has no coverage data. Run gamio collect with --coverage PATH."}
    end
  end

  defp findings(data, scope) do
    coverage = coverage_by_symbol(data)

    data["symbols"]
    |> Enum.flat_map(fn symbol -> candidate(symbol, coverage, scope) end)
    |> Enum.sort_by(&sort_key/1)
    |> Enum.map(&finding/1)
  end

  defp coverage_by_symbol(data) do
    data
    |> Map.get("coverage", [])
    |> Enum.filter(fn row -> is_map(row["symbol"]) end)
    |> Map.new(fn row ->
      symbol = row["symbol"]
      {{row["unit"], symbol["name"], symbol["arity"], symbol["kind"]}, row}
    end)
  end

  defp candidate(symbol, coverage, scope) do
    key = {symbol["unit"], symbol["name"], symbol["arity"], symbol["kind"]}

    case coverage_row(symbol, Map.get(coverage, key), scope) do
      nil -> []
      row -> [%{symbol: symbol, coverage: row}]
    end
  end

  defp coverage_row(_symbol, nil, _scope), do: nil

  defp coverage_row(symbol, row, scope) do
    complexity = symbol["complexity"]
    covered = row["covered_lines"]
    relevant = row["relevant_lines"]

    if qualifies?(symbol, complexity, covered, relevant, scope) do
      row
    else
      nil
    end
  end

  defp qualifies?(symbol, complexity, covered, relevant, scope) do
    is_integer(complexity) and complexity >= 5 and
      Params.in_scope?(symbol["unit"], scope) and
      is_integer(covered) and is_integer(relevant) and relevant > 0 and
      covered * 5 < relevant * 4
  end

  defp sort_key(%{symbol: symbol, coverage: row}) do
    score = risk_score(symbol, row)

    {
      -score,
      -symbol["complexity"],
      symbol["unit"],
      symbol["name"],
      arity_or_minus_one(symbol),
      symbol["kind"]
    }
  end

  defp risk_score(symbol, row) do
    symbol["complexity"] * (row["relevant_lines"] - row["covered_lines"])
  end

  defp finding(%{symbol: symbol, coverage: row}) do
    label = label(symbol)
    complexity = symbol["complexity"]
    covered = row["covered_lines"]
    relevant = row["relevant_lines"]
    uncovered = relevant - covered
    score = complexity * uncovered

    Finding.new(
      id() <> ":" <> label,
      severity(score),
      "Complex function with poor coverage",
      label,
      %{
        "complexity" => complexity,
        "covered_lines" => covered,
        "relevant_lines" => relevant,
        "uncovered_lines" => uncovered,
        "risk_score" => score
      },
      [%{"file" => symbol["file"], "line" => symbol["line_start"]}],
      "Cyclomatic complexity #{complexity}; #{covered} of #{relevant} lines covered (#{uncovered} uncovered); risk score #{score}."
    )
  end

  defp label(%{"arity" => arity} = symbol) when is_integer(arity) do
    "#{symbol["unit"]}.#{symbol["name"]}/#{arity}"
  end

  defp label(symbol), do: "#{symbol["unit"]}.#{symbol["name"]}"

  defp arity_or_minus_one(%{"arity" => arity}) when is_integer(arity), do: arity
  defp arity_or_minus_one(_symbol), do: -1

  defp severity(score) when score >= 50, do: "high"
  defp severity(score) when score >= 20, do: "medium"
  defp severity(_score), do: "low"
end
