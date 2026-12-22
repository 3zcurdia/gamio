defmodule Gamio.Store.SQLite.Schema do
  @moduledoc "The store's versioned schema: the table definitions and the schema version marker."

  @version 3

  @coverage_ddl """
  CREATE TABLE coverage (
    run_id         INTEGER NOT NULL,
    language       TEXT NOT NULL,
    unit_name      TEXT NOT NULL,
    symbol_name    TEXT NOT NULL,
    symbol_arity   INTEGER NOT NULL,
    symbol_kind    TEXT NOT NULL,
    covered_lines  INTEGER NOT NULL,
    relevant_lines INTEGER NOT NULL,
    PRIMARY KEY (run_id, language, unit_name, symbol_name, symbol_arity, symbol_kind),
    FOREIGN KEY (run_id, language) REFERENCES run_sources(run_id, language),
    FOREIGN KEY (run_id, language, unit_name) REFERENCES units(run_id, language, name)
  );
  """

  @issues_ddl """
  CREATE TABLE issues (
    run_id     INTEGER NOT NULL,
    language   TEXT NOT NULL,
    check_name TEXT NOT NULL,
    severity   TEXT NOT NULL,
    module     TEXT NOT NULL,
    file       TEXT NOT NULL,
    line       INTEGER NOT NULL,
    message    TEXT NOT NULL,
    PRIMARY KEY (run_id, language, check_name, severity, module, file, line, message),
    FOREIGN KEY (run_id, language) REFERENCES run_sources(run_id, language)
  );
  """

  @history_runs_ddl """
  CREATE TABLE history_runs (
    run_id       INTEGER NOT NULL PRIMARY KEY REFERENCES runs(id),
    status       TEXT NOT NULL,
    message      TEXT,
    shallow      INTEGER NOT NULL CHECK (shallow IN (0, 1)),
    commit_count INTEGER NOT NULL,
    file_count   INTEGER NOT NULL
  );
  """

  @history_commits_ddl """
  CREATE TABLE history_commits (
    run_id      INTEGER NOT NULL REFERENCES history_runs(run_id),
    commit_hash TEXT NOT NULL,
    author_name TEXT NOT NULL,
    authored_on TEXT NOT NULL,
    subject     TEXT NOT NULL,
    is_merge    INTEGER NOT NULL CHECK (is_merge IN (0, 1)),
    PRIMARY KEY (run_id, commit_hash)
  );
  """

  @history_commit_files_ddl """
  CREATE TABLE history_commit_files (
    run_id      INTEGER NOT NULL,
    commit_hash TEXT NOT NULL,
    path        TEXT NOT NULL,
    PRIMARY KEY (run_id, commit_hash, path),
    FOREIGN KEY (run_id, commit_hash) REFERENCES history_commits(run_id, commit_hash)
  );
  """

  @history_files_ddl """
  CREATE TABLE history_files (
    run_id INTEGER NOT NULL REFERENCES history_runs(run_id),
    path   TEXT NOT NULL,
    PRIMARY KEY (run_id, path)
  );
  """

  @statements [
    """
    CREATE TABLE meta (
      key   TEXT NOT NULL PRIMARY KEY,
      value TEXT NOT NULL
    );
    """,
    """
    CREATE TABLE runs (
      id          INTEGER PRIMARY KEY AUTOINCREMENT,
      root        TEXT NOT NULL,
      git_sha     TEXT NOT NULL,
      started_at  TEXT NOT NULL,
      finished_at TEXT NOT NULL
    );
    """,
    """
    CREATE TABLE run_sources (
      run_id            INTEGER NOT NULL REFERENCES runs(id),
      language          TEXT NOT NULL,
      extractor         TEXT NOT NULL,
      extractor_version TEXT NOT NULL,
      source_root       TEXT NOT NULL,
      created_at        TEXT NOT NULL,
      PRIMARY KEY (run_id, language)
    );
    """,
    """
    CREATE TABLE phase_results (
      run_id   INTEGER NOT NULL,
      language TEXT NOT NULL,
      name     TEXT NOT NULL,
      position INTEGER NOT NULL,
      status   TEXT NOT NULL,
      message  TEXT,
      PRIMARY KEY (run_id, language, name),
      FOREIGN KEY (run_id, language) REFERENCES run_sources(run_id, language)
    );
    """,
    """
    CREATE TABLE phase_counts (
      run_id      INTEGER NOT NULL,
      language    TEXT NOT NULL,
      phase_name  TEXT NOT NULL,
      record_type TEXT NOT NULL,
      count       INTEGER NOT NULL,
      PRIMARY KEY (run_id, language, phase_name, record_type),
      FOREIGN KEY (run_id, language) REFERENCES run_sources(run_id, language),
      FOREIGN KEY (run_id, language, phase_name) REFERENCES phase_results(run_id, language, name)
    );
    """,
    """
    CREATE TABLE source_toolchains (
      run_id   INTEGER NOT NULL,
      language TEXT NOT NULL,
      tool     TEXT NOT NULL,
      version  TEXT NOT NULL,
      PRIMARY KEY (run_id, language, tool),
      FOREIGN KEY (run_id, language) REFERENCES run_sources(run_id, language)
    );
    """,
    """
    CREATE TABLE edge_kinds (
      run_id       INTEGER NOT NULL,
      language     TEXT NOT NULL,
      name         TEXT NOT NULL,
      compile_time INTEGER NOT NULL CHECK (compile_time IN (0, 1)),
      meaning      TEXT NOT NULL,
      dependency   INTEGER NOT NULL DEFAULT 1 CHECK (dependency IN (0, 1)),
      PRIMARY KEY (run_id, language, name),
      FOREIGN KEY (run_id, language) REFERENCES run_sources(run_id, language)
    );
    """,
    """
    CREATE TABLE groups (
      run_id   INTEGER NOT NULL,
      language TEXT NOT NULL,
      name     TEXT NOT NULL,
      kind     TEXT NOT NULL,
      path     TEXT NOT NULL,
      external INTEGER NOT NULL CHECK (external IN (0, 1)),
      PRIMARY KEY (run_id, language, name),
      FOREIGN KEY (run_id, language) REFERENCES run_sources(run_id, language)
    );
    """,
    """
    CREATE TABLE group_edges (
      run_id     INTEGER NOT NULL,
      language   TEXT NOT NULL,
      from_group TEXT NOT NULL,
      to_group   TEXT NOT NULL,
      kind       TEXT NOT NULL,
      PRIMARY KEY (run_id, language, from_group, to_group, kind),
      FOREIGN KEY (run_id, language) REFERENCES run_sources(run_id, language),
      FOREIGN KEY (run_id, language, from_group) REFERENCES groups(run_id, language, name),
      FOREIGN KEY (run_id, language, to_group) REFERENCES groups(run_id, language, name)
    );
    """,
    """
    CREATE TABLE units (
      run_id     INTEGER NOT NULL,
      language   TEXT NOT NULL,
      name       TEXT NOT NULL,
      kind       TEXT NOT NULL,
      group_name TEXT NOT NULL,
      file       TEXT,
      line       INTEGER,
      loc        INTEGER NOT NULL,
      documented INTEGER NOT NULL CHECK (documented IN (0, 1)),
      PRIMARY KEY (run_id, language, name),
      FOREIGN KEY (run_id, language) REFERENCES run_sources(run_id, language),
      FOREIGN KEY (run_id, language, group_name) REFERENCES groups(run_id, language, name)
    );
    """,
    """
    CREATE TABLE unit_attributes (
      run_id     INTEGER NOT NULL,
      language   TEXT NOT NULL,
      unit_name  TEXT NOT NULL,
      key        TEXT NOT NULL,
      position   INTEGER NOT NULL,
      value_type TEXT NOT NULL,
      value      TEXT,
      PRIMARY KEY (run_id, language, unit_name, key, position),
      FOREIGN KEY (run_id, language) REFERENCES run_sources(run_id, language),
      FOREIGN KEY (run_id, language, unit_name) REFERENCES units(run_id, language, name)
    );
    """,
    """
    CREATE TABLE symbols (
      run_id      INTEGER NOT NULL,
      language    TEXT NOT NULL,
      unit_name   TEXT NOT NULL,
      name        TEXT NOT NULL,
      arity       INTEGER,
      kind        TEXT NOT NULL,
      public      INTEGER NOT NULL CHECK (public IN (0, 1)),
      file        TEXT NOT NULL,
      line_start  INTEGER NOT NULL,
      line_end    INTEGER NOT NULL,
      loc         INTEGER NOT NULL,
      complexity  INTEGER,
      documented  INTEGER NOT NULL CHECK (documented IN (0, 1)),
      specced     INTEGER,
      PRIMARY KEY (run_id, language, unit_name, name, arity, kind),
      FOREIGN KEY (run_id, language) REFERENCES run_sources(run_id, language),
      FOREIGN KEY (run_id, language, unit_name) REFERENCES units(run_id, language, name)
    );
    """,
    """
    CREATE TABLE edges (
      run_id            INTEGER NOT NULL,
      language          TEXT NOT NULL,
      kind              TEXT NOT NULL,
      from_unit         TEXT NOT NULL,
      from_symbol_name  TEXT,
      from_symbol_arity INTEGER,
      to_unit           TEXT NOT NULL,
      to_symbol_name    TEXT,
      to_symbol_arity   INTEGER,
      file              TEXT NOT NULL,
      line              INTEGER,
      PRIMARY KEY (run_id, language, kind, from_unit, from_symbol_name, from_symbol_arity, to_unit, to_symbol_name, to_symbol_arity, file),
      FOREIGN KEY (run_id, language) REFERENCES run_sources(run_id, language),
      FOREIGN KEY (run_id, language, kind) REFERENCES edge_kinds(run_id, language, name),
      FOREIGN KEY (run_id, language, from_unit) REFERENCES units(run_id, language, name),
      FOREIGN KEY (run_id, language, to_unit) REFERENCES units(run_id, language, name)
    );
    """,
    """
    CREATE TABLE unresolved (
      run_id   INTEGER NOT NULL,
      language TEXT NOT NULL,
      phase    TEXT NOT NULL,
      file     TEXT,
      line     INTEGER,
      ref      TEXT NOT NULL,
      reason   TEXT NOT NULL,
      PRIMARY KEY (run_id, language, phase, file, line, ref),
      FOREIGN KEY (run_id, language) REFERENCES run_sources(run_id, language)
    );
    """,
    @coverage_ddl,
    @issues_ddl,
    @history_runs_ddl,
    @history_commits_ddl,
    @history_commit_files_ddl,
    @history_files_ddl,
    """
    INSERT INTO meta (key, value) VALUES ('schema_version', '3');
    """
  ]

  @doc """
  Returns the statements that create the store, in order.
  """
  @spec statements() :: [String.t()]
  def statements, do: @statements

  @doc """
  Returns the schema version this build reads and writes.
  """
  @spec version() :: pos_integer()
  def version, do: @version

  @dependency_ddl "ALTER TABLE edge_kinds ADD COLUMN dependency INTEGER NOT NULL DEFAULT 1 CHECK (dependency IN (0, 1));"

  @doc """
  Returns the statements that upgrade a store from the given schema version
  to the current one, or `:error` for an unknown version.
  """
  @spec migration_statements(pos_integer()) :: [String.t()] | :error
  def migration_statements(1) do
    [
      @coverage_ddl,
      @issues_ddl,
      @dependency_ddl,
      "UPDATE meta SET value = '2' WHERE key = 'schema_version';"
    ] ++
      migration_statements(2)
  end

  def migration_statements(2) do
    [
      @history_runs_ddl,
      @history_commits_ddl,
      @history_commit_files_ddl,
      @history_files_ddl,
      "UPDATE meta SET value = '3' WHERE key = 'schema_version';"
    ]
  end

  def migration_statements(_version), do: :error
end
