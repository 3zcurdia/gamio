defmodule Gamio.Commands.Ingest do
  @moduledoc """
  The `ingest` command: validates a facts file against a clean repository
  and stores it as a new run.
  """

  alias Gamio.Commands.{Options, Shared}
  alias Gamio.Facts.Reader

  @doc """
  Stores one facts file as a new run.

  The file is read and validated first, then the root it names (or `--root`)
  must be a clean repository, and only then is the run written — in that
  order, so a bad file wins over a bad root. A file with a failed phase is
  rejected whole; unknown record types and fields are stored with warnings.
  """
  @spec run([String.t()], map(), keyword()) :: {:ok, map()} | {:error, String.t()}
  def run(args, opts, adapters) do
    with {:ok, opts} <- Options.validate(opts, "ingest", ["root", "db"]),
         {:ok, file} <- one_argument(args) do
      ingest(file, opts, adapters)
    end
  end

  defp one_argument([file]), do: {:ok, file}
  defp one_argument(_args), do: {:error, o3b()}

  defp ingest(file, opts, adapters) do
    started_at = Shared.timestamp()
    cwd = opts["cwd"]
    path = Path.expand(file, cwd)

    with {:ok, lines} <- Reader.read(path),
         {:ok, parsed} <- Gamio.Facts.parse(lines),
         :ok <- Shared.reject_failed_phases([parsed], "Cannot ingest the facts file") do
      root = Path.expand(Map.get(opts, "root", parsed.header.root), cwd)

      with {:ok, sha} <- adapters[:git].ensure_clean(root),
           attrs = %{root: root, git_sha: sha, started_at: started_at},
           {:ok, %{run_id: run_id}} <- write_run(opts, parsed, attrs, adapters) do
        {:ok, %{data: summary(run_id, root, sha, parsed), warnings: parsed.warnings}}
      end
    end
  end

  defp write_run(opts, parsed, attrs, adapters) do
    ctx = Shared.context(opts, opts["cwd"], adapters)
    attrs = Map.put(attrs, :finished_at, Shared.timestamp())

    adapters[:store].write_run(ctx, attrs, [parsed])
  end

  defp summary(run_id, root, sha, parsed) do
    %{
      "run_id" => run_id,
      "root" => root,
      "git_sha" => sha,
      "sources" => [Shared.source(parsed)],
      "counts" => parsed.counts
    }
  end

  defp o3b, do: ~s(Command "ingest" takes one argument: the facts file.)
end
