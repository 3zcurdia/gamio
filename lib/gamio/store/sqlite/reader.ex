defmodule Gamio.Store.SQLite.Reader do
  @moduledoc "Read-only queries over the store: runs, their languages and the total."

  alias Gamio.Store.SQLite

  @count_sql "SELECT COUNT(*) FROM runs"

  @runs_sql """
  SELECT id, root, git_sha, started_at, finished_at FROM runs ORDER BY id DESC LIMIT ?
  """

  @doc """
  Lists the runs of the store newest first, with their languages and the
  total number of runs.

  Opens the store read-only, so a missing file, a foreign file and a newer
  schema version are the errors this can return. The connection is closed on
  every path.
  """
  @spec list_runs(String.t(), pos_integer()) ::
          {:ok, %{runs: [map()], total: non_neg_integer()}} | {:error, String.t()}
  def list_runs(db_path, limit) do
    with {:ok, conn} <- SQLite.open_readonly(db_path) do
      read_runs(conn, limit)
    end
  end

  defp read_runs(conn, limit) do
    result =
      if table?(conn, "runs") do
        stored_runs(conn, limit)
      else
        {:ok, %{runs: [], total: 0}}
      end

    Exqlite.Sqlite3.close(conn)
    result
  end

  defp stored_runs(conn, limit) do
    with {:ok, [[total]]} <- query(conn, @count_sql, []),
         {:ok, rows} <- query(conn, @runs_sql, [limit]),
         {:ok, languages} <- languages_for(conn, rows) do
      {:ok, %{runs: build_runs(rows, languages), total: total}}
    end
  end

  defp table?(conn, name) do
    sql = "SELECT name FROM sqlite_master WHERE type = 'table' AND name = ?"

    case query(conn, sql, [name]) do
      {:ok, []} -> false
      {:ok, _rows} -> true
      {:error, _reason} -> false
    end
  end

  defp languages_for(_conn, []), do: {:ok, %{}}

  defp languages_for(conn, rows) do
    ids = Enum.map(rows, fn [id | _rest] -> id end)
    placeholders = Enum.map_join(ids, ", ", fn _ -> "?" end)
    sql = "SELECT run_id, language FROM run_sources WHERE run_id IN (#{placeholders})"

    with {:ok, language_rows} <- query(conn, sql <> " ORDER BY run_id, language", ids) do
      {:ok, group_languages(language_rows)}
    end
  end

  defp group_languages(language_rows) do
    Enum.reduce(language_rows, %{}, fn [run_id, language], acc ->
      Map.update(acc, run_id, [language], &(&1 ++ [language]))
    end)
  end

  defp build_runs(rows, languages) do
    Enum.map(rows, fn [id, root, sha, started, finished] ->
      %{
        "id" => id,
        "root" => root,
        "git_sha" => sha,
        "started_at" => started,
        "finished_at" => finished,
        "languages" => Map.get(languages, id, [])
      }
    end)
  end

  defp query(conn, sql, params) do
    with {:ok, stmt} <- Exqlite.Sqlite3.prepare(conn, sql),
         :ok <- Exqlite.Sqlite3.bind(stmt, params),
         {:ok, rows} <- Exqlite.Sqlite3.fetch_all(conn, stmt) do
      Exqlite.Sqlite3.release(conn, stmt)
      {:ok, rows}
    end
  end
end
