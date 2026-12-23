defmodule Gamio.Commands.Collect do
  @moduledoc """
  The `collect` command: checks the repository, runs one extractor per
  language, reads the git history and stores one run of all the facts files
  and the history.

  Elixir runs built in (`Gamio.Extract.BuiltinElixir`); the `phases`,
  `include-deps`, `coverage` and `credo-json` options apply to it only.
  `coverage` is one path or a list of paths: an umbrella project exports one
  file per child application.
  """

  alias Gamio.Commands.Options
  alias Gamio.Extract.BuiltinElixir
  alias Gamio.Extract.Runner
  alias Gamio.Facts.Reader

  @phases ["source", "beam", "groups", "xref", "tests", "coverage", "credo", "ecto"]
  @default_phases ["source", "beam", "groups", "xref", "tests"]
  @options ["root", "language", "db", "phases", "include-deps", "coverage", "credo-json"]

  @doc """
  Detects the project's languages, runs their extractors and stores one run.

  A dirty repository is refused before anything runs. A root that is not a
  git repository, has no commit or has no git program still runs the
  extractors and stores a run with an empty git sha and a skipped history.
  A missing extractor, a non-zero exit, a timeout or a failed phase fails
  the whole collect and stores nothing; a failed history read does not fail
  the collect and adds a warning. The temporary directory of the extractors
  is removed on every path.
  """
  @spec run([String.t()], map(), keyword()) :: {:ok, map()} | {:error, String.t()}
  def run(args, opts, adapters) do
    with {:ok, opts} <- Options.validate(opts, "collect", @options),
         :ok <- require_no_args(args),
         {:ok, include_deps, include_deps_given?} <- parse_include_deps(opts),
         {:ok, phases, phases_given?} <- parse_phases(opts),
         {:ok, importers} <- parse_importers(opts, phases) do
      elixir_opts = [
        phases: importers.phases,
        include_deps: include_deps,
        coverage: importers.coverage,
        credo_json: importers.credo_json
      ]

      elixir_only? = phases_given? or include_deps_given? or importers.given?
      collect(opts, elixir_opts, elixir_only?, adapters)
    end
  end

  defp parse_include_deps(%{"include-deps" => "true"}), do: {:ok, true, true}
  defp parse_include_deps(%{"include-deps" => "false"}), do: {:ok, false, true}
  defp parse_include_deps(%{"include-deps" => value}), do: {:error, o7(value)}
  defp parse_include_deps(_opts), do: {:ok, false, false}

  defp parse_phases(%{"phases" => value}) do
    segments = value |> String.split(",") |> Enum.map(&String.trim/1)

    valid =
      segments != [] and Enum.all?(segments, &(&1 in @phases)) and
        Enum.uniq(segments) == segments

    if valid, do: {:ok, segments, true}, else: {:error, o8(value)}
  end

  defp parse_phases(_opts), do: {:ok, @default_phases, false}

  defp parse_importers(opts, phases) do
    coverage = opts["coverage"]
    credo_json = opts["credo-json"]

    with :ok <- require_path("coverage", "coverage", coverage, phases),
         :ok <- require_path("credo", "credo-json", credo_json, phases) do
      {:ok,
       %{
         phases: phases |> add_phase("coverage", coverage) |> add_phase("credo", credo_json),
         coverage: coverage |> List.wrap() |> Enum.map(&expand(&1, opts["cwd"])) |> Enum.uniq(),
         credo_json: expand(credo_json, opts["cwd"]),
         given?: coverage != nil or credo_json != nil
       }}
    end
  end

  defp require_path(phase, option, paths, phases) when is_list(paths) do
    if "" in paths,
      do: {:error, o10(option)},
      else: require_path(phase, option, hd(paths), phases)
  end

  defp require_path(_phase, option, "", _phases), do: {:error, o10(option)}

  defp require_path(phase, option, nil, phases) do
    if phase in phases, do: {:error, o11(phase, option)}, else: :ok
  end

  defp require_path(_phase, _option, _path, _phases), do: :ok

  defp add_phase(phases, _phase, nil), do: phases

  defp add_phase(phases, phase, _path) do
    if phase in phases, do: phases, else: phases ++ [phase]
  end

  defp expand(nil, _cwd), do: nil
  defp expand(path, cwd), do: Path.expand(path, cwd)

  defp require_no_args([]), do: :ok
  defp require_no_args(_args), do: {:error, o3a()}

  defp collect(opts, elixir_opts, elixir_only?, adapters) do
    started_at = now()
    cwd = opts["cwd"]
    root = Path.expand(Map.get(opts, "root", cwd), cwd)

    with {:ok, sha, skipped} <- git_state(root, adapters[:git]),
         {:ok, languages} <- Gamio.Extract.detect(root, opts["language"]),
         :ok <- require_elixir_only(languages, elixir_only?),
         {:ok, executables} <- resolve(Enum.reject(languages, &(&1 == "elixir"))),
         {:ok, %{paths: paths, dir: dir}} <- Runner.start(executables, root),
         {:ok, paths} <- run_builtin(languages, paths, dir, root, elixir_opts) do
      continue(paths, dir, root, {sha, skipped}, opts, adapters, started_at)
    end
  end

  defp require_elixir_only(["elixir"], _elixir_only?), do: :ok
  defp require_elixir_only(_languages, false), do: :ok
  defp require_elixir_only(languages, true), do: {:error, o9(languages)}

  defp run_builtin(languages, paths, dir, root, elixir_opts) do
    if "elixir" in languages do
      case BuiltinElixir.run(root, Path.join(dir, "elixir.jsonl"), elixir_opts) do
        {:ok, out} ->
          {:ok, Map.put(paths, "elixir", out)}

        {:error, message} ->
          Runner.cleanup(dir)
          {:error, message}
      end
    else
      {:ok, paths}
    end
  end

  defp resolve([]), do: {:ok, []}

  defp resolve([language | rest]) do
    with {:ok, exe} <- Gamio.Extract.executable(language),
         {:ok, others} <- resolve(rest) do
      {:ok, [{language, exe} | others]}
    end
  end

  defp continue(paths, dir, root, git, opts, adapters, started_at) do
    result =
      with {:ok, files} <- read_files(paths),
           :ok <- reject_failed_phases(files) do
        store(files, root, git, opts, adapters, started_at)
      end

    Runner.cleanup(dir)
    result
  end

  defp read_files(paths) do
    sorted = Enum.sort_by(Map.to_list(paths), fn {language, _path} -> language end)
    read_list(sorted, [])
  end

  defp read_list([], acc), do: {:ok, Enum.reverse(acc)}

  defp read_list([{_language, path} | rest], acc) do
    with {:ok, lines} <- Reader.read(path),
         {:ok, parsed} <- Gamio.Facts.parse(lines) do
      read_list(rest, [parsed | acc])
    end
  end

  defp reject_failed_phases(files) do
    failed =
      Enum.flat_map(files, fn file ->
        Enum.filter(file.phases, &(&1.status == "failed"))
      end)

    case failed do
      [] -> :ok
      phases -> {:error, p2(phases)}
    end
  end

  defp store(files, root, {sha, skipped}, opts, adapters, started_at) do
    db_path = Map.get(opts, "db") || Path.join(root, ".gamio/facts.db")
    ctx = Gamio.Context.new(db_path, adapters[:store], adapters[:git])
    {history, history_warnings} = history_result(root, skipped, adapters[:git])

    attrs = %{
      root: root,
      git_sha: sha,
      started_at: started_at,
      finished_at: now(),
      history: history
    }

    with {:ok, %{run_id: run_id}} <- adapters[:store].write_run(ctx, attrs, files) do
      warnings =
        Enum.flat_map(files, & &1.warnings) ++ coverage_warning(files, opts) ++ history_warnings

      {:ok, %{data: summary(run_id, root, sha, files, history), warnings: warnings}}
    end
  end

  defp coverage_warning(files, opts) do
    if opts["coverage"] == nil and Enum.any?(files, &(&1.header.language == "elixir")) do
      [w1()]
    else
      []
    end
  end

  defp summary(run_id, root, sha, files, history) do
    %{
      "run_id" => run_id,
      "root" => root,
      "git_sha" => sha,
      "sources" => Enum.map(files, &source/1),
      "counts" => sum_counts(files),
      "history" => %{
        "status" => history["status"],
        "message" => history["message"],
        "counts" => %{
          "commit" => length(history["commits"]),
          "file" => length(history["files"])
        }
      }
    }
  end

  defp git_state(root, git) do
    not_repo = "The root #{root} is not a git repository."
    no_commit = "The root #{root} has no commit yet."

    case git.ensure_clean(root) do
      {:ok, sha} -> {:ok, sha, nil}
      {:error, "git is not installed."} -> {:ok, "", "git is not installed"}
      {:error, ^not_repo} -> {:ok, "", "not a git repository"}
      {:error, ^no_commit} -> {:ok, "", "has no commit yet"}
      {:error, message} -> {:error, message}
    end
  end

  defp history_result(_root, skipped, _git) when is_binary(skipped) do
    {history_map("skipped", skipped, false, [], []), []}
  end

  defp history_result(root, nil, git) do
    case git.history(root) do
      {:ok, %{shallow: true, commits: commits, files: files}} ->
        {history_map("ok", h5(), true, commits, files), [h6(root)]}

      {:ok, %{shallow: false, commits: commits, files: files}} ->
        {history_map("ok", nil, false, commits, files), []}

      {:error, %{status: "failed", message: message}} ->
        {history_map("failed", message, false, [], []), [h10(root, message)]}

      {:error, %{status: status, message: message}} ->
        {history_map(status, message, false, [], []), []}
    end
  end

  defp history_map(status, message, shallow, commits, files) do
    %{
      "status" => status,
      "message" => message,
      "shallow" => shallow,
      "commits" => commits,
      "files" => files
    }
  end

  defp h5, do: "shallow clone: history is incomplete"

  defp h6(root),
    do: "The git history in #{root} is incomplete: the repository is a shallow clone."

  defp h10(root, message), do: "The git history in #{root} could not be read: #{message}"

  defp sum_counts(files) do
    keys = ["phase", "edge_kind", "group", "group_edge", "unit", "symbol", "edge", "unresolved"]
    empty = Map.new(keys, fn key -> {key, 0} end)

    Enum.reduce(files, empty, fn file, total ->
      Enum.reduce(file.counts, total, fn {key, count}, sum ->
        Map.update(sum, key, count, &(&1 + count))
      end)
    end)
  end

  defp source(file) do
    phases =
      Enum.map(file.phases, fn phase ->
        %{
          "name" => phase.name,
          "status" => phase.status,
          "message" => phase.message,
          "counts" => phase.counts
        }
      end)

    %{
      "language" => file.header.language,
      "extractor" => file.header.extractor,
      "extractor_version" => file.header.extractor_version,
      "toolchain" => file.header.toolchain,
      "counts" => file.counts,
      "phases" => phases
    }
  end

  defp now do
    DateTime.utc_now() |> DateTime.to_iso8601()
  end

  defp p2(phases) do
    joined =
      Enum.map_join(phases, "; ", fn phase ->
        if phase.message do
          "phase \"#{phase.name}\" failed: #{phase.message}"
        else
          "phase \"#{phase.name}\" failed"
        end
      end)

    "Cannot collect: #{joined}"
  end

  defp o7(value), do: ~s(Option --include-deps needs "true" or "false", got "#{value}".)

  defp o8(value) do
    "Option --phases needs a comma-separated subset of " <>
      ~s(source, beam, groups, xref, tests, coverage, credo, ecto, got "#{value}".)
  end

  defp o9(languages) do
    "Options --phases, --include-deps, --coverage and --credo-json apply only to elixir, " <>
      "but the detected languages are #{Enum.join(languages, ", ")}."
  end

  defp o10(option), do: "Option --#{option} needs a file path."

  defp o11(phase, option) do
    ~s(Option --phases includes "#{phase}" but --#{option} is missing.)
  end

  defp w1, do: "No coverage data was collected; coverage is stored as absent for this run."

  defp o3a, do: ~s(Command "collect" takes no arguments.)
end
