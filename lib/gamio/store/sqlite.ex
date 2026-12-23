defmodule Gamio.Store.SQLite do
  @moduledoc """
  The SQLite fact store: it owns opening the file, creating the schema and
  wiring the writer and the reader. The only place that references Exqlite.
  """

  @behaviour Gamio.Ports.FactStore

  alias Gamio.Store.SQLite.{Reader, Schema, Writer}

  @min_integer -0x8000000000000000
  @max_integer 0x7FFFFFFFFFFFFFFF

  @impl true
  @spec write_run(Gamio.Context.t(), Gamio.Ports.FactStore.run_attrs(), [Gamio.Facts.file()]) ::
          {:ok, %{run_id: pos_integer()}} | {:error, String.t()}
  def write_run(ctx, attrs, files) do
    Writer.write_run(ctx.db_path, attrs, files)
  end

  @impl true
  @spec list_runs(Gamio.Context.t(), pos_integer()) ::
          {:ok, %{runs: [map()], total: non_neg_integer()}} | {:error, String.t()}
  def list_runs(ctx, limit) do
    Reader.list_runs(ctx.db_path, limit)
  end

  @impl true
  @spec resolve_run(Gamio.Context.t(), pos_integer() | nil) ::
          {:ok, map()} | {:error, String.t()}
  def resolve_run(ctx, requested) do
    Reader.resolve_run(ctx.db_path, requested)
  end

  @impl true
  @spec describe_run(Gamio.Context.t(), pos_integer()) ::
          {:ok, %{String.t() => list()}} | {:error, String.t()}
  def describe_run(ctx, run_id) do
    Reader.describe_run(ctx.db_path, run_id)
  end

  @impl true
  @spec query(
          Gamio.Context.t(),
          pos_integer(),
          String.t(),
          [term()],
          pos_integer(),
          non_neg_integer()
        ) ::
          {:ok,
           %{
             columns: [String.t()],
             rows: [map()],
             total: non_neg_integer(),
             truncated: boolean()
           }}
          | {:error, String.t()}
  def query(ctx, run_id, sql, params, limit, offset) do
    Reader.query(ctx.db_path, run_id, sql, params, limit, offset)
  end

  @impl true
  @spec module_info(
          Gamio.Context.t(),
          pos_integer(),
          String.t(),
          %{depth: pos_integer(), language: String.t() | nil}
        ) :: {:ok, map()} | {:error, String.t()}
  def module_info(ctx, run_id, name, opts) do
    Reader.module_info(ctx.db_path, run_id, name, opts)
  end

  @impl true
  @spec graph(Gamio.Context.t(), pos_integer(), map()) :: {:ok, map()} | {:error, String.t()}
  def graph(ctx, run_id, opts) do
    Reader.graph(ctx.db_path, run_id, opts)
  end

  @impl true
  @spec analysis_data(Gamio.Context.t(), pos_integer()) ::
          {:ok, %{String.t() => term()}} | {:error, String.t()}
  def analysis_data(ctx, run_id) do
    Reader.analysis_data(ctx.db_path, run_id)
  end

  @doc """
  Opens the store read-only and checks that its schema version is readable.
  """
  @spec open_readonly(String.t()) :: {:ok, Exqlite.Sqlite3.db()} | {:error, String.t()}
  def open_readonly(db_path) do
    if File.exists?(db_path) do
      open_and_check(db_path)
    else
      {:error, s1(db_path)}
    end
  end

  @doc """
  Opens the store for writing, creating it and its schema when absent.
  """
  @spec open_write(String.t()) :: {:ok, Exqlite.Sqlite3.db()} | {:error, String.t()}
  def open_write(db_path) do
    with :ok <- prepare_dir(db_path) do
      case Exqlite.Sqlite3.open(db_path) do
        {:ok, conn} -> prepare_store(conn, db_path)
        {:error, reason} -> {:error, s4(db_path, reason)}
      end
    end
  end

  @doc """
  Binds `values` to a prepared statement.

  SQLite holds signed 64-bit integers and exqlite raises on a larger one, so
  such a value is returned as an error before anything is bound.
  """
  @spec bind(Exqlite.Sqlite3.statement(), [term()]) :: :ok | {:error, term()}
  def bind(stmt, values) do
    case Enum.find(values, &oversized?/1) do
      nil -> Exqlite.Sqlite3.bind(stmt, values)
      value -> {:error, "the integer #{value} does not fit in 64 bits"}
    end
  end

  defp oversized?(value), do: is_integer(value) and value not in @min_integer..@max_integer

  @doc """
  Closes a store connection.
  """
  @spec close(Exqlite.Sqlite3.db()) :: :ok
  def close(conn), do: Exqlite.Sqlite3.close(conn)

  defp open_and_check(db_path) do
    case Exqlite.Sqlite3.open(db_path, mode: :readonly) do
      {:ok, conn} -> check_opened(conn, db_path)
      {:error, reason} -> {:error, s4(db_path, reason)}
    end
  end

  defp check_opened(conn, db_path) do
    case check_schema(conn, db_path) do
      :ok -> {:ok, conn}
      {:error, _message} = error -> close_with(conn, error)
    end
  end

  defp prepare_store(conn, db_path) do
    case Exqlite.Sqlite3.execute(conn, "PRAGMA foreign_keys=ON") do
      :ok -> run_ensure_schema(conn, db_path)
      {:error, reason} -> close_with(conn, {:error, s4(db_path, reason)})
    end
  end

  defp run_ensure_schema(conn, db_path) do
    case ensure_schema(conn, db_path) do
      :ok -> {:ok, conn}
      {:error, _message} = error -> close_with(conn, error)
    end
  end

  defp close_with(conn, result) do
    Exqlite.Sqlite3.close(conn)
    result
  end

  defp check_schema(conn, db_path) do
    case table_names(conn) do
      {:ok, tables} -> classify_tables(tables, conn, db_path)
      {:error, reason} -> {:error, s4(db_path, reason)}
    end
  end

  defp classify_tables([], _conn, _db_path), do: :ok

  defp classify_tables(tables, conn, db_path) do
    if "meta" in tables do
      check_version(conn, db_path)
    else
      {:error, s2(db_path)}
    end
  end

  defp check_version(conn, db_path) do
    case meta_value(conn) do
      {:ok, value} -> classify_version(value, db_path)
      :error -> {:error, s2(db_path)}
      {:error, reason} -> {:error, s4(db_path, reason)}
    end
  end

  defp classify_version(value, db_path) do
    case Integer.parse(value) do
      {3, ""} -> :ok
      {version, ""} when version in [1, 2] -> {:error, s6(db_path, version)}
      {version, ""} when version > 3 -> {:error, s3(db_path, version)}
      _other -> {:error, s2(db_path)}
    end
  end

  defp ensure_schema(conn, db_path) do
    case table_names(conn) do
      {:ok, []} -> create_schema(conn, db_path)
      {:ok, tables} -> upgrade_or_check(tables, conn, db_path)
      {:error, reason} -> {:error, s4(db_path, reason)}
    end
  end

  defp upgrade_or_check(tables, conn, db_path) do
    if "meta" in tables do
      upgrade_or_check_version(conn, db_path)
    else
      {:error, s2(db_path)}
    end
  end

  defp upgrade_or_check_version(conn, db_path) do
    case meta_value(conn) do
      {:ok, "1"} -> migrate_store(conn, db_path, 1)
      {:ok, "2"} -> migrate_store(conn, db_path, 2)
      {:ok, "3"} -> :ok
      {:ok, value} -> classify_version(value, db_path)
      :error -> {:error, s2(db_path)}
      {:error, reason} -> {:error, s4(db_path, reason)}
    end
  end

  defp migrate_store(conn, db_path, version) do
    with :ok <- Exqlite.Sqlite3.execute(conn, "BEGIN IMMEDIATE"),
         :ok <- run_migration(conn, version) do
      case Exqlite.Sqlite3.execute(conn, "COMMIT") do
        :ok -> :ok
        {:error, reason} -> rollback_upgrade(conn, db_path, reason)
      end
    else
      {:error, reason} -> rollback_upgrade(conn, db_path, reason)
    end
  end

  defp rollback_upgrade(conn, db_path, reason) do
    _ = Exqlite.Sqlite3.execute(conn, "ROLLBACK")
    {:error, s7(db_path, reason)}
  end

  defp migration_step(conn, statement) do
    case Exqlite.Sqlite3.execute(conn, statement) do
      :ok -> {:cont, :ok}
      {:error, reason} -> {:halt, {:error, reason}}
    end
  end

  defp run_migration(conn, version) do
    case Schema.migration_statements(version) do
      statements when is_list(statements) ->
        Enum.reduce_while(statements, :ok, fn statement, :ok ->
          migration_step(conn, statement)
        end)

      :error ->
        {:error, "unknown schema version"}
    end
  end

  defp create_schema(conn, db_path) do
    Enum.reduce_while(Schema.statements(), :ok, fn statement, :ok ->
      case Exqlite.Sqlite3.execute(conn, statement) do
        :ok -> {:cont, :ok}
        {:error, reason} -> {:halt, {:error, s4(db_path, reason)}}
      end
    end)
  end

  defp table_names(conn) do
    sql = "SELECT name FROM sqlite_master WHERE type = 'table'"

    case Exqlite.Sqlite3.prepare(conn, sql) do
      {:ok, stmt} -> fetch_names(conn, stmt)
      {:error, reason} -> {:error, reason}
    end
  end

  defp fetch_names(conn, stmt) do
    result = Exqlite.Sqlite3.fetch_all(conn, stmt)
    Exqlite.Sqlite3.release(conn, stmt)

    with {:ok, rows} <- result do
      {:ok, Enum.map(rows, fn [name] -> name end)}
    end
  end

  defp meta_value(conn) do
    sql = "SELECT value FROM meta WHERE key = 'schema_version'"

    case Exqlite.Sqlite3.prepare(conn, sql) do
      {:ok, stmt} -> fetch_meta(conn, stmt)
      {:error, reason} -> {:error, reason}
    end
  end

  defp fetch_meta(conn, stmt) do
    result = Exqlite.Sqlite3.fetch_all(conn, stmt)
    Exqlite.Sqlite3.release(conn, stmt)

    case result do
      {:ok, [[value]]} -> {:ok, value}
      {:ok, []} -> :error
      {:error, reason} -> {:error, reason}
    end
  end

  defp prepare_dir(db_path) do
    dir = Path.dirname(db_path)

    if File.dir?(dir) do
      :ok
    else
      create_dir(dir, db_path)
    end
  end

  defp create_dir(dir, db_path) do
    with :ok <- File.mkdir_p(dir),
         :ok <- write_gitignore(dir) do
      :ok
    else
      {:error, reason} -> {:error, s4(db_path, to_string(:file.format_error(reason)))}
    end
  end

  defp write_gitignore(dir) do
    gitignore = Path.join(dir, ".gitignore")

    if Path.basename(dir) == ".gamio" and not File.exists?(gitignore) do
      File.write(gitignore, "*\n")
    else
      :ok
    end
  end

  defp s1(path), do: "No store at #{path}. Run gamio collect first."
  defp s2(path), do: "The file at #{path} is not a Gamio store."

  defp s3(path, version),
    do: "The store at #{path} uses schema version #{version}, newer than this Gamio supports (3)."

  defp s6(path, version),
    do:
      "The store at #{path} uses schema version #{version}; this Gamio needs schema version 3. Run gamio collect to upgrade."

  defp s7(path, reason), do: "Cannot upgrade the store at #{path}: #{format(reason)}."

  defp s4(path, reason), do: "Cannot open the store at #{path}: #{format(reason)}."

  defp format(reason) when is_binary(reason), do: reason
  defp format(reason), do: inspect(reason)
end
