defmodule Gamio.Store.SQLite.Reader do
  @moduledoc "Read-only queries over the store: runs, run-scoped queries, module dossiers and graph views."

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
    with {:ok, [[total]]} <- read_rows(conn, @count_sql, []),
         {:ok, rows} <- read_rows(conn, @runs_sql, [limit]),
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

    with {:ok, language_rows} <- read_rows(conn, sql <> " ORDER BY run_id, language", ids) do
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

  @run_sql "SELECT id, root, git_sha, started_at, finished_at FROM runs"

  @doc """
  Returns the requested run, or the newest run when `requested` is `nil`,
  as a map with its id, root, git sha, times and sorted languages.
  """
  @spec resolve_run(String.t(), pos_integer() | nil) :: {:ok, map()} | {:error, String.t()}
  def resolve_run(db_path, requested) do
    with {:ok, conn} <- SQLite.open_readonly(db_path) do
      result = find_run(conn, db_path, requested)
      Exqlite.Sqlite3.close(conn)
      result
    end
  end

  @doc """
  Returns the run's sorted languages and its declared edge kinds sorted by
  language and name, with `compile_time` as a boolean.
  """
  @spec describe_run(String.t(), pos_integer()) ::
          {:ok, %{String.t() => list()}} | {:error, String.t()}
  def describe_run(db_path, run_id) do
    with {:ok, conn} <- SQLite.open_readonly(db_path) do
      result = read_description(conn, run_id)
      Exqlite.Sqlite3.close(conn)
      result
    end
  end

  defp find_run(conn, db_path, requested) do
    if table?(conn, "runs") do
      read_run(conn, db_path, requested)
    else
      {:error, ss1(db_path)}
    end
  end

  defp read_run(conn, db_path, nil) do
    case read_rows(conn, @run_sql <> " ORDER BY id DESC LIMIT 1", []) do
      {:ok, [row]} -> run_with_languages(conn, row)
      {:ok, []} -> {:error, ss1(db_path)}
      {:error, _message} = error -> error
    end
  end

  defp read_run(conn, db_path, id) do
    case read_rows(conn, @run_sql <> " WHERE id = ?", [id]) do
      {:ok, [row]} -> run_with_languages(conn, row)
      {:ok, []} -> {:error, ss2(db_path, id)}
      {:error, _message} = error -> error
    end
  end

  defp run_with_languages(conn, [id, root, sha, started, finished]) do
    with {:ok, languages} <- run_languages(conn, id) do
      {:ok,
       %{
         "id" => id,
         "root" => root,
         "git_sha" => sha,
         "started_at" => started,
         "finished_at" => finished,
         "languages" => languages
       }}
    end
  end

  defp run_languages(conn, run_id) do
    sql = "SELECT language FROM run_sources WHERE run_id = ? ORDER BY language"

    with {:ok, rows} <- read_rows(conn, sql, [run_id]) do
      {:ok, Enum.map(rows, &hd/1)}
    end
  end

  defp read_description(conn, run_id) do
    sql =
      "SELECT language, name, compile_time, meaning FROM edge_kinds WHERE run_id = ? ORDER BY language, name"

    with {:ok, languages} <- run_languages(conn, run_id),
         {:ok, rows} <- read_rows(conn, sql, [run_id]) do
      {:ok, %{"languages" => languages, "edge_kinds" => Enum.map(rows, &edge_kind/1)}}
    end
  end

  defp edge_kind([language, name, compile_time, meaning]) do
    %{
      "language" => language,
      "name" => name,
      "compile_time" => compile_time == 1,
      "meaning" => meaning
    }
  end

  @doc """
  Returns the read-only snapshot of one run that the analyses read: its
  languages, units, symbols, edges, edge kinds, groups and group edges,
  each sorted as its query orders them, with the stored 0/1 flags
  decoded to booleans (and a nil `specced` kept nil). The `flags` of a unit
  name its attributes that are true, such as `test`.
  """
  @spec analysis_data(String.t(), pos_integer()) ::
          {:ok, %{String.t() => term()}} | {:error, String.t()}
  def analysis_data(db_path, run_id) do
    with {:ok, conn} <- SQLite.open_readonly(db_path) do
      result = read_analysis_data(conn, run_id)
      Exqlite.Sqlite3.close(conn)
      result
    end
  end

  defp read_analysis_data(conn, run_id) do
    with {:ok, languages} <-
           read_rows(
             conn,
             "SELECT language FROM run_sources WHERE run_id = ? ORDER BY language",
             [
               run_id
             ]
           ),
         {:ok, units} <-
           read_rows(
             conn,
             "SELECT language, name, kind, group_name, file, line, loc, documented FROM units WHERE run_id = ? ORDER BY language, name",
             [run_id]
           ),
         {:ok, symbols} <-
           read_rows(
             conn,
             "SELECT language, unit_name, name, arity, kind, public, file, line_start, line_end, loc, complexity, documented, specced FROM symbols WHERE run_id = ? ORDER BY language, unit_name, name, arity, kind",
             [run_id]
           ),
         {:ok, edges} <-
           read_rows(
             conn,
             "SELECT language, kind, from_unit, from_symbol_name, from_symbol_arity, to_unit, to_symbol_name, to_symbol_arity, file, line FROM edges WHERE run_id = ? ORDER BY language, kind, from_unit, from_symbol_name, from_symbol_arity, to_unit, to_symbol_name, to_symbol_arity, file, line",
             [run_id]
           ),
         {:ok, edge_kinds} <-
           read_rows(
             conn,
             "SELECT language, name, compile_time, meaning, dependency FROM edge_kinds WHERE run_id = ? ORDER BY language, name",
             [run_id]
           ),
         {:ok, groups} <-
           read_rows(
             conn,
             "SELECT language, name, kind, path, external FROM groups WHERE run_id = ? ORDER BY language, name",
             [run_id]
           ),
         {:ok, group_edges} <-
           read_rows(
             conn,
             "SELECT language, from_group, to_group, kind FROM group_edges WHERE run_id = ? ORDER BY language, from_group, to_group, kind",
             [run_id]
           ),
         {:ok, phases} <-
           read_rows(
             conn,
             "SELECT language, name, status FROM phase_results WHERE run_id = ? ORDER BY language, name",
             [run_id]
           ),
         {:ok, coverage} <-
           read_rows(
             conn,
             "SELECT language, unit_name, symbol_name, symbol_arity, symbol_kind, covered_lines, relevant_lines FROM coverage WHERE run_id = ? ORDER BY language, unit_name, symbol_name, symbol_arity, symbol_kind",
             [run_id]
           ),
         {:ok, issues} <-
           read_rows(
             conn,
             "SELECT language, check_name, severity, module, file, line, message FROM issues WHERE run_id = ? ORDER BY language, file, line, check_name, severity, module, message",
             [run_id]
           ),
         {:ok, unresolved} <-
           read_rows(
             conn,
             "SELECT language, phase, file, line, ref, reason FROM unresolved WHERE run_id = ? ORDER BY language, phase, ref, file, line",
             [run_id]
           ),
         {:ok, flags} <- unit_flags(conn, run_id),
         {:ok, history} <- read_history(conn, run_id) do
      {:ok,
       %{
         "languages" => Enum.map(languages, fn [language] -> language end),
         "units" => Enum.map(units, &analysis_unit(&1, flags)),
         "symbols" => Enum.map(symbols, &analysis_symbol/1),
         "edges" => Enum.map(edges, &analysis_edge/1),
         "edge_kinds" => Enum.map(edge_kinds, &analysis_edge_kind/1),
         "groups" => Enum.map(groups, &analysis_group/1),
         "group_edges" => Enum.map(group_edges, &analysis_group_edge/1),
         "phases" => Enum.map(phases, &analysis_phase/1),
         "coverage" => Enum.map(coverage, &analysis_coverage/1),
         "issues" => Enum.map(issues, &analysis_issue/1),
         "unresolved" => Enum.map(unresolved, &analysis_unresolved/1),
         "history" => history
       }}
    end
  end

  defp analysis_unit([language, name, kind, group_name, file, line, loc, documented], flags) do
    %{
      "language" => language,
      "name" => name,
      "kind" => kind,
      "group" => group_name,
      "file" => file,
      "line" => line,
      "loc" => loc,
      "documented" => documented == 1,
      "flags" => Map.get(flags, {language, name}, [])
    }
  end

  defp analysis_symbol([
         language,
         unit_name,
         name,
         arity,
         kind,
         public,
         file,
         line_start,
         line_end,
         loc,
         complexity,
         documented,
         specced
       ]) do
    %{
      "language" => language,
      "unit" => unit_name,
      "name" => name,
      "arity" => arity,
      "kind" => kind,
      "public" => public == 1,
      "file" => file,
      "line_start" => line_start,
      "line_end" => line_end,
      "loc" => loc,
      "complexity" => complexity,
      "documented" => documented == 1,
      "specced" => specced_value(specced)
    }
  end

  defp specced_value(1), do: true
  defp specced_value(0), do: false
  defp specced_value(nil), do: nil

  defp analysis_edge([
         language,
         kind,
         from_unit,
         from_name,
         from_arity,
         to_unit,
         to_name,
         to_arity,
         file,
         line
       ]) do
    %{
      "language" => language,
      "kind" => kind,
      "from_unit" => from_unit,
      "from_symbol" => symbol_part(from_name, from_arity),
      "to_unit" => to_unit,
      "to_symbol" => symbol_part(to_name, to_arity),
      "file" => file,
      "line" => line
    }
  end

  defp symbol_part(nil, _arity), do: nil
  defp symbol_part(name, arity), do: %{"name" => name, "arity" => arity}

  defp analysis_group([language, name, kind, path, external]) do
    %{
      "language" => language,
      "name" => name,
      "kind" => kind,
      "path" => path,
      "external" => external == 1
    }
  end

  defp analysis_group_edge([language, from_group, to_group, kind]) do
    %{
      "language" => language,
      "from" => from_group,
      "to" => to_group,
      "kind" => kind
    }
  end

  defp analysis_edge_kind([language, name, compile_time, meaning, dependency]) do
    %{
      "language" => language,
      "name" => name,
      "compile_time" => compile_time == 1,
      "meaning" => meaning,
      "dependency" => dependency == 1
    }
  end

  defp analysis_phase([language, name, status]) do
    %{"language" => language, "name" => name, "status" => status}
  end

  defp analysis_coverage([
         language,
         unit_name,
         symbol_name,
         symbol_arity,
         symbol_kind,
         covered_lines,
         relevant_lines
       ]) do
    %{
      "language" => language,
      "unit" => unit_name,
      "symbol" => coverage_symbol_part(symbol_name, symbol_arity, symbol_kind),
      "covered_lines" => covered_lines,
      "relevant_lines" => relevant_lines
    }
  end

  defp coverage_symbol_part("", _arity, _kind), do: nil

  defp coverage_symbol_part(name, arity, kind) do
    %{"name" => name, "arity" => arity, "kind" => kind}
  end

  defp analysis_issue([language, check_name, severity, module, file, line, message]) do
    %{
      "language" => language,
      "check" => check_name,
      "severity" => severity,
      "module" => if(module == "", do: nil, else: module),
      "file" => file,
      "line" => line,
      "message" => message
    }
  end

  defp analysis_unresolved([language, phase, file, line, ref, reason]) do
    %{
      "language" => language,
      "phase" => phase,
      "file" => file,
      "line" => line,
      "ref" => ref,
      "reason" => reason
    }
  end

  defp read_history(conn, run_id) do
    with {:ok, rows} <-
           read_rows(conn, "SELECT status, message, shallow FROM history_runs WHERE run_id = ?", [
             run_id
           ]) do
      case rows do
        [] -> {:ok, nil}
        [[status, message, shallow]] -> history_value(conn, run_id, status, message, shallow)
      end
    end
  end

  defp history_value(conn, run_id, status, message, shallow) do
    commits_sql =
      "SELECT commit_hash, author_name, authored_on, subject, is_merge FROM history_commits WHERE run_id = ? ORDER BY authored_on, commit_hash"

    files_sql =
      "SELECT commit_hash, path FROM history_commit_files WHERE run_id = ? ORDER BY commit_hash, path"

    tracked_sql = "SELECT path FROM history_files WHERE run_id = ? ORDER BY path"

    with {:ok, commit_rows} <- read_rows(conn, commits_sql, [run_id]),
         {:ok, file_rows} <- read_rows(conn, files_sql, [run_id]),
         {:ok, tracked} <- read_rows(conn, tracked_sql, [run_id]) do
      by_commit =
        Enum.reduce(file_rows, %{}, fn [hash, path], acc ->
          Map.update(acc, hash, [path], &(&1 ++ [path]))
        end)

      commits =
        Enum.map(commit_rows, fn [hash, author, date, subject, merge] ->
          %{
            "hash" => hash,
            "author" => author,
            "date" => date,
            "subject" => subject,
            "merge" => merge == 1,
            "files" => Map.get(by_commit, hash, [])
          }
        end)

      {:ok,
       %{
         "status" => status,
         "message" => message,
         "shallow" => shallow == 1,
         "commits" => commits,
         "files" => Enum.map(tracked, &hd/1)
       }}
    end
  end

  defp read_rows(conn, sql, params) do
    case query(conn, sql, params) do
      {:ok, rows} -> {:ok, rows}
      {:error, reason} -> {:error, ss4(reason)}
    end
  end

  defp query(conn, sql, params) do
    with {:ok, stmt} <- Exqlite.Sqlite3.prepare(conn, sql),
         :ok <- SQLite.bind(stmt, params),
         {:ok, rows} <- Exqlite.Sqlite3.fetch_all(conn, stmt) do
      Exqlite.Sqlite3.release(conn, stmt)
      {:ok, Enum.map(rows, fn row -> Enum.map(row, &clean/1) end)}
    end
  end

  defp clean(value) when is_binary(value), do: String.replace_invalid(value)
  defp clean(value), do: value

  defp ss1(path), do: "No runs in the store at #{path}. Run gamio collect first."
  defp ss2(path, id), do: "The store at #{path} has no run #{id}. Run gamio runs to list them."
  defp ss4(reason), do: "The query failed: #{reason_text(reason)}."

  defp reason_text(reason) when is_binary(reason), do: String.replace_invalid(reason)
  defp reason_text(reason), do: inspect(reason)

  @scoped_tables ~w(run_sources phase_results phase_counts source_toolchains edge_kinds groups group_edges units unit_attributes symbols edges unresolved coverage issues history_runs history_commits history_commit_files history_files)

  @doc """
  Runs one read-only statement against one run and returns one page of rows
  keyed by column name, the total row count and whether rows remain.

  Unqualified table names see only `run_id`; `main.<table>` sees every run.
  """
  @spec query(String.t(), pos_integer(), String.t(), [term()], pos_integer(), non_neg_integer()) ::
          {:ok, map()} | {:error, String.t()}
  def query(db_path, run_id, sql, params, limit, offset) when is_integer(run_id) do
    with {:ok, conn} <- SQLite.open_readonly(db_path) do
      result = run_query(conn, %{run_id: run_id, sql: sql, params: params}, limit, offset)
      Exqlite.Sqlite3.close(conn)
      result
    end
  end

  defp run_query(conn, %{run_id: run_id, sql: sql, params: params}, limit, offset) do
    count_sql = "SELECT COUNT(*) FROM (" <> sql <> ")"
    page_sql = "SELECT * FROM (" <> sql <> ") LIMIT ? OFFSET ?"

    with :ok <- scope_views(conn, run_id),
         {:ok, columns} <- inspect_statement(conn, sql, length(params)),
         {:ok, [[total]]} <- read_rows(conn, count_sql, params),
         :ok <- reject_infinite(conn, page_sql, columns, params ++ [limit, offset]),
         {:ok, rows} <- read_rows(conn, page_sql, params ++ [limit, offset]) do
      {:ok,
       %{
         columns: columns,
         rows: Enum.map(rows, fn row -> columns |> Enum.zip(row) |> Map.new() end),
         total: total,
         truncated: offset + length(rows) < total
       }}
    end
  end

  # exqlite raises when it reads an infinite float, and JSON has no way to write
  # one, so SQLite looks for them in the page before the page is read.
  defp reject_infinite(conn, page_sql, columns, params) do
    names = Enum.map(1..length(columns)//1, &"c#{&1}")

    checks =
      Enum.map_join(names, ", ", &"(typeof(#{&1}) = 'real' AND #{&1} IN (9e999, -9e999))")

    sql =
      "WITH page(#{Enum.join(names, ", ")}) AS (#{page_sql}) " <>
        "SELECT 1 FROM page WHERE 1 IN (#{checks}) LIMIT 1"

    case read_rows(conn, sql, params) do
      {:ok, []} -> :ok
      {:ok, _found} -> {:error, ss11()}
      {:error, _message} = error -> error
    end
  end

  defp scope_views(conn, run_id) do
    views = [{"runs", "id"} | Enum.map(@scoped_tables, &{&1, "run_id"})]

    Enum.reduce_while(views, :ok, fn {table, column}, :ok ->
      sql =
        "CREATE TEMP VIEW #{table} AS SELECT * FROM main.#{table} WHERE #{column} = #{run_id}"

      case Exqlite.Sqlite3.execute(conn, sql) do
        :ok -> {:cont, :ok}
        {:error, reason} -> {:halt, {:error, ss4(reason)}}
      end
    end)
  end

  defp inspect_statement(conn, sql, given) do
    case Exqlite.Sqlite3.prepare(conn, sql) do
      {:ok, stmt} ->
        result = statement_columns(conn, stmt, given)
        Exqlite.Sqlite3.release(conn, stmt)
        result

      {:error, reason} ->
        {:error, ss4(reason)}
    end
  end

  defp statement_columns(conn, stmt, given) do
    expected = Exqlite.Sqlite3.bind_parameter_count(stmt)

    if expected == given do
      columns_of(conn, stmt)
    else
      {:error, ss3(expected, given)}
    end
  end

  defp columns_of(conn, stmt) do
    case Exqlite.Sqlite3.columns(conn, stmt) do
      {:ok, columns} -> unique_columns(Enum.map(columns, &clean/1))
      {:error, reason} -> {:error, ss4(reason)}
    end
  end

  defp unique_columns(columns) do
    case first_duplicate(columns) do
      nil -> {:ok, columns}
      name -> {:error, ss5(name)}
    end
  end

  defp first_duplicate(names) do
    names
    |> Enum.with_index()
    |> Enum.find_value(fn {name, index} -> if name in Enum.take(names, index), do: name end)
  end

  defp ss3(expected, given), do: "The query expects #{expected} parameter(s), got #{given}."
  defp ss11, do: "The query returns an infinite number, which JSON cannot hold."

  defp ss12,
    do: "The store holds an invalid unit attribute value. Run gamio collect to rebuild the store."

  defp ss5(name), do: "The query returns duplicate column name \"#{name}\"."

  @edge_cap 100

  @units_sql "SELECT language, name, kind, group_name, file, line, loc FROM units WHERE run_id = ? ORDER BY language, name"

  @doc """
  Returns everything known about one unit of the run: its facts and
  attributes, its symbols, its collapsed incoming and outgoing edges (at most
  100 each, with their totals), the unresolved references that name it and
  the unit summaries within `depth` hops in either direction.

  `language` chooses between units that share a name; `nil` accepts a name
  that only one language holds.
  """
  @spec module_info(String.t(), pos_integer(), String.t(), map()) ::
          {:ok, map()} | {:error, String.t()}
  def module_info(db_path, run_id, name, %{depth: depth, language: language}) do
    with {:ok, conn} <- SQLite.open_readonly(db_path) do
      result = read_module(conn, run_id, name, depth, language)
      Exqlite.Sqlite3.close(conn)
      result
    end
  end

  defp read_module(conn, run_id, name, depth, language) do
    edges_sql =
      "SELECT language, kind, from_unit, to_unit, file, line FROM edges WHERE run_id = ? AND language = ? ORDER BY from_unit, to_unit, kind, file, line"

    with {:ok, lang} <- find_unit(conn, run_id, name, language),
         {:ok, unit} <- unit_facts(conn, run_id, lang, name),
         {:ok, symbols} <- unit_symbols(conn, run_id, lang, name),
         {:ok, rows} <- edge_rows(conn, edges_sql, [run_id, lang]),
         {:ok, unresolved} <- unit_unresolved(conn, run_id, lang, name),
         {:ok, units} <- unit_summaries(conn, run_id),
         {:ok, coverage} <- unit_coverage(conn, run_id, lang, name),
         {:ok, issues} <- unit_issues(conn, run_id, name, unit["file"]) do
      keys = [{lang, name}] |> reach(rows, "both", depth) |> MapSet.delete({lang, name})

      {:ok,
       Map.merge(edge_lists(rows, name), %{
         "unit" => unit,
         "coverage" => coverage,
         "issues" => issues,
         "symbols" => symbols,
         "unresolved" => unresolved,
         "neighbors" => keep_units(units, keys)
       })}
    end
  end

  defp unit_coverage(conn, run_id, language, name) do
    sql =
      "SELECT symbol_name, symbol_arity, symbol_kind, covered_lines, relevant_lines FROM coverage WHERE run_id = ? AND language = ? AND unit_name = ? ORDER BY symbol_name, symbol_arity, symbol_kind"

    with {:ok, rows} <- read_rows(conn, sql, [run_id, language, name]) do
      {:ok, coverage_map(rows)}
    end
  end

  defp coverage_map([]), do: nil

  defp coverage_map(rows) do
    {module_rows, symbol_rows} =
      Enum.split_with(rows, fn [symbol | _rest] -> symbol == "" end)

    {covered, relevant} =
      case module_rows do
        [[_symbol, _arity, _kind, covered, relevant]] -> {covered, relevant}
        [] -> {0, 0}
      end

    %{
      "covered_lines" => covered,
      "relevant_lines" => relevant,
      "symbols" => Enum.map(symbol_rows, &coverage_symbol/1)
    }
  end

  defp coverage_symbol([name, arity, kind, covered, relevant]) do
    %{
      "name" => name,
      "arity" => arity,
      "kind" => kind,
      "covered_lines" => covered,
      "relevant_lines" => relevant
    }
  end

  defp unit_issues(conn, run_id, name, file) do
    sql =
      "SELECT language, check_name, severity, module, file, line, message FROM issues WHERE run_id = ? AND (module = ? OR file = ?) ORDER BY file, line, check_name, severity, module, message"

    with {:ok, rows} <- read_rows(conn, sql, [run_id, name, file || ""]) do
      {:ok, Enum.map(rows, &issue_map/1)}
    end
  end

  defp issue_map([language, check, severity, module, file, line, message]) do
    %{
      "language" => language,
      "check" => check,
      "severity" => severity,
      "module" => if(module == "", do: nil, else: module),
      "file" => file,
      "line" => line,
      "message" => message
    }
  end

  defp edge_lists(rows, name) do
    outgoing = rows |> Enum.filter(&(&1["from_unit"] == name)) |> collapse_edges()
    incoming = rows |> Enum.filter(&(&1["to_unit"] == name)) |> collapse_edges()

    %{
      "outgoing" => Enum.take(outgoing, @edge_cap),
      "outgoing_total" => length(outgoing),
      "incoming" => Enum.take(incoming, @edge_cap),
      "incoming_total" => length(incoming)
    }
  end

  defp find_unit(conn, run_id, name, language) do
    {sql, params} =
      with_language(
        "SELECT language FROM units WHERE run_id = ? AND name = ?",
        [run_id, name],
        language
      )

    case read_rows(conn, sql <> " ORDER BY language", params) do
      {:ok, [[found]]} -> {:ok, found}
      {:ok, []} -> {:error, no_unit(run_id, name, language)}
      {:ok, rows} -> {:error, ss7(run_id, name, Enum.map(rows, &hd/1))}
      {:error, _message} = error -> error
    end
  end

  defp with_language(sql, params, nil), do: {sql, params}

  defp with_language(sql, params, language),
    do: {sql <> " AND language = ?", params ++ [language]}

  defp unit_facts(conn, run_id, language, name) do
    unit_sql =
      "SELECT kind, group_name, file, line, loc, documented FROM units WHERE run_id = ? AND language = ? AND name = ?"

    attribute_sql =
      "SELECT key, position, value_type, value FROM unit_attributes WHERE run_id = ? AND language = ? AND unit_name = ? ORDER BY key, position"

    params = [run_id, language, name]

    with {:ok, [[kind, group, file, line, loc, documented]]} <- read_rows(conn, unit_sql, params),
         {:ok, rows} <- read_rows(conn, attribute_sql, params),
         {:ok, attributes} <- decode_attributes(rows) do
      {:ok,
       %{
         "language" => language,
         "name" => name,
         "kind" => kind,
         "group" => group,
         "file" => file,
         "line" => line,
         "loc" => loc,
         "documented" => documented == 1,
         "attributes" => attributes
       }}
    end
  end

  defp decode_attributes(rows) do
    rows
    |> Enum.chunk_by(fn [key | _rest] -> key end)
    |> Enum.reduce_while({:ok, %{}}, fn [[key | _rest] | _more] = group, {:ok, acc} ->
      case attribute_value(group) do
        {:ok, value} -> {:cont, {:ok, Map.put(acc, key, value)}}
        {:error, message} -> {:halt, {:error, message}}
      end
    end)
  end

  defp attribute_value([[_key, _position, type, value]]), do: decode_value(type, value)

  defp attribute_value(group) do
    group
    |> Enum.reduce_while({:ok, []}, fn [_key, _position, type, value], {:ok, acc} ->
      case decode_value(type, value) do
        {:ok, decoded} -> {:cont, {:ok, [decoded | acc]}}
        {:error, _message} = error -> {:halt, error}
      end
    end)
    |> case do
      {:ok, values} -> {:ok, Enum.reverse(values)}
      {:error, _message} = error -> error
    end
  end

  defp decode_value("string", value), do: {:ok, value}

  defp decode_value("integer", value) do
    case Integer.parse(value) do
      {integer, ""} -> {:ok, integer}
      _other -> {:error, ss12()}
    end
  end

  defp decode_value("boolean", value), do: {:ok, value == "true"}
  defp decode_value("null", _value), do: {:ok, nil}

  defp decode_value("json", value) do
    case Jason.decode(value) do
      {:ok, decoded} -> {:ok, decoded}
      {:error, _reason} -> {:error, ss12()}
    end
  end

  defp decode_value(_type, _value), do: {:error, ss12()}

  defp unit_symbols(conn, run_id, language, name) do
    sql =
      "SELECT name, arity, kind, public, file, line_start, line_end, loc, complexity, documented, specced FROM symbols WHERE run_id = ? AND language = ? AND unit_name = ? ORDER BY name, arity, kind"

    with {:ok, rows} <- read_rows(conn, sql, [run_id, language, name]) do
      {:ok, Enum.map(rows, &symbol_map(language, &1))}
    end
  end

  defp symbol_map(language, [
         name,
         arity,
         kind,
         public,
         file,
         first,
         last,
         loc,
         complexity,
         documented,
         specced
       ]) do
    %{
      "language" => language,
      "name" => name,
      "arity" => arity,
      "kind" => kind,
      "public" => public == 1,
      "file" => file,
      "line_start" => first,
      "line_end" => last,
      "loc" => loc,
      "complexity" => complexity,
      "documented" => documented == 1,
      "specced" => flag(specced)
    }
  end

  defp flag(nil), do: nil
  defp flag(value), do: value == 1

  defp unit_unresolved(conn, run_id, language, name) do
    sql =
      "SELECT language, phase, ref, reason, file, line FROM unresolved WHERE run_id = ? AND language = ? ORDER BY phase, ref, file, line"

    with {:ok, rows} <- read_rows(conn, sql, [run_id, language]) do
      matching =
        for [lang, phase, ref, reason, file, line] <- rows,
            ref == name or String.starts_with?(ref, name <> "."),
            do: %{
              "language" => lang,
              "phase" => phase,
              "ref" => ref,
              "reason" => reason,
              "file" => file,
              "line" => line
            }

      {:ok, matching}
    end
  end

  defp edge_rows(conn, sql, params) do
    with {:ok, rows} <- read_rows(conn, sql, params) do
      {:ok,
       Enum.map(rows, fn [language, kind, from, to, file, line] ->
         %{
           "language" => language,
           "kind" => kind,
           "from_unit" => from,
           "to_unit" => to,
           "file" => file,
           "line" => line
         }
       end)}
    end
  end

  defp collapse_edges(rows) do
    rows
    |> Enum.group_by(&{&1["language"], &1["from_unit"], &1["to_unit"], &1["kind"]})
    |> Enum.map(fn {{language, from, to, kind}, refs} ->
      first = Enum.min_by(refs, &{&1["file"], &1["line"] || 0})

      %{
        "language" => language,
        "kind" => kind,
        "from_unit" => from,
        "to_unit" => to,
        "count" => length(refs),
        "file" => first["file"],
        "line" => first["line"]
      }
    end)
    |> Enum.sort_by(&{&1["language"], &1["from_unit"], &1["to_unit"], &1["kind"]})
  end

  defp reach(seeds, edges, direction, depth) do
    steps = Enum.flat_map(edges, &steps(&1, direction))
    seed_set = MapSet.new(seeds)
    grow(seed_set, seed_set, steps, depth)
  end

  defp steps(edge, direction) do
    from = {edge["language"], edge["from_unit"]}
    to = {edge["language"], edge["to_unit"]}

    case direction do
      "out" -> [{from, to}]
      "in" -> [{to, from}]
      "both" -> [{from, to}, {to, from}]
    end
  end

  defp grow(visited, _frontier, _steps, 0), do: visited

  defp grow(visited, frontier, steps, depth) do
    found =
      for {source, target} <- steps,
          MapSet.member?(frontier, source),
          not MapSet.member?(visited, target),
          into: MapSet.new(),
          do: target

    if MapSet.size(found) == 0 do
      visited
    else
      grow(MapSet.union(visited, found), found, steps, depth - 1)
    end
  end

  defp unit_summaries(conn, run_id) do
    with {:ok, rows} <- read_rows(conn, @units_sql, [run_id]) do
      {:ok,
       Enum.map(rows, fn [language, name, kind, group, file, line, loc] ->
         %{
           "language" => language,
           "name" => name,
           "kind" => kind,
           "group" => group,
           "file" => file,
           "line" => line,
           "loc" => loc
         }
       end)}
    end
  end

  defp keep_units(units, keys) do
    Enum.filter(units, &MapSet.member?(keys, {&1["language"], &1["name"]}))
  end

  defp no_unit(run_id, name, nil), do: ~s{Run #{run_id} has no unit named "#{name}".}

  defp no_unit(run_id, name, language),
    do: ~s{Run #{run_id} has no unit named "#{name}" in language "#{language}".}

  defp ss7(run_id, name, languages) do
    ~s{Run #{run_id} has units named "#{name}" in several languages: } <>
      Enum.join(languages, ", ") <> ". Pass --language to choose one."
  end

  @doc """
  Reads part of the run's dependency graph: unit summaries as nodes and
  collapsed edges (one per language, from, to and kind, with `count` and the
  first reference's `file` and `line`) whose two ends are both nodes.

  `edge_kinds` is a list of names, `nil` for every kind or `:dependency` for
  the kinds that are code dependencies. At most `limit` edges are returned in
  (language, from, to, kind) order, or all of them when it is `nil`; `total`
  counts them all and `truncated` says whether some were left out.
  """
  @spec graph(String.t(), pos_integer(), map()) :: {:ok, map()} | {:error, String.t()}
  def graph(db_path, run_id, opts) do
    with {:ok, conn} <- SQLite.open_readonly(db_path) do
      result = read_graph(conn, run_id, opts)
      Exqlite.Sqlite3.close(conn)
      result
    end
  end

  defp read_graph(conn, run_id, opts) do
    with {:ok, kinds} <- allowed_kinds(conn, run_id, opts.edge_kinds),
         {:ok, units} <- unit_summaries(conn, run_id),
         {:ok, rows} <- kind_edges(conn, run_id, kinds),
         {:ok, keys} <- node_keys(conn, run_id, opts, units, rows),
         {:ok, keys} <- without_tests(conn, run_id, opts, keys) do
      edges = rows |> Enum.filter(&both_in?(&1, keys)) |> collapse_edges()
      limit = opts.limit || length(edges)

      {:ok,
       %{
         "nodes" => keep_units(units, keys),
         "edges" => Enum.take(edges, limit),
         "total" => length(edges),
         "truncated" => length(edges) > limit
       }}
    end
  end

  # A unit that the caller named stays, whether it is a test or not.
  defp without_tests(_conn, _run_id, %{include_tests: true}, keys), do: {:ok, keys}

  defp without_tests(_conn, _run_id, %{scope: {kind, _name}}, keys) when kind in [:unit, :units],
    do: {:ok, keys}

  defp without_tests(conn, run_id, _opts, keys) do
    with {:ok, flags} <- unit_flags(conn, run_id) do
      {:ok, MapSet.reject(keys, &("test" in Map.get(flags, &1, [])))}
    end
  end

  # The names of the attributes that are true, by unit.
  defp unit_flags(conn, run_id) do
    sql =
      "SELECT language, unit_name, key FROM unit_attributes WHERE run_id = ? AND value_type = 'boolean' AND value = 'true' ORDER BY language, unit_name, key"

    with {:ok, rows} <- read_rows(conn, sql, [run_id]) do
      {:ok, Enum.group_by(rows, fn [language, name, _key] -> {language, name} end, &List.last/1)}
    end
  end

  defp both_in?(edge, keys) do
    MapSet.member?(keys, {edge["language"], edge["from_unit"]}) and
      MapSet.member?(keys, {edge["language"], edge["to_unit"]})
  end

  defp allowed_kinds(conn, run_id, :dependency) do
    sql =
      "SELECT DISTINCT name FROM edge_kinds WHERE run_id = ? AND dependency = 1 ORDER BY name"

    with {:ok, rows} <- read_rows(conn, sql, [run_id]), do: {:ok, Enum.map(rows, &hd/1)}
  end

  defp allowed_kinds(conn, run_id, requested) do
    sql = "SELECT DISTINCT name FROM edge_kinds WHERE run_id = ? ORDER BY name"

    with {:ok, rows} <- read_rows(conn, sql, [run_id]) do
      check_kinds(run_id, Enum.map(rows, &hd/1), requested)
    end
  end

  defp check_kinds(_run_id, declared, nil), do: {:ok, declared}

  defp check_kinds(run_id, declared, requested) do
    case Enum.find(requested, &(&1 not in declared)) do
      nil -> {:ok, requested}
      unknown when declared == [] -> {:error, ss10(unknown, run_id)}
      unknown -> {:error, ss9(unknown, run_id, declared)}
    end
  end

  defp kind_edges(_conn, _run_id, []), do: {:ok, []}

  defp kind_edges(conn, run_id, kinds) do
    marks = Enum.map_join(kinds, ", ", fn _kind -> "?" end)

    sql =
      "SELECT language, kind, from_unit, to_unit, file, line FROM edges WHERE run_id = ? AND kind IN (" <>
        marks <> ") ORDER BY language, from_unit, to_unit, kind, file, line"

    edge_rows(conn, sql, [run_id | kinds])
  end

  defp node_keys(_conn, _run_id, %{scope: :all, language: nil}, units, _rows) do
    {:ok, MapSet.new(units, &{&1["language"], &1["name"]})}
  end

  defp node_keys(_conn, _run_id, %{scope: :all, language: language}, units, _rows) do
    keys =
      for unit <- units,
          unit["language"] == language,
          into: MapSet.new(),
          do: {language, unit["name"]}

    {:ok, keys}
  end

  defp node_keys(conn, run_id, %{scope: {:unit, name}} = opts, _units, rows) do
    with {:ok, language} <- find_unit(conn, run_id, name, opts.language) do
      {:ok, reach([{language, name}], rows, opts.direction, opts.depth)}
    end
  end

  defp node_keys(conn, run_id, %{scope: {:units, names}} = opts, _units, rows) do
    seeds =
      Enum.reduce_while(names, {:ok, []}, fn name, {:ok, seeds} ->
        case find_unit(conn, run_id, name, opts.language) do
          {:ok, language} -> {:cont, {:ok, [{language, name} | seeds]}}
          {:error, _message} = error -> {:halt, error}
        end
      end)

    with {:ok, seeds} <- seeds, do: {:ok, reach(seeds, rows, opts.direction, opts.depth)}
  end

  defp node_keys(_conn, run_id, %{scope: {:namespace, name}} = opts, units, rows) do
    seeds =
      for unit <- units,
          Gamio.Selection.in_scope?(unit["name"], name),
          opts.language in [nil, unit["language"]],
          do: {unit["language"], unit["name"]}

    if seeds == [],
      do: {:error, ~s{Run #{run_id} has no unit under the namespace "#{name}".}},
      else: {:ok, reach(seeds, rows, opts.direction, opts.depth)}
  end

  defp node_keys(conn, run_id, %{scope: {:group, name}} = opts, _units, rows) do
    with {:ok, seeds} <- group_seeds(conn, run_id, name, opts.language) do
      {:ok, reach(seeds, rows, opts.direction, opts.depth)}
    end
  end

  defp group_seeds(conn, run_id, name, language) do
    {group_sql, group_params} =
      with_language(
        "SELECT language FROM groups WHERE run_id = ? AND name = ?",
        [run_id, name],
        language
      )

    {unit_sql, unit_params} =
      with_language(
        "SELECT language, name FROM units WHERE run_id = ? AND group_name = ?",
        [run_id, name],
        language
      )

    case read_rows(conn, group_sql, group_params) do
      {:ok, []} -> {:error, no_group(run_id, name, language)}
      {:ok, _groups} -> unit_keys(conn, unit_sql, unit_params)
      {:error, _message} = error -> error
    end
  end

  defp unit_keys(conn, sql, params) do
    with {:ok, rows} <- read_rows(conn, sql, params) do
      {:ok, Enum.map(rows, fn [language, name] -> {language, name} end)}
    end
  end

  defp no_group(run_id, name, nil), do: ~s{Run #{run_id} has no group named "#{name}".}

  defp no_group(run_id, name, language),
    do: ~s{Run #{run_id} has no group named "#{name}" in language "#{language}".}

  defp ss9(kind, run_id, declared) do
    ~s{Unknown edge kind "#{kind}" for run #{run_id}. Valid edge kinds: } <>
      Enum.join(declared, ", ") <> "."
  end

  defp ss10(kind, run_id),
    do: ~s{Unknown edge kind "#{kind}" for run #{run_id}. The run declares no edge kinds.}
end
