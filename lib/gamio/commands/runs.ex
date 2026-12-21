defmodule Gamio.Commands.Runs do
  @moduledoc """
  The `runs` command: lists runs newest first with their staleness against
  the current HEAD of each recorded root.
  """

  alias Gamio.Commands.Options

  @default_limit 20

  @doc """
  Lists the store's runs newest first.

  Each run carries its id, start and finish times, root, git sha, languages
  and `stale`: `false` when the run's sha is the root's current HEAD,
  `true` when it differs, `null` when the HEAD cannot be read — which also
  adds one warning naming the root and the reason. Uncommitted changes never
  affect staleness.
  """
  @spec run([String.t()], map(), keyword()) :: {:ok, map()} | {:error, String.t()}
  def run(args, opts, adapters) do
    with {:ok, opts} <- Options.validate(opts, "runs", ["limit", "db"]),
         :ok <- require_no_args(args),
         {:ok, limit} <- limit(opts),
         {:ok, %{runs: runs, total: total}} <-
           adapters[:store].list_runs(context(opts, adapters), limit) do
      roots = runs |> Enum.map(& &1["root"]) |> Enum.uniq()
      head_list = Enum.map(roots, fn root -> {root, adapters[:git].head(root)} end)
      head_map = Map.new(head_list)
      warnings = for {root, {:error, reason}} <- head_list, do: w3(root, reason)

      data = %{"runs" => describe(runs, head_map), "total" => total}

      {:ok, %{data: data, warnings: warnings}}
    end
  end

  defp require_no_args([]), do: :ok
  defp require_no_args(_args), do: {:error, o3a()}

  defp limit(opts) do
    case Map.fetch(opts, "limit") do
      :error ->
        {:ok, @default_limit}

      {:ok, value} ->
        case Integer.parse(value) do
          {n, ""} when n > 0 -> {:ok, n}
          _other -> {:error, o4()}
        end
    end
  end

  defp context(opts, adapters) do
    cwd = opts["cwd"]
    db_path = Map.get(opts, "db") || Path.join(cwd, ".gamio/facts.db")

    Gamio.Context.new(db_path, adapters[:store], adapters[:git])
  end

  defp describe(runs, head_map) do
    Enum.map(runs, fn run ->
      %{
        "id" => run["id"],
        "started_at" => run["started_at"],
        "finished_at" => run["finished_at"],
        "root" => run["root"],
        "git_sha" => run["git_sha"],
        "languages" => run["languages"],
        "stale" => stale(run, head_map)
      }
    end)
  end

  defp stale(run, head_map) do
    case Map.fetch(head_map, run["root"]) do
      {:ok, {:ok, head}} -> head != run["git_sha"]
      {:ok, {:error, _reason}} -> nil
      :error -> nil
    end
  end

  defp w3(root, reason), do: "could not read HEAD in #{root}: #{reason}."

  defp o3a, do: ~s(Command "runs" takes no arguments.)
  defp o4, do: "Option --limit needs a positive integer."
end
