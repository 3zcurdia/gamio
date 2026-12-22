defmodule Gamio.Analysis.ComplexityHotspots do
  @moduledoc """
  Ranks symbols by cyclomatic complexity, skipping functions of
  complexity 1.
  """

  @behaviour Gamio.Analysis

  alias Gamio.Analysis.{Finding, Params}

  @impl true
  @spec id() :: String.t()
  def id, do: "complexity.hotspots"

  @impl true
  @spec languages() :: [String.t()]
  def languages, do: ["*"]

  @impl true
  @spec describe() :: map()
  def describe do
    %{
      "question" => "Which functions are the most complex?",
      "parameters" => [Params.scope_meta(), Params.limit_meta(10)]
    }
  end

  @impl true
  @spec run(Gamio.Analysis.run_data(), map()) ::
          {:ok, [Gamio.Analysis.finding()]} | {:error, String.t()}
  def run(data, params) do
    with :ok <- Params.validate_keys(params, id(), ["scope", "limit"]),
         {:ok, scope} <- Params.scope(params, id()) do
      {:ok, findings(data, scope)}
    end
  end

  defp findings(data, scope) do
    data["symbols"]
    |> Enum.filter(&hotspot?(&1, scope))
    |> Enum.sort_by(&sort_key/1)
    |> Enum.map(&finding/1)
  end

  defp hotspot?(symbol, scope) do
    is_integer(symbol["complexity"]) and symbol["complexity"] >= 2 and
      Params.in_scope?(symbol["unit"], scope)
  end

  defp sort_key(symbol) do
    {
      -symbol["complexity"],
      -(symbol["loc"] || 0),
      symbol["unit"],
      symbol["name"],
      arity_or_minus_one(symbol),
      symbol["kind"]
    }
  end

  defp finding(symbol) do
    label = label(symbol)
    complexity = symbol["complexity"]

    Finding.new(
      id() <> ":" <> label,
      severity(complexity),
      "Complex function",
      label,
      %{
        "complexity" => complexity,
        "loc" => symbol["loc"],
        "line_start" => symbol["line_start"],
        "line_end" => symbol["line_end"]
      },
      [%{"file" => symbol["file"], "line" => symbol["line_start"]}],
      "Cyclomatic complexity #{complexity}; #{symbol["loc"]} lines from line #{symbol["line_start"]} to line #{symbol["line_end"]}."
    )
  end

  defp label(%{"arity" => arity} = symbol) when is_integer(arity) do
    "#{symbol["unit"]}.#{symbol["name"]}/#{arity}"
  end

  defp label(symbol), do: "#{symbol["unit"]}.#{symbol["name"]}"

  defp arity_or_minus_one(%{"arity" => arity}) when is_integer(arity), do: arity
  defp arity_or_minus_one(_symbol), do: -1

  defp severity(complexity) when complexity >= 10, do: "high"
  defp severity(complexity) when complexity >= 5, do: "medium"
  defp severity(_complexity), do: "low"
end
