defmodule Gamio.Diff do
  @moduledoc """
  Compares two run snapshots and their cycle groups: units added and
  removed, cycles that appeared or disappeared (compared by member
  set), and metric deltas. Pure data comparison over snapshots.
  """

  @list_cap 100

  @doc """
  Compares `from_data` with `to_data`, using the cycle groups
  `from_cycles` and `to_cycles` (each a list of `%{"members" => _,
  "layering" => _}` maps).

  The added, removed, appeared and disappeared lists are each capped at
  100 entries; the matching `*_total` count gives the full size and the
  top-level `truncated` flag says whether any list was cut.
  """
  @spec compare(map(), map(), [map()], [map()]) :: map()
  def compare(from_data, to_data, from_cycles, to_cycles) do
    modules = modules(from_data, to_data)
    cycles = cycles(from_cycles, to_cycles)

    %{
      "modules" => modules,
      "cycles" => cycles,
      "metrics" => metrics(from_data, to_data),
      "truncated" => truncated?(modules, cycles)
    }
  end

  defp truncated?(modules, cycles) do
    length(modules["added"]) < modules["added_total"] or
      length(modules["removed"]) < modules["removed_total"] or
      length(cycles["appeared"]) < cycles["appeared_total"] or
      length(cycles["disappeared"]) < cycles["disappeared_total"]
  end

  defp capped(list) do
    {Enum.take(list, @list_cap), length(list)}
  end

  defp modules(from_data, to_data) do
    from_set = MapSet.new(from_data["units"], &{&1["language"], &1["name"]})
    to_set = MapSet.new(to_data["units"], &{&1["language"], &1["name"]})

    {added, added_total} = capped(unit_list(MapSet.difference(to_set, from_set)))
    {removed, removed_total} = capped(unit_list(MapSet.difference(from_set, to_set)))

    %{
      "added" => added,
      "added_total" => added_total,
      "removed" => removed,
      "removed_total" => removed_total
    }
  end

  defp unit_list(set) do
    set
    |> Enum.sort()
    |> Enum.map(fn {language, name} -> %{"language" => language, "name" => name} end)
  end

  defp cycles(from_cycles, to_cycles) do
    from_by_members = cycle_map(from_cycles)
    to_by_members = cycle_map(to_cycles)

    {appeared, appeared_total} =
      capped(cycle_list(to_by_members, from_by_members))

    {disappeared, disappeared_total} =
      capped(cycle_list(from_by_members, to_by_members))

    %{
      "appeared" => appeared,
      "appeared_total" => appeared_total,
      "disappeared" => disappeared,
      "disappeared_total" => disappeared_total
    }
  end

  defp cycle_map(cycles) do
    Map.new(cycles, fn cycle -> {Enum.join(cycle["members"], ","), cycle} end)
  end

  defp cycle_list(source, other) do
    source
    |> Enum.reject(fn {key, _cycle} -> Map.has_key?(other, key) end)
    |> Enum.sort_by(fn {key, _cycle} -> key end)
    |> Enum.map(fn {_key, cycle} -> cycle end)
  end

  defp metrics(from_data, to_data) do
    %{
      "units" => triple(length(from_data["units"]), length(to_data["units"])),
      "symbols" => triple(length(from_data["symbols"]), length(to_data["symbols"])),
      "edges" => triple(dependency_edges(from_data), dependency_edges(to_data)),
      "unresolved" =>
        triple(
          length(Map.get(from_data, "unresolved", [])),
          length(Map.get(to_data, "unresolved", []))
        ),
      "lines_of_code" => triple(lines_of_code(from_data), lines_of_code(to_data)),
      "complexity" => triple(total_complexity(from_data), total_complexity(to_data)),
      "coverage" => coverage_metrics(from_data, to_data),
      "issues" => issue_metrics(from_data, to_data)
    }
  end

  defp triple(from, to), do: %{"from" => from, "to" => to, "delta" => to - from}

  defp dependency_edges(data) do
    kinds =
      data["edge_kinds"]
      |> Enum.reject(&(&1["dependency"] == false))
      |> MapSet.new(&{&1["language"], &1["name"]})

    Enum.count(data["edges"], fn edge ->
      MapSet.member?(kinds, {edge["language"], edge["kind"]})
    end)
  end

  defp lines_of_code(data) do
    Enum.reduce(data["units"], 0, fn unit, total -> total + (unit["loc"] || 0) end)
  end

  defp total_complexity(data) do
    Enum.reduce(data["symbols"], 0, fn symbol, total ->
      total + (symbol["complexity"] || 0)
    end)
  end

  defp phase_ok?(data, name) do
    phases = Map.get(data, "phases", [])

    is_list(phases) and
      Enum.any?(phases, fn phase ->
        is_map(phase) and phase["name"] == name and phase["status"] == "ok"
      end)
  end

  defp coverage_metrics(from_data, to_data) do
    if phase_ok?(from_data, "coverage") and phase_ok?(to_data, "coverage") do
      %{
        "covered_lines" =>
          triple(coverage_sum(from_data, "covered_lines"), coverage_sum(to_data, "covered_lines")),
        "relevant_lines" =>
          triple(
            coverage_sum(from_data, "relevant_lines"),
            coverage_sum(to_data, "relevant_lines")
          )
      }
    else
      nil
    end
  end

  defp coverage_sum(data, field) do
    data["coverage"]
    |> Enum.filter(&(&1["symbol"] == nil))
    |> Enum.reduce(0, fn row, total -> total + (row[field] || 0) end)
  end

  defp issue_metrics(from_data, to_data) do
    if phase_ok?(from_data, "credo") and phase_ok?(to_data, "credo") do
      %{
        "total" => triple(length(from_data["issues"]), length(to_data["issues"])),
        "by_severity" => by_severity(from_data, to_data)
      }
    else
      nil
    end
  end

  defp by_severity(from_data, to_data) do
    severities =
      (from_data["issues"] ++ to_data["issues"])
      |> Enum.map(& &1["severity"])
      |> Enum.uniq()
      |> Enum.sort()

    Map.new(severities, fn severity ->
      {severity,
       triple(
         Enum.count(from_data["issues"], &(&1["severity"] == severity)),
         Enum.count(to_data["issues"], &(&1["severity"] == severity))
       )}
    end)
  end
end
