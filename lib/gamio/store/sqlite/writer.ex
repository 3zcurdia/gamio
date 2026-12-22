defmodule Gamio.Store.SQLite.Writer do
  @moduledoc """
  Writes one run of parsed facts files in one transaction, with prepared
  statements and the attribute encoding.
  """

  alias Gamio.Store.SQLite

  @doc """
  Stores every file of one run in a single transaction and returns its id.

  Any failing insert rolls the transaction back, so a failed write leaves the
  store unchanged. The connection is closed on every path, and closing rolls
  back a transaction that is still open.
  """
  @spec write_run(String.t(), Gamio.Ports.FactStore.run_attrs(), [Gamio.Facts.file()]) ::
          {:ok, %{run_id: pos_integer()}} | {:error, String.t()}
  def write_run(db_path, attrs, files) do
    with {:ok, conn} <- SQLite.open_write(db_path) do
      finish(conn, in_transaction(conn, attrs, files))
    end
  end

  defp in_transaction(conn, attrs, files) do
    with :ok <- Exqlite.Sqlite3.execute(conn, "BEGIN IMMEDIATE"),
         {:ok, run_id} <- insert_run(conn, attrs),
         :ok <- insert_files(conn, run_id, files),
         :ok <- insert_history(conn, run_id, attrs),
         :ok <- Exqlite.Sqlite3.execute(conn, "COMMIT") do
      {:ok, %{run_id: run_id}}
    end
  end

  defp insert_history(_conn, _run_id, attrs) when not is_map_key(attrs, :history), do: :ok
  defp insert_history(_conn, _run_id, %{history: nil}), do: :ok

  defp insert_history(conn, run_id, attrs) do
    history = attrs.history

    runs_sql =
      "INSERT INTO history_runs (run_id, status, message, shallow, commit_count, file_count) VALUES (?, ?, ?, ?, ?, ?)"

    runs_row = [
      run_id,
      history["status"],
      history["message"],
      bool(history["shallow"]),
      length(history["commits"]),
      length(history["files"])
    ]

    with :ok <- insert_rows(conn, runs_sql, [runs_row]),
         :ok <- insert_history_commits(conn, run_id, history["commits"]) do
      files_sql = "INSERT INTO history_files (run_id, path) VALUES (?, ?)"

      file_rows =
        history["files"]
        |> Enum.uniq()
        |> Enum.sort()
        |> Enum.map(&[run_id, &1])

      insert_rows(conn, files_sql, file_rows)
    end
  end

  defp insert_history_commits(conn, run_id, commits) do
    commits_sql =
      "INSERT INTO history_commits (run_id, commit_hash, author_name, authored_on, subject, is_merge) VALUES (?, ?, ?, ?, ?, ?)"

    files_sql = "INSERT INTO history_commit_files (run_id, commit_hash, path) VALUES (?, ?, ?)"

    sorted = Enum.sort_by(commits, &{&1["date"], &1["hash"]})

    commit_rows =
      Enum.map(sorted, fn commit ->
        [
          run_id,
          commit["hash"],
          commit["author"],
          commit["date"],
          commit["subject"],
          bool(commit["merge"])
        ]
      end)

    file_rows =
      Enum.flat_map(sorted, fn commit ->
        commit["files"]
        |> Enum.uniq()
        |> Enum.sort()
        |> Enum.map(&[run_id, commit["hash"], &1])
      end)

    with :ok <- insert_rows(conn, commits_sql, commit_rows) do
      insert_rows(conn, files_sql, file_rows)
    end
  end

  defp finish(conn, {:ok, value}) do
    Exqlite.Sqlite3.close(conn)
    {:ok, value}
  end

  defp finish(conn, {:error, reason}) do
    Exqlite.Sqlite3.execute(conn, "ROLLBACK")
    Exqlite.Sqlite3.close(conn)
    {:error, s5(reason)}
  end

  defp insert_run(conn, attrs) do
    sql = "INSERT INTO runs (root, git_sha, started_at, finished_at) VALUES (?, ?, ?, ?)"
    values = [attrs.root, attrs.git_sha, attrs.started_at, attrs.finished_at]

    with :ok <- insert_rows(conn, sql, [values]) do
      Exqlite.Sqlite3.last_insert_rowid(conn)
    end
  end

  defp insert_files(conn, run_id, files) do
    with :ok <- insert_run_sources(conn, run_id, files),
         :ok <- insert_toolchains(conn, run_id, files),
         :ok <- insert_phase_results(conn, run_id, files),
         :ok <- insert_phase_counts(conn, run_id, files),
         :ok <- insert_edge_kinds(conn, run_id, files),
         :ok <- insert_groups(conn, run_id, files),
         :ok <- insert_group_edges(conn, run_id, files),
         :ok <- insert_units(conn, run_id, files),
         :ok <- insert_unit_attributes(conn, run_id, files),
         :ok <- insert_symbols(conn, run_id, files),
         :ok <- insert_edges(conn, run_id, files),
         :ok <- insert_unresolved(conn, run_id, files),
         :ok <- insert_coverage(conn, run_id, files) do
      insert_issues(conn, run_id, files)
    end
  end

  defp insert_run_sources(conn, run_id, files) do
    sql =
      "INSERT INTO run_sources (run_id, language, extractor, extractor_version, source_root, created_at) VALUES (?, ?, ?, ?, ?, ?)"

    insert_batch(conn, sql, &source_rows(&1, run_id), files)
  end

  defp source_rows(file, run_id) do
    header = file.header

    [
      [
        run_id,
        header.language,
        header.extractor,
        header.extractor_version,
        header.root,
        header.created_at
      ]
    ]
  end

  defp insert_toolchains(conn, run_id, files) do
    sql = "INSERT INTO source_toolchains (run_id, language, tool, version) VALUES (?, ?, ?, ?)"
    insert_batch(conn, sql, &toolchain_rows(&1, run_id), files)
  end

  defp toolchain_rows(file, run_id) do
    language = file.header.language

    for {tool, version} <- Enum.sort(file.header.toolchain) do
      [run_id, language, tool, version]
    end
  end

  defp insert_phase_results(conn, run_id, files) do
    sql =
      "INSERT INTO phase_results (run_id, language, name, position, status, message) VALUES (?, ?, ?, ?, ?, ?)"

    insert_batch(conn, sql, &phase_result_rows(&1, run_id), files)
  end

  defp phase_result_rows(file, run_id) do
    language = file.header.language

    file.phases
    |> Enum.with_index()
    |> Enum.map(fn {phase, position} ->
      [run_id, language, phase.name, position, phase.status, phase.message]
    end)
  end

  defp insert_phase_counts(conn, run_id, files) do
    sql =
      "INSERT INTO phase_counts (run_id, language, phase_name, record_type, count) VALUES (?, ?, ?, ?, ?)"

    insert_batch(conn, sql, &phase_count_rows(&1, run_id), files)
  end

  defp phase_count_rows(file, run_id) do
    language = file.header.language

    Enum.flat_map(file.phases, fn phase ->
      for {record_type, count} <- Enum.sort(phase.counts) do
        [run_id, language, phase.name, record_type, count]
      end
    end)
  end

  defp insert_edge_kinds(conn, run_id, files) do
    sql =
      "INSERT INTO edge_kinds (run_id, language, name, compile_time, meaning, dependency) VALUES (?, ?, ?, ?, ?, ?)"

    insert_batch(conn, sql, &edge_kind_rows(&1, run_id), files)
  end

  defp edge_kind_rows(file, run_id) do
    language = file.header.language

    Enum.map(file.edge_kinds, fn kind ->
      [run_id, language, kind.name, bool(kind.compile_time), kind.meaning, bool(kind.dependency)]
    end)
  end

  defp insert_groups(conn, run_id, files) do
    sql =
      "INSERT INTO groups (run_id, language, name, kind, path, external) VALUES (?, ?, ?, ?, ?, ?)"

    insert_batch(conn, sql, &group_rows(&1, run_id), files)
  end

  defp group_rows(file, run_id) do
    language = file.header.language

    Enum.map(file.groups, fn group ->
      [run_id, language, group.name, group.kind, group.path, bool(group.external)]
    end)
  end

  defp insert_group_edges(conn, run_id, files) do
    sql =
      "INSERT INTO group_edges (run_id, language, from_group, to_group, kind) VALUES (?, ?, ?, ?, ?)"

    insert_batch(conn, sql, &group_edge_rows(&1, run_id), files)
  end

  defp group_edge_rows(file, run_id) do
    language = file.header.language

    Enum.map(file.group_edges, fn edge ->
      [run_id, language, edge.from, edge.to, edge.kind]
    end)
  end

  defp insert_units(conn, run_id, files) do
    sql =
      "INSERT INTO units (run_id, language, name, kind, group_name, file, line, loc, documented) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)"

    insert_batch(conn, sql, &unit_rows(&1, run_id), files)
  end

  defp unit_rows(file, run_id) do
    language = file.header.language

    Enum.map(file.units, fn unit ->
      [
        run_id,
        language,
        unit.name,
        unit.kind,
        unit.group,
        unit.file,
        unit.line,
        unit.loc,
        bool(unit.documented)
      ]
    end)
  end

  defp insert_unit_attributes(conn, run_id, files) do
    sql =
      "INSERT INTO unit_attributes (run_id, language, unit_name, key, position, value_type, value) VALUES (?, ?, ?, ?, ?, ?, ?)"

    insert_batch(conn, sql, &attribute_rows(&1, run_id), files)
  end

  defp attribute_rows(file, run_id) do
    language = file.header.language
    Enum.flat_map(file.units, &unit_attribute_rows(&1, run_id, language))
  end

  defp unit_attribute_rows(unit, run_id, language) do
    Enum.flat_map(Enum.sort(unit.attributes), fn {key, value} ->
      Enum.map(encode_attribute(value), fn {position, type, text} ->
        [run_id, language, unit.name, key, position, type, text]
      end)
    end)
  end

  defp encode_attribute(value) when is_binary(value), do: [{0, "string", value}]

  defp encode_attribute(value) when is_integer(value),
    do: [{0, "integer", Integer.to_string(value)}]

  defp encode_attribute(value) when is_boolean(value), do: [{0, "boolean", to_string(value)}]
  defp encode_attribute(nil), do: [{0, "null", nil}]
  defp encode_attribute([]), do: [{0, "json", "[]"}]
  defp encode_attribute([_item] = list), do: json_row(list)

  defp encode_attribute(list) when is_list(list) do
    if Enum.all?(list, &scalar?/1) do
      list
      |> Enum.with_index()
      |> Enum.map(fn {item, position} ->
        [{_start, type, text}] = encode_attribute(item)
        {position, type, text}
      end)
    else
      json_row(list)
    end
  end

  defp encode_attribute(value), do: json_row(value)

  defp scalar?(value),
    do: is_binary(value) or is_integer(value) or is_boolean(value) or is_nil(value)

  defp json_row(value) do
    [{0, "json", Jason.encode!(sorted(value))}]
  end

  defp sorted(value) when is_map(value) do
    value
    |> Enum.sort_by(fn {key, _item} -> key end)
    |> Enum.map(fn {key, item} -> {key, sorted(item)} end)
    |> Jason.OrderedObject.new()
  end

  defp sorted(list) when is_list(list), do: Enum.map(list, &sorted/1)
  defp sorted(value), do: value

  defp insert_symbols(conn, run_id, files) do
    sql =
      "INSERT INTO symbols (run_id, language, unit_name, name, arity, kind, public, file, line_start, line_end, loc, complexity, documented, specced) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)"

    insert_batch(conn, sql, &symbol_rows(&1, run_id), files)
  end

  defp symbol_rows(file, run_id) do
    language = file.header.language

    Enum.map(file.symbols, fn symbol ->
      [
        run_id,
        language,
        symbol.unit,
        symbol.name,
        symbol.arity,
        symbol.kind,
        bool(symbol.public),
        symbol.file,
        symbol.line_start,
        symbol.line_end,
        symbol.loc,
        symbol.complexity,
        bool(symbol.documented),
        bool_or_nil(symbol.specced)
      ]
    end)
  end

  defp insert_edges(conn, run_id, files) do
    sql =
      "INSERT INTO edges (run_id, language, kind, from_unit, from_symbol_name, from_symbol_arity, to_unit, to_symbol_name, to_symbol_arity, file, line) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)"

    insert_batch(conn, sql, &edge_rows(&1, run_id), files)
  end

  defp edge_rows(file, run_id) do
    language = file.header.language

    Enum.map(file.edges, fn edge ->
      {from_name, from_arity} = symbol_parts(edge.from_symbol)
      {to_name, to_arity} = symbol_parts(edge.to_symbol)

      [
        run_id,
        language,
        edge.kind,
        edge.from_unit,
        from_name,
        from_arity,
        edge.to_unit,
        to_name,
        to_arity,
        edge.file,
        edge.line
      ]
    end)
  end

  defp symbol_parts(nil), do: {nil, nil}
  defp symbol_parts(symbol), do: {symbol["name"], symbol["arity"]}

  defp insert_unresolved(conn, run_id, files) do
    sql =
      "INSERT INTO unresolved (run_id, language, phase, file, line, ref, reason) VALUES (?, ?, ?, ?, ?, ?, ?)"

    insert_batch(conn, sql, &unresolved_rows(&1, run_id), files)
  end

  defp unresolved_rows(file, run_id) do
    language = file.header.language

    Enum.map(file.unresolved, fn item ->
      [run_id, language, item.phase, item.file, item.line, item.ref, item.reason]
    end)
  end

  defp insert_coverage(conn, run_id, files) do
    sql =
      "INSERT INTO coverage (run_id, language, unit_name, symbol_name, symbol_arity, symbol_kind, covered_lines, relevant_lines) VALUES (?, ?, ?, ?, ?, ?, ?, ?)"

    insert_batch(conn, sql, &coverage_rows(&1, run_id), files)
  end

  defp coverage_rows(file, run_id) do
    language = file.header.language

    Enum.map(file.coverage, fn record ->
      {symbol_name, symbol_arity, symbol_kind} =
        case record.symbol do
          nil -> {"", -1, ""}
          symbol -> {symbol["name"], symbol["arity"], symbol["kind"]}
        end

      [
        run_id,
        language,
        record.unit,
        symbol_name,
        symbol_arity,
        symbol_kind,
        record.covered_lines,
        record.relevant_lines
      ]
    end)
  end

  defp insert_issues(conn, run_id, files) do
    sql =
      "INSERT INTO issues (run_id, language, check_name, severity, module, file, line, message) VALUES (?, ?, ?, ?, ?, ?, ?, ?)"

    insert_batch(conn, sql, &issue_rows(&1, run_id), files)
  end

  defp issue_rows(file, run_id) do
    language = file.header.language

    Enum.map(file.issues, fn record ->
      [
        run_id,
        language,
        record.check,
        record.severity,
        record.module || "",
        record.file,
        record.line,
        record.message
      ]
    end)
  end

  defp insert_batch(conn, sql, row_fun, files) do
    insert_rows(conn, sql, Enum.flat_map(files, row_fun))
  end

  defp insert_rows(conn, sql, rows) do
    with {:ok, stmt} <- Exqlite.Sqlite3.prepare(conn, sql) do
      result = bind_and_step(conn, stmt, rows)
      Exqlite.Sqlite3.release(conn, stmt)
      result
    end
  end

  defp bind_and_step(_conn, _stmt, []), do: :ok

  defp bind_and_step(conn, stmt, [values | rest]) do
    with :ok <- Exqlite.Sqlite3.bind(stmt, values),
         :ok <- step(conn, stmt) do
      bind_and_step(conn, stmt, rest)
    end
  end

  defp step(conn, stmt) do
    case Exqlite.Sqlite3.step(conn, stmt) do
      {:error, reason} -> {:error, reason}
      _done -> :ok
    end
  end

  defp bool(true), do: 1
  defp bool(false), do: 0
  defp bool_or_nil(nil), do: nil
  defp bool_or_nil(value), do: bool(value)

  defp s5(reason), do: "Cannot store the run: #{to_string(reason)}."
end
