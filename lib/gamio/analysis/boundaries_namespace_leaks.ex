defmodule Gamio.Analysis.BoundariesNamespaceLeaks do
  @moduledoc """
  Reports references from outside a namespace into its internal units.
  """

  @behaviour Gamio.Analysis

  alias Gamio.Analysis.{Finding, Params}

  @impl true
  @spec id() :: String.t()
  def id, do: "boundaries.namespace_leaks"

  @impl true
  @spec languages() :: [String.t()]
  def languages, do: ["elixir"]

  @impl true
  @spec describe() :: map()
  def describe do
    %{
      "question" => "Where does outside code call into Foo.Internal.*?",
      "parameters" => [
        Params.scope_meta(),
        Params.edge_kinds_meta("Edge kinds to include; default: every kind the run declares."),
        Params.internal_segment_meta(),
        Params.limit_meta(100)
      ]
    }
  end

  @impl true
  @spec run(Gamio.Analysis.run_data(), map()) ::
          {:ok, [Gamio.Analysis.finding()]} | {:error, String.t()}
  def run(data, params) do
    keys = ["scope", "edge_kinds", "internal_segment", "limit"]

    with :ok <- Params.validate_keys(params, id(), keys),
         {:ok, scope} <- Params.scope(params, id()),
         {:ok, kinds} <- Params.edge_kinds(params, id(), declared_names(data)),
         {:ok, segment} <- Params.internal_segment(params, id()) do
      {:ok, findings(data, scope, kinds, segment)}
    end
  end

  defp declared_names(data), do: Enum.map(data["edge_kinds"], & &1["name"])

  defp findings(data, scope, kinds, segment) do
    internal = internal_units(data, scope, segment)
    prefixes = Map.new(internal, fn {name, prefix} -> {name, prefix} end)
    kind_set = MapSet.new(kinds)

    leaking =
      Enum.filter(data["edges"], fn edge ->
        MapSet.member?(kind_set, edge["kind"]) and Map.has_key?(prefixes, edge["to_unit"]) and
          outside?(edge["from_unit"], prefixes[edge["to_unit"]])
      end)

    leaking
    |> Enum.group_by(& &1["to_unit"])
    |> Enum.map(fn {target, edges} -> finding(target, prefixes[target], edges) end)
    |> Enum.sort_by(fn finding -> {-finding["metrics"]["leaks"], finding["subject"]} end)
  end

  defp internal_units(data, scope, segment) do
    Enum.flat_map(data["units"], &scoped_internal(&1, scope, segment))
  end

  defp scoped_internal(unit, scope, segment) do
    case namespace(unit["name"], segment) do
      nil -> []
      prefix -> scoped_entry(unit["name"], prefix, scope)
    end
  end

  defp scoped_entry(name, prefix, scope) do
    if Params.in_scope?(name, scope), do: [{name, prefix}], else: []
  end

  defp namespace(name, segment) do
    segments = String.split(name, ".")

    case Enum.find_index(segments, &(&1 == segment)) do
      nil -> nil
      0 -> nil
      index -> segments |> Enum.take(index) |> Enum.join(".")
    end
  end

  defp outside?(from_unit, prefix) do
    from_unit != prefix and not String.starts_with?(from_unit, prefix <> ".")
  end

  defp finding(target, prefix, edges) do
    leaks = length(edges)
    callers = edges |> Enum.map(& &1["from_unit"]) |> Enum.uniq() |> length()
    evidence = Enum.map(edges, &%{"file" => &1["file"], "line" => &1["line"]})

    Finding.new(
      id() <> ":" <> target,
      severity(leaks),
      "Namespace leak into internal module",
      target,
      %{"leaks" => leaks, "callers" => callers, "namespace" => prefix},
      evidence,
      "#{leaks} reference(s) from outside #{prefix} reach #{target}."
    )
  end

  defp severity(leaks) when leaks >= 5, do: "high"
  defp severity(leaks) when leaks >= 2, do: "medium"
  defp severity(_leaks), do: "low"
end
