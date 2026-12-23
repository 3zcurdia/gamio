defmodule Gamio.Report do
  @moduledoc """
  Composes a report document from data only: the run, the graph between
  the project's own groups, a collapsed dependency graph of dependency
  edge kinds capped at 100 nodes, its dependency matrix capped at 50
  names, the optional Ecto association graph and the sections the
  `report` command computed. It calls no analysis and touches no store,
  file or process.
  """

  alias Gamio.{GroupGraph, Matrix, Selection}

  @node_cap 100
  @matrix_cap 50

  @doc """
  Builds the report document for `profile` and `scope` from the run
  snapshot and the already-computed analysis `sections`.
  """
  @spec build(String.t(), Selection.scope(), map(), map(), [map()]) :: map()
  def build(profile, scope, run, snapshot, sections) do
    graph = graph(snapshot, scope)

    %{
      "profile" => profile,
      "scope" => scope,
      "run" => run,
      "group_graph" => group_graph(profile, scope, snapshot),
      "graph" => cap(graph),
      "matrix" => matrix(profile, graph),
      "ecto_graph" => ecto_graph(profile, snapshot, sections),
      "sections" => sections
    }
  end

  defp graph(snapshot, scope) do
    nodes = graph_nodes(snapshot, scope)
    node_set = MapSet.new(nodes, &{&1["language"], &1["name"]})
    %{"nodes" => nodes, "edges" => collapsed_edges(snapshot, node_set)}
  end

  # The risk profile is about single units, so it shows neither the matrix nor
  # the graph between groups.
  defp matrix("risk", _graph), do: nil
  defp matrix(_profile, %{"edges" => []}), do: nil
  defp matrix(_profile, graph), do: Matrix.build(graph, @matrix_cap)

  defp group_graph(profile, nil, snapshot) when profile != "risk" do
    graph = GroupGraph.build(snapshot)
    own = Enum.reject(graph["nodes"], & &1["external"])
    names = MapSet.new(own, &{&1["language"], &1["name"]})

    edges =
      Enum.filter(graph["edges"], fn edge ->
        MapSet.member?(names, {edge["language"], edge["from_group"]}) and
          MapSet.member?(names, {edge["language"], edge["to_group"]})
      end)

    if match?([_, _ | _], own),
      do: cap(GroupGraph.to_render(%{"nodes" => own, "edges" => edges})),
      else: nil
  end

  defp group_graph(_profile, _scope, _snapshot), do: nil

  defp graph_nodes(snapshot, scope) do
    snapshot["units"]
    |> Enum.filter(fn unit -> Selection.in_scope?(unit["name"], scope) end)
    |> Enum.map(fn unit -> %{"language" => unit["language"], "name" => unit["name"]} end)
    |> Enum.uniq()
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
          "kind" => Enum.join([edge["kind"] | List.wrap(edge["name"])], " "),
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
