defmodule Gamio.Analysis.DataEctoGraph do
  @moduledoc """
  Returns the Ecto association graph of a run as one finding carrying
  sorted nodes and edges whose endpoints are in scope. The edge list in
  the finding's metrics is capped at 100 entries, with `edges_total`
  and `nodes_total` giving the full counts.
  """

  @edge_cap 100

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

    case edges do
      [] -> []
      _nonempty -> [finding(edges)]
    end
  end

  defp graph_edges(data, scope) do
    data["edges"]
    |> Enum.filter(fn edge ->
      edge["kind"] == "ecto_assoc" and Params.in_scope?(edge["from_unit"], scope) and
        Params.in_scope?(edge["to_unit"], scope)
    end)
    |> Enum.map(fn edge ->
      %{
        "from_unit" => edge["from_unit"],
        "to_unit" => edge["to_unit"],
        "file" => edge["file"],
        "line" => edge["line"]
      }
    end)
    |> Enum.sort_by(&{&1["from_unit"], &1["to_unit"], &1["file"], &1["line"] || 0})
  end

  defp finding(edges) do
    all_nodes =
      edges
      |> Enum.flat_map(&[&1["from_unit"], &1["to_unit"]])
      |> Enum.uniq()
      |> Enum.sort()

    kept_edges = Enum.take(edges, @edge_cap)

    nodes =
      kept_edges
      |> Enum.flat_map(&[&1["from_unit"], &1["to_unit"]])
      |> Enum.uniq()
      |> Enum.sort()

    evidence = Enum.map(edges, &%{"file" => &1["file"], "line" => &1["line"]})

    Finding.new(
      "data.ecto_graph",
      "low",
      "Ecto association graph",
      "Ecto schema graph",
      %{
        "nodes" => nodes,
        "nodes_total" => length(all_nodes),
        "edges" => kept_edges,
        "edges_total" => length(edges)
      },
      evidence,
      "#{length(all_nodes)} Ecto schema modules connected by #{length(edges)} association edges of kind ecto_assoc."
    )
  end
end
