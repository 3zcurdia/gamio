defmodule Gamio.Commands.Graph do
  @moduledoc """
  The `graph` command: part of one run's dependency graph as unit nodes and
  collapsed edges, optionally with Mermaid text.
  """

  alias Gamio.Commands.{Options, Read}
  alias Gamio.Render.Mermaid

  @doc """
  Returns the scoped graph of the selected run.
  """
  @spec run([String.t()], map(), keyword()) :: {:ok, map()} | {:error, String.t()}
  def run(args, opts, adapters) do
    with {:ok, opts} <-
           Options.validate(
             opts,
             "graph",
             [
               "scope",
               "direction",
               "depth",
               "edge-kinds",
               "include-tests",
               "language",
               "limit",
               "mermaid",
               "run",
               "db"
             ]
           ),
         :ok <- Read.no_args(args, "graph"),
         {:ok, scope} <- scope(opts["scope"]),
         {:ok, direction} <- direction(opts["direction"]),
         {:ok, depth} <- Read.bounded_positive(opts, "depth", 1, 5),
         {:ok, limit} <- Read.bounded_positive(opts, "limit", 500, 5000),
         {:ok, edge_kinds} <- edge_kinds(opts["edge-kinds"]),
         ctx = Read.context(opts, adapters),
         {:ok, run} <- Read.resolve_run(opts, adapters, ctx),
         {:ok, graph} <-
           adapters[:store].graph(ctx, run["id"], %{
             scope: scope,
             direction: direction,
             depth: depth,
             edge_kinds: edge_kinds,
             include_tests: Map.has_key?(opts, "include-tests"),
             language: opts["language"],
             limit: limit
           }) do
      data = Map.put(graph, "run_id", run["id"])

      data =
        if Map.has_key?(opts, "mermaid"),
          do: Map.put(data, "mermaid", Mermaid.graph(graph)),
          else: data

      {:ok, %{data: data, warnings: []}}
    end
  end

  defp scope(nil), do: {:ok, :all}
  defp scope("all"), do: {:ok, :all}
  defp scope("unit:" <> name) when name != "", do: {:ok, {:unit, name}}
  defp scope("group:" <> name) when name != "", do: {:ok, {:group, name}}

  defp scope(other),
    do: {:error, ~s(Invalid scope "#{other}"; expected all, unit:NAME or group:NAME.)}

  defp direction(nil), do: {:ok, "both"}
  defp direction(dir) when dir in ["out", "in", "both"], do: {:ok, dir}
  defp direction(_other), do: {:error, "Option --direction expects out, in or both."}

  defp edge_kinds(nil), do: {:ok, nil}

  defp edge_kinds(value) do
    items = value |> String.split(",") |> Enum.map(&String.trim/1)

    if Enum.any?(items, &(&1 == "")) do
      {:error, "Option --edge-kinds needs a comma-separated list of edge kinds."}
    else
      {:ok, items |> Enum.uniq() |> Enum.sort()}
    end
  end
end
