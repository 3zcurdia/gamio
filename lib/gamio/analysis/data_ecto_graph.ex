defmodule Gamio.Analysis.DataEctoGraph do
  @moduledoc """
  Returns the Ecto association graph of a run as one finding: every schema
  module in scope, with or without associations, and one edge per
  association with its `kind` (`belongs_to`, `has_many`, ...) and its `name`.
  The edges and the schemas without associations are each capped at 100 in
  the metrics; `edges_total` and `nodes_total` give the full counts.

  Runs collected before the kinds were recorded hold `ecto_assoc` edges;
  those read as kind `association` with no name.
  """

  @cap 100
  @kinds %{
    "ecto_assoc" => "association",
    "ecto_belongs_to" => "belongs_to",
    "ecto_has_many" => "has_many",
    "ecto_has_one" => "has_one",
    "ecto_many_to_many" => "many_to_many"
  }

  @behaviour Gamio.Analysis

  alias Gamio.Analysis.{Finding, Params}

  @impl true
  @spec id() :: String.t()
  def id, do: "data.ecto_graph"

  @impl true
  @spec languages() :: [String.t()]
  def languages, do: ["elixir"]

  @impl true
  @spec describe() :: map()
  def describe do
    %{
      "question" => "How are Ecto schemas associated?",
      "parameters" => [Params.scope_meta()]
    }
  end

  @impl true
  @spec run(Gamio.Analysis.run_data(), map()) ::
          {:ok, [Gamio.Analysis.finding()]} | {:error, String.t()}
  def run(data, params) do
    with :ok <- Params.validate_keys(params, id(), ["scope"]),
         {:ok, scope} <- Params.scope(params, id()),
         :ok <- require_ecto(data) do
      {:ok, findings(data, scope)}
    end
  end

  defp require_ecto(data) do
    phases = Map.get(data, "phases")

    available? =
      is_list(phases) and
        Enum.any?(phases, fn phase ->
          is_map(phase) and phase["name"] == "ecto" and phase["status"] == "ok"
        end)

    if available? do
      :ok
    else
      {:error, "This run has no Ecto association data. Run gamio collect with --phases ecto."}
    end
  end

  defp findings(data, scope) do
    edges = graph_edges(data, scope)
    connected = endpoints(edges)
    isolated = isolated_schemas(data, scope, connected)

    if edges == [] and isolated == [], do: [], else: [finding(edges, connected, isolated)]
  end

  defp graph_edges(data, scope) do
    data["edges"]
    |> Enum.filter(fn edge ->
      is_map_key(@kinds, edge["kind"]) and Params.in_scope?(edge["from_unit"], scope) and
        Params.in_scope?(edge["to_unit"], scope)
    end)
    |> Enum.map(fn edge ->
      %{
        "from_unit" => edge["from_unit"],
        "to_unit" => edge["to_unit"],
        "kind" => @kinds[edge["kind"]],
        "name" => edge["from_symbol"]["name"],
        "file" => edge["file"],
        "line" => edge["line"]
      }
    end)
    |> Enum.sort_by(&{&1["from_unit"], &1["to_unit"], &1["file"], &1["line"] || 0, &1["kind"]})
  end

  defp isolated_schemas(data, scope, connected) do
    data["units"]
    |> Enum.filter(fn unit ->
      "ecto_schema" in Map.get(unit, "flags", []) and Params.in_scope?(unit["name"], scope) and
        unit["name"] not in connected
    end)
    |> Enum.sort_by(& &1["name"])
  end

  defp endpoints(edges) do
    edges |> Enum.flat_map(&[&1["from_unit"], &1["to_unit"]]) |> Enum.uniq() |> Enum.sort()
  end

  defp finding(edges, connected, isolated) do
    kept_edges = Enum.take(edges, @cap)
    kept_isolated = isolated |> Enum.take(@cap) |> Enum.map(& &1["name"])
    total = length(connected) + length(isolated)

    Finding.new(
      "data.ecto_graph",
      "low",
      "Ecto association graph",
      "Ecto schema graph",
      %{
        "nodes" => Enum.sort(endpoints(kept_edges) ++ kept_isolated),
        "nodes_total" => total,
        "edges" => kept_edges,
        "edges_total" => length(edges)
      },
      Enum.map(edges ++ isolated, &%{"file" => &1["file"], "line" => &1["line"]}),
      "#{total} Ecto schema modules with #{length(edges)} associations between them; #{length(isolated)} schemas have none."
    )
  end
end
