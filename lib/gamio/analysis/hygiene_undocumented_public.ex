defmodule Gamio.Analysis.HygieneUndocumentedPublic do
  @moduledoc """
  Lists public symbols with no documentation or no type spec.
  """

  @behaviour Gamio.Analysis

  alias Gamio.Analysis.{Finding, Params}

  @impl true
  @spec id() :: String.t()
  def id, do: "hygiene.undocumented_public"

  @impl true
  @spec languages() :: [String.t()]
  def languages, do: ["*"]

  @impl true
  @spec describe() :: map()
  def describe do
    %{
      "question" => "Which public functions have no documentation or spec?",
      "parameters" => [Params.scope_meta(), Params.limit_meta(100)]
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
    |> Enum.filter(&candidate?(&1, scope))
    |> Enum.sort_by(&sort_key/1)
    |> Enum.map(&finding/1)
  end

  defp candidate?(symbol, scope) do
    symbol["public"] == true and Params.in_scope?(symbol["unit"], scope) and
      (symbol["documented"] == false or symbol["specced"] == false)
  end

  defp sort_key(symbol) do
    {
      symbol["unit"],
      symbol["file"],
      symbol["line_start"],
      symbol["name"],
      arity_or_minus_one(symbol),
      symbol["kind"]
    }
  end

  defp finding(symbol) do
    label = label(symbol)

    Finding.new(
      id() <> ":" <> label,
      severity(symbol["complexity"]),
      "Undocumented public function",
      label,
      %{
        "documented" => symbol["documented"],
        "specced" => symbol["specced"],
        "loc" => symbol["loc"],
        "complexity" => symbol["complexity"]
      },
      [%{"file" => symbol["file"], "line" => symbol["line_start"]}],
      rationale(symbol)
    )
  end

  defp rationale(%{"documented" => false, "specced" => false}),
    do: "Public function has neither documentation nor a type spec."

  defp rationale(%{"documented" => false}), do: "Public function has no documentation."
  defp rationale(_symbol), do: "Public function has no type spec."

  defp label(%{"arity" => arity} = symbol) when is_integer(arity) do
    "#{symbol["unit"]}.#{symbol["name"]}/#{arity}"
  end

  defp label(symbol), do: "#{symbol["unit"]}.#{symbol["name"]}"

  defp arity_or_minus_one(%{"arity" => arity}) when is_integer(arity), do: arity
  defp arity_or_minus_one(_symbol), do: -1

  defp severity(complexity) when is_integer(complexity) and complexity >= 10, do: "medium"
  defp severity(_complexity), do: "low"
end
