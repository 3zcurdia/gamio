defmodule Gamio.Commands.Ingest do
  @moduledoc """
  The `ingest` command: validates a facts file against a clean repository
  and stores it as a new run.
  """

  alias Gamio.Commands.Options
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
    cwd = opts["cwd"]
    path = Path.expand(file, cwd)

    with {:ok, lines} <- Reader.read(path),
         {:ok, parsed} <- Gamio.Facts.parse(lines),
         :ok <- reject_failed_phases(parsed) do
      root = Path.expand(Map.get(opts, "root", parsed.header.root), cwd)

      with {:ok, sha} <- adapters[:git].ensure_clean(root),
           {:ok, %{run_id: run_id}} <- write_run(opts, parsed, root, cwd, sha, adapters) do
        {:ok, %{data: summary(run_id, root, sha, parsed), warnings: parsed.warnings}}
      end
    end
  end

  defp reject_failed_phases(parsed) do
    case Enum.filter(parsed.phases, &(&1.status == "failed")) do
      [] -> :ok
      failed -> {:error, p1(failed)}
    end
  end

  defp write_run(opts, parsed, root, cwd, sha, adapters) do
    db_path = Map.get(opts, "db") || Path.join(cwd, ".gamio/facts.db")
    ctx = Gamio.Context.new(db_path, adapters[:store], adapters[:git])

    attrs = %{root: root, git_sha: sha, started_at: now(), finished_at: now()}

    adapters[:store].write_run(ctx, attrs, [parsed])
  end

  defp summary(run_id, root, sha, parsed) do
    %{
      "run_id" => run_id,
      "root" => root,
      "git_sha" => sha,
      "sources" => [source(parsed)],
      "counts" => parsed.counts
    }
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

  defp p1(phases) do
    joined =
      Enum.map_join(phases, "; ", fn phase ->
        if phase.message do
          "phase \"#{phase.name}\" failed: #{phase.message}"
        else
          "phase \"#{phase.name}\" failed"
        end
      end)

    "Cannot ingest the facts file: #{joined}"
  end

  defp o3b, do: ~s(Command "ingest" takes one argument: the facts file.)
end
