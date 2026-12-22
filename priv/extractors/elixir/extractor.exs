for file <- ["facts.ex", "groups.ex", "source.ex", "beam.ex", "tracer.ex", "xref.ex"] do
  Code.require_file(file, __DIR__)
end

defmodule FactsExtractor.Main do
  @moduledoc false

  alias FactsExtractor.{Beam, Facts, Groups, Source, Xref}

  def run(argv) do
    args = parse_args(argv, %{})
    cwd = File.cwd!()
    requested = String.split(args["phases"], ",")

    {groups_phase, internal, {groups, group_edges, groups_unresolved}} =
      run_groups(cwd, requested, args["include-deps"] == "true")

    {source_phase, source_units, symbols, source_unresolved} =
      run_source(cwd, requested, internal)

    {xref_phase, edge_kinds, traced} = run_xref(cwd, requested, internal, source_phase)
    {beam_phase, units, beam_unresolved} = run_beam(cwd, requested, internal, source_units)
    {edges, xref_unresolved} = Xref.keep_recorded(traced, units)

    Facts.write(args["out"], Facts.header(args["root"], args["extractor-version"]), %{
      "phases" => [
        groups_phase,
        source_phase,
        xref_counts(xref_phase, edge_kinds, edges, xref_unresolved),
        beam_phase
      ],
      "edge_kinds" => edge_kinds,
      "groups" => groups,
      "group_edges" => group_edges,
      "units" => units,
      "symbols" => symbols,
      "edges" => edges,
      "unresolved" => groups_unresolved ++ source_unresolved ++ xref_unresolved ++ beam_unresolved
    })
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
    if "source" in requested or "xref" in requested do
      {units, symbols, unresolved} = Source.collect(cwd, internal)

      message =
        if "source" in requested, do: nil, else: "recorded to support the requested phases"

      counts =
        Facts.counts([
          {"unit", length(units)},
          {"symbol", length(symbols)},
          {"unresolved", length(unresolved)}
        ])

      {Facts.phase("source", "ok", message, counts), units, symbols, unresolved}
    else
      {Facts.phase("source", "skipped", "not requested", %{}), [], [], []}
    end
  rescue
    error -> {Facts.phase("source", "failed", Exception.message(error), %{}), [], [], []}
  end

  defp run_xref(_cwd, _requested, nil, _source_phase) do
    {Facts.phase("xref", "skipped", "groups phase failed", %{}), [], []}
  end

  defp run_xref(_cwd, _requested, _internal, %{"status" => "failed"}) do
    {Facts.phase("xref", "skipped", "source phase failed", %{}), [], []}
  end

  defp run_xref(cwd, requested, internal, _source_phase) do
    if "xref" in requested do
      case Xref.collect(cwd, internal) do
        {:ok, edges} ->
          {Facts.phase("xref", "ok", "recompiled the project", %{}), Xref.edge_kinds(), edges}

        {:error, message} ->
          {Facts.phase("xref", "failed", message, %{}), [], []}
      end
    else
      {Facts.phase("xref", "skipped", "not requested", %{}), [], []}
    end
  rescue
    error -> {Facts.phase("xref", "failed", Exception.message(error), %{}), [], []}
  end

  defp xref_counts(%{"status" => "ok"} = phase, edge_kinds, edges, unresolved) do
    counts =
      Facts.counts([
        {"edge_kind", length(edge_kinds)},
        {"edge", length(edges)},
        {"unresolved", length(unresolved)}
      ])

    %{phase | "counts" => counts}
  end

  defp xref_counts(phase, _edge_kinds, _edges, _unresolved), do: phase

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
