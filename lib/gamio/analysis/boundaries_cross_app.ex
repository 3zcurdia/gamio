defmodule Gamio.Analysis.BoundariesCrossApp do
  @moduledoc """
  Flags group edges that are neither into an external group nor listed
  in the allowed layering.
  """

  @behaviour Gamio.Analysis

  alias Gamio.Analysis.{Finding, Params}

  @impl true
  @spec id() :: String.t()
  def id, do: "boundaries.cross_app"

  @impl true
  @spec languages() :: [String.t()]
  def languages, do: ["*"]

  @impl true
  @spec describe() :: map()
  def describe do
    %{
      "question" => "Which group edges break the allowed layering?",
      "parameters" => [Params.scope_meta(), Params.allowed_meta(), Params.limit_meta(100)]
    }
  end

  @impl true
  @spec run(Gamio.Analysis.run_data(), map()) ::
          {:ok, [Gamio.Analysis.finding()]} | {:error, String.t()}
  def run(data, params) do
    group_names = Enum.map(data["groups"], & &1["name"])

    with :ok <- Params.validate_keys(params, id(), ["scope", "allowed", "limit"]),
         {:ok, scope} <- Params.scope(params, id()),
         {:ok, allowed} <- Params.allowed(params, id(), group_names) do
      {:ok, findings(data, scope, allowed)}
    end
  end

  defp findings(data, scope, allowed) do
    external = external_names(data)

    data["group_edges"]
    |> Enum.filter(&Params.in_scope?(&1["from"], scope))
    |> Enum.reject(&permitted?(&1, external, allowed))
    |> Enum.sort_by(fn edge -> {edge["from"], edge["to"], edge["kind"], edge["language"]} end)
    |> Enum.map(&finding(&1, data))
  end

  defp external_names(data) do
    data["groups"]
    |> Enum.filter(&(&1["external"] == true))
    |> Enum.map(& &1["name"])
    |> MapSet.new()
  end

  defp permitted?(edge, external, allowed) do
    MapSet.member?(external, edge["to"]) or
      edge["to"] in Map.get(allowed, edge["from"], [])
  end

  defp finding(edge, data) do
    from = edge["from"]
    to = edge["to"]
    kind = edge["kind"]
    path = group_path(data, from)

    Finding.new(
      "#{id()}:#{from}->#{to}:#{kind}",
      "high",
      "Cross-application dependency",
      "#{from} -> #{to}",
      %{"from" => from, "to" => to, "kind" => kind, "language" => edge["language"]},
      [],
      "Group #{from} depends on #{to} (#{kind}), which is neither an external group nor listed in allowed. The dependency is declared in the build file of group #{from}, at path #{path}."
    )
  end

  defp group_path(data, name) do
    case Enum.find(data["groups"], &(&1["name"] == name)) do
      %{"path" => path} -> path
      _group -> ""
    end
  end
end
