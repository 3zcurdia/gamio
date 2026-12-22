defmodule Gamio.Report do
  @moduledoc """
  Composes a report document from data only: the run, a collapsed
  dependency graph of dependency edge kinds capped at 100 nodes, the
  optional Ecto association graph and the sections the `report`
  command computed. It calls no analysis and touches no store, file
  or process.
  """

  @node_cap 100

  @doc """
  Builds the report document for `profile` and `scope` from the run
  snapshot and the already-computed analysis `sections`.
  """
  @spec build(String.t(), String.t() | nil, map(), map(), [map()]) :: map()
  def build(profile, scope, run, snapshot, sections) do
    %{
      "profile" => profile,
      "scope" => scope,
      "run" => run,
      "graph" => graph(snapshot, scope),
      "ecto_graph" => ecto_graph(profile, snapshot, sections),
      "sections" => sections
    }
  end

  defp graph(snapshot, scope) do
    nodes = graph_nodes(snapshot, scope)
    node_set = MapSet.new(nodes, &{&1["language"], &1["name"]})
    edges = collapsed_edges(snapshot, node_set)
    cap(%{"nodes" => nodes, "edges" => edges})
  end

  defp graph_nodes(snapshot, scope) do
    snapshot["units"]
    |> Enum.filter(fn unit -> in_scope?(unit["name"], scope) end)
    |> Enum.map(fn unit -> %{"language" => unit["language"], "name" => unit["name"]} end)
    |> Enum.uniq()
  end

  defp in_scope?(_name, nil), do: true

  defp in_scope?(name, scope) do
    name == scope or String.starts_with?(name, scope <> ".")
  end

  defp dependency_kinds(snapshot) do
    snapshot["edge_kinds"]
    |> Enum.reject(&(&1["dependency"] == false))
    |> MapSet.new(&{&1["language"], &1["name"]})
  end

  defp collapsed_edges(snapshot, node_set) do
    kinds = dependency_kinds(snapshot)

    snapshot["edges"]
    |> Enum.filter(fn edge ->
      MapSet.member?(kinds, {edge["language"], edge["kind"]}) and
        MapSet.member?(node_set, {edge["language"], edge["from_unit"]}) and
        MapSet.member?(node_set, {edge["language"], edge["to_unit"]})
    end)
    |> Enum.group_by(fn edge ->
      {edge["language"], edge["from_unit"], edge["to_unit"], edge["kind"]}
    end)
    |> Enum.map(fn {_key, group} -> collapsed_edge(group) end)
    |> Enum.sort_by(&{&1["language"], &1["from_unit"], &1["to_unit"], &1["kind"]})
  end

  defp collapsed_edge(group) do
    first = Enum.min_by(group, &{&1["file"], &1["line"] || 0})
    head = hd(group)

    %{
      "language" => head["language"],
      "kind" => head["kind"],
      "from_unit" => head["from_unit"],
      "to_unit" => head["to_unit"],
      "count" => length(group),
      "file" => first["file"],
      "line" => first["line"]
    }
  end

  defp cap(%{"nodes" => nodes, "edges" => edges}) do
    total = length(nodes)

    if total <= @node_cap do
      %{
        "nodes" => Enum.sort_by(nodes, &{&1["language"], &1["name"]}),
        "edges" =>
          Enum.sort_by(edges, &{&1["language"], &1["from_unit"], &1["to_unit"], &1["kind"]}),
        "total_nodes" => total
      }
    else
      capped(nodes, edges, total)
    end
  end

  defp capped(nodes, edges, total) do
    kept = nodes |> ranked(edges) |> Enum.take(@node_cap)
    kept_set = MapSet.new(kept, &{&1["language"], &1["name"]})

    kept_edges =
      Enum.filter(edges, fn edge ->
        MapSet.member?(kept_set, {edge["language"], edge["from_unit"]}) and
          MapSet.member?(kept_set, {edge["language"], edge["to_unit"]})
      end)

    %{
      "nodes" => Enum.sort_by(kept, &{&1["language"], &1["name"]}),
      "edges" =>
        Enum.sort_by(kept_edges, &{&1["language"], &1["from_unit"], &1["to_unit"], &1["kind"]}),
      "total_nodes" => total
    }
  end

  defp ranked(nodes, edges) do
    Enum.sort_by(nodes, fn node -> {-touch_count(node, edges), node["language"], node["name"]} end)
  end

  defp touch_count(node, edges) do
    key = {node["language"], node["name"]}

    Enum.count(edges, fn edge ->
      {edge["language"], edge["from_unit"]} == key or {edge["language"], edge["to_unit"]} == key
    end)
  end

  defp ecto_graph("overview", snapshot, sections) do
    case Enum.find(sections, &ecto_section?/1) do
      nil -> nil
      section -> build_ecto_graph(section, snapshot)
    end
  end

  defp ecto_graph(_profile, _snapshot, _sections), do: nil

  defp ecto_section?(section) do
    section["id"] == "data.ecto_graph" and section["status"] == "ok" and
      is_list(section["findings"]) and section["findings"] != []
  end

  defp build_ecto_graph(section, snapshot) do
    finding = hd(section["findings"])
    metrics = finding["metrics"]
    languages = unit_languages(snapshot)

    nodes =
      Enum.map(metrics["nodes"], fn name ->
        %{"language" => Map.get(languages, name), "name" => name}
      end)

    edges =
      Enum.map(metrics["edges"], fn edge ->
        %{
          "language" => Map.get(languages, edge["from_unit"]),
          "kind" => "association",
          "from_unit" => edge["from_unit"],
          "to_unit" => edge["to_unit"],
          "count" => 1,
          "file" => edge["file"],
          "line" => edge["line"]
        }
      end)

    cap(%{"nodes" => nodes, "edges" => edges})
  end

  defp unit_languages(snapshot) do
    Map.new(snapshot["units"], fn unit -> {unit["name"], unit["language"]} end)
  end
end
