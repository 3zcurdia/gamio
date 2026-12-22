defmodule Gamio.Commands.Collect do
  @moduledoc """
  The `collect` command: checks a clean repository, runs one extractor per
  language and stores one run of all the facts files.
  """

  alias Gamio.Commands.{Options, Shared}
  alias Gamio.Extract.Runner
  alias Gamio.Facts.Reader

  @doc """
  Detects the project's languages, runs their extractors and stores one run.

  The repository must be clean before anything runs; a missing extractor,
  a non-zero exit, a timeout or a failed phase fails the whole collect and
  stores nothing. The temporary directory of the extractors is removed on
  every path.
  """
  @spec run([String.t()], map(), keyword()) :: {:ok, map()} | {:error, String.t()}
  def run(args, opts, adapters) do
    with {:ok, opts} <-
           Options.validate(opts, "collect", ["root", "language", "db"]),
         :ok <- require_no_args(args) do
      collect(opts, adapters)
    end
  end

  defp require_no_args([]), do: :ok
  defp require_no_args(_args), do: {:error, o3a()}

  defp collect(opts, adapters) do
    started_at = Shared.timestamp()
    cwd = opts["cwd"]
    root = Path.expand(Map.get(opts, "root", cwd), cwd)

    with {:ok, sha} <- adapters[:git].ensure_clean(root),
         {:ok, languages} <- Gamio.Extract.detect(root, opts["language"]),
         {:ok, executables} <- resolve(languages),
         {:ok, %{paths: paths, dir: dir}} <- Runner.start(executables, root) do
      run = %{root: root, git_sha: sha, started_at: started_at}
      continue(paths, dir, run, opts, adapters)
    end
  end

  defp resolve([]), do: {:ok, []}

  defp resolve([language | rest]) do
    with {:ok, exe} <- Gamio.Extract.executable(language),
         {:ok, others} <- resolve(rest) do
      {:ok, [{language, exe} | others]}
    end
  end

  defp continue(paths, dir, run, opts, adapters) do
    result =
      with {:ok, files} <- read_files(paths),
           :ok <- Shared.reject_failed_phases(files, "Cannot collect") do
        store(files, run, opts, adapters)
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

  defp store(files, run, opts, adapters) do
    ctx = Shared.context(opts, run.root, adapters)
    attrs = Map.put(run, :finished_at, Shared.timestamp())

    with {:ok, %{run_id: run_id}} <- adapters[:store].write_run(ctx, attrs, files) do
      warnings = Enum.flat_map(files, & &1.warnings)
      {:ok, %{data: summary(run_id, run.root, run.git_sha, files), warnings: warnings}}
    end
  end

  defp summary(run_id, root, sha, files) do
    %{
      "run_id" => run_id,
      "root" => root,
      "git_sha" => sha,
      "sources" => Enum.map(files, &Shared.source/1),
      "counts" => sum_counts(files)
    }
  end

  defp sum_counts(files) do
    keys = ["phase", "edge_kind", "group", "group_edge", "unit", "symbol", "edge", "unresolved"]
    empty = Map.new(keys, fn key -> {key, 0} end)

    Enum.reduce(files, empty, fn file, total ->
      Enum.reduce(file.counts, total, fn {key, count}, sum ->
        Map.update(sum, key, count, &(&1 + count))
      end)
    end)
  end

  defp o3a, do: ~s(Command "collect" takes no arguments.)
end
