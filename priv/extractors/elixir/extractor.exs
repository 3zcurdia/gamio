for file <- ["facts.ex", "groups.ex", "source.ex", "beam.ex"] do
  Code.require_file(file, __DIR__)
end

defmodule FactsExtractor.Main do
  @moduledoc false

  alias FactsExtractor.{Beam, Facts, Groups, Source}

  def run(argv) do
    args = parse_args(argv, %{})
    cwd = File.cwd!()
    requested = String.split(args["phases"], ",")

    {groups_phase, internal, {groups, edges, groups_unresolved}} =
      run_groups(cwd, requested, args["include-deps"] == "true")

    {source_phase, source_units, symbols, source_unresolved} =
      run_source(cwd, requested, internal)

    {beam_phase, units, beam_unresolved} = run_beam(cwd, requested, internal, source_units)

    Facts.write(
      args["out"],
      Facts.header(args["root"], args["extractor-version"]),
      [groups_phase, source_phase, beam_phase],
      groups,
      edges,
      units,
      symbols,
      groups_unresolved ++ source_unresolved ++ beam_unresolved
    )
  end

  defp parse_args(["--" <> key, value | rest], acc),
    do: parse_args(rest, Map.put(acc, key, value))

  defp parse_args([], acc), do: acc

  defp run_groups(cwd, requested, include_deps) do
    {internal, groups, edges, unresolved} = Groups.collect(cwd, include_deps)
    message = if "groups" in requested, do: nil, else: "recorded to support the requested phases"

    counts =
      Facts.counts([
        {"group", length(groups)},
        {"group_edge", length(edges)},
        {"unresolved", length(unresolved)}
      ])

    {Facts.phase("groups", "ok", message, counts), internal, {groups, edges, unresolved}}
  rescue
    error ->
      {Facts.phase("groups", "failed", Exception.message(error), %{}), nil, {[], [], []}}
  end

  defp run_source(_cwd, _requested, nil) do
    {Facts.phase("source", "skipped", "groups phase failed", %{}), [], [], []}
  end

  defp run_source(cwd, requested, internal) do
    if "source" in requested do
      {units, symbols, unresolved} = Source.collect(cwd, internal)

      counts =
        Facts.counts([
          {"unit", length(units)},
          {"symbol", length(symbols)},
          {"unresolved", length(unresolved)}
        ])

      {Facts.phase("source", "ok", nil, counts), units, symbols, unresolved}
    else
      {Facts.phase("source", "skipped", "not requested", %{}), [], [], []}
    end
  rescue
    error -> {Facts.phase("source", "failed", Exception.message(error), %{}), [], [], []}
  end

  defp run_beam(_cwd, _requested, nil, source_units) do
    {Facts.phase("beam", "skipped", "groups phase failed", %{}), source_units, []}
  end

  defp run_beam(cwd, requested, internal, source_units) do
    files = Beam.beam_files(internal)

    cond do
      "beam" not in requested ->
        {Facts.phase("beam", "skipped", "not requested", %{}), source_units, []}

      files == [] ->
        {Facts.phase("beam", "skipped", "compiled files are missing", %{}), source_units, []}

      true ->
        {units, touched, unresolved} = Beam.collect(cwd, files, source_units)
        counts = Facts.counts([{"unit", touched}, {"unresolved", length(unresolved)}])
        {Facts.phase("beam", "ok", nil, counts), units, unresolved}
    end
  rescue
    error -> {Facts.phase("beam", "failed", Exception.message(error), %{}), source_units, []}
  end
end

FactsExtractor.Main.run(System.argv())
