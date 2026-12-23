for file <- [
      "facts.ex",
      "groups.ex",
      "source.ex",
      "beam.ex",
      "tracer.ex",
      "xref.ex",
      "coverage.ex",
      "credo.ex",
      "ecto.ex"
    ] do
  Code.require_file(file, __DIR__)
end

defmodule FactsExtractor.Main do
  @moduledoc false

  alias FactsExtractor.{Beam, Coverage, Credo, Ecto, Facts, Groups, Source, Xref}

  def run(argv) do
    args = parse_args(argv, %{})
    cwd = File.cwd!()
    requested = String.split(args["phases"], ",")

    {groups_phase, internal, {groups, group_edges, groups_unresolved}} =
      run_groups(cwd, requested, args["include-deps"] == "true")

    {source_phase, source_units, symbols, source_unresolved} =
      run_source(cwd, requested, internal)

    {xref_phase, edge_kinds, traced, untraced} =
      run_xref(cwd, requested, internal, source_phase)

    {beam_phase, units, beam_unresolved} = run_beam(cwd, requested, internal, source_units)

    {tests_phase, test_units, test_symbols, tests_unresolved} =
      run_tests(cwd, requested, internal, units)

    {edges, unrecorded} = Xref.keep_recorded(traced, units)
    xref_unresolved = untraced ++ unrecorded

    {coverage_phase, coverage, coverage_unresolved} =
      run_coverage(args, requested, units, symbols)

    {credo_phase, issues} = run_credo(args, requested)

    {ecto_phase, ecto_kinds, ecto_edges, units, ecto_unresolved} =
      run_ecto(cwd, requested, internal, units)

    Facts.write(args["out"], Facts.header(args["root"], args["extractor-version"]), %{
      "phases" => [
        groups_phase,
        source_phase,
        xref_counts(xref_phase, edge_kinds, edges, xref_unresolved),
        beam_phase,
        tests_phase,
        coverage_phase,
        credo_phase,
        ecto_phase
      ],
      "edge_kinds" => edge_kinds ++ ecto_kinds,
      "groups" => groups,
      "group_edges" => group_edges,
      "units" => units ++ test_units,
      "symbols" => symbols ++ test_symbols,
      "edges" => edges ++ ecto_edges,
      "unresolved" =>
        groups_unresolved ++
          source_unresolved ++
          tests_unresolved ++
          xref_unresolved ++ beam_unresolved ++ coverage_unresolved ++ ecto_unresolved,
      "coverage" => coverage,
      "issues" => issues
    })
  end

  defp parse_args(["--coverage", path | rest], acc),
    do: parse_args(rest, Map.update(acc, "coverage", [path], &(&1 ++ [path])))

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
    if Enum.any?(["source", "xref", "coverage", "ecto"], &(&1 in requested)) do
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

  defp run_tests(_cwd, _requested, nil, _units) do
    {Facts.phase("tests", "skipped", "groups phase failed", %{}), [], [], []}
  end

  defp run_tests(cwd, requested, internal, units) do
    if "tests" in requested do
      {test_units, symbols, unresolved} = Source.collect_tests(cwd, internal, units)

      counts =
        Facts.counts([
          {"unit", length(test_units)},
          {"symbol", length(symbols)},
          {"unresolved", length(unresolved)}
        ])

      {Facts.phase("tests", "ok", nil, counts), test_units, symbols, unresolved}
    else
      {Facts.phase("tests", "skipped", "not requested", %{}), [], [], []}
    end
  rescue
    error -> {Facts.phase("tests", "failed", Exception.message(error), %{}), [], [], []}
  end

  defp run_xref(_cwd, _requested, nil, _source_phase) do
    {Facts.phase("xref", "skipped", "groups phase failed", %{}), [], [], []}
  end

  defp run_xref(_cwd, _requested, _internal, %{"status" => "failed"}) do
    {Facts.phase("xref", "skipped", "source phase failed", %{}), [], [], []}
  end

  defp run_xref(cwd, requested, internal, _source_phase) do
    if "xref" in requested do
      case Xref.collect(cwd, internal) do
        {:ok, edges, untraced} ->
          phase = Facts.phase("xref", "ok", "recompiled the project", %{})
          {phase, Xref.edge_kinds(), edges, untraced}

        {:error, message} ->
          {Facts.phase("xref", "failed", message, %{}), [], [], []}
      end
    else
      {Facts.phase("xref", "skipped", "not requested", %{}), [], [], []}
    end
  rescue
    error -> {Facts.phase("xref", "failed", Exception.message(error), %{}), [], [], []}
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

  defp run_coverage(args, requested, units, symbols) do
    cond do
      "coverage" not in requested ->
        {Facts.phase("coverage", "skipped", "not requested", %{}), [], []}

      args["coverage"] == nil ->
        {Facts.phase("coverage", "failed", "missing --coverage path", %{}), [], []}

      true ->
        coverage_phase(Coverage.collect(args["coverage"], units, symbols))
    end
  rescue
    error -> {Facts.phase("coverage", "failed", Exception.message(error), %{}), [], []}
  end

  defp coverage_phase({:ok, {coverage, unresolved}}) do
    counts = Facts.counts([{"coverage", length(coverage)}, {"unresolved", length(unresolved)}])
    {Facts.phase("coverage", "ok", nil, counts), coverage, unresolved}
  end

  defp coverage_phase({:error, message}) do
    {Facts.phase("coverage", "failed", message, %{}), [], []}
  end

  defp run_credo(args, requested) do
    cond do
      "credo" not in requested ->
        {Facts.phase("credo", "skipped", "not requested", %{}), []}

      args["credo-json"] == nil ->
        {Facts.phase("credo", "failed", "missing --credo-json path", %{}), []}

      true ->
        credo_phase(Credo.collect(args["credo-json"]))
    end
  rescue
    error -> {Facts.phase("credo", "failed", Exception.message(error), %{}), []}
  end

  defp credo_phase({:ok, issues}) do
    {Facts.phase("credo", "ok", nil, Facts.counts([{"issue", length(issues)}])), issues}
  end

  defp credo_phase({:error, message}), do: {Facts.phase("credo", "failed", message, %{}), []}

  defp run_ecto(_cwd, _requested, nil, units) do
    {Facts.phase("ecto", "skipped", "groups phase failed", %{}), [], [], units, []}
  end

  defp run_ecto(cwd, requested, internal, units) do
    if "ecto" in requested do
      {edge_kinds, edges, units, unresolved} = Ecto.collect(cwd, internal, units)

      counts =
        Facts.counts([
          {"edge_kind", length(edge_kinds)},
          {"edge", length(edges)},
          {"unresolved", length(unresolved)}
        ])

      {Facts.phase("ecto", "ok", nil, counts), edge_kinds, edges, units, unresolved}
    else
      {Facts.phase("ecto", "skipped", "not requested", %{}), [], [], units, []}
    end
  rescue
    error -> {Facts.phase("ecto", "failed", Exception.message(error), %{}), [], [], units, []}
  end
end

FactsExtractor.Main.run(System.argv())
