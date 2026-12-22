defmodule Gamio.Query.Schema do
  @moduledoc """
  Static metadata for the store: every table with its columns (name, type,
  unit, meaning and nullability) and the four `find` entities with their
  fields, default order and boolean fields. Pure data, no database access.
  """

  @tables [
    {"meta", "Store metadata as key/value rows; schema_version names the schema version.",
     [
       {"key", "TEXT", nil, false, "The metadata key."},
       {"value", "TEXT", nil, false, "The metadata value as text."}
     ]},
    {"runs", "One collection: a numbered snapshot of a project's facts.",
     [
       {"id", "INTEGER", nil, false, "The run id, assigned in increasing order."},
       {"root", "TEXT", nil, false, "Absolute path of the project root the run describes."},
       {"git_sha", "TEXT", nil, false, "The git commit HEAD at collection time."},
       {"started_at", "TEXT", nil, false, "Collection start time, ISO 8601 UTC."},
       {"finished_at", "TEXT", nil, false, "Collection finish time, ISO 8601 UTC."}
     ]},
    {"run_sources",
     "One row per facts file ingested into a run, with its language, extractor and versions.",
     [
       {"run_id", "INTEGER", nil, false, "The run the source belongs to."},
       {"language", "TEXT", nil, false, "Lower-case language id."},
       {"extractor", "TEXT", nil, false, "Name of the extractor that wrote the facts file."},
       {"extractor_version", "TEXT", nil, false, "Version of the extractor."},
       {"source_root", "TEXT", nil, false,
        "Absolute project root recorded in the facts file header."},
       {"created_at", "TEXT", nil, false,
        "Time the extractor wrote the facts file, ISO 8601 UTC."}
     ]},
    {"phase_results",
     "One row per extraction phase of a run source: whether it ran, failed or was skipped.",
     [
       {"run_id", "INTEGER", nil, false, "The run the phase belongs to."},
       {"language", "TEXT", nil, false, "Language of the facts file."},
       {"name", "TEXT", nil, false, "Phase name recorded by the extractor."},
       {"position", "INTEGER", "index", false,
        "Order of the phase within the facts file, starting at 0."},
       {"status", "TEXT", nil, false, "ok, failed or skipped."},
       {"message", "TEXT", nil, true,
        "Why the phase failed or was skipped; null when there is no message."}
     ]},
    {"phase_counts", "Counts of records written by each phase of a run source.",
     [
       {"run_id", "INTEGER", nil, false, "The run the count belongs to."},
       {"language", "TEXT", nil, false, "Language of the facts file."},
       {"phase_name", "TEXT", nil, false, "Phase name the count belongs to."},
       {"record_type", "TEXT", nil, false, "Record type counted."},
       {"count", "INTEGER", "records", false,
        "Number of records of that type written by the phase."}
     ]},
    {"source_toolchains", "Versions of the tools a run source's extractor used.",
     [
       {"run_id", "INTEGER", nil, false, "The run the toolchain belongs to."},
       {"language", "TEXT", nil, false, "Language of the facts file."},
       {"tool", "TEXT", nil, false, "Tool name."},
       {"version", "TEXT", nil, false, "Version of the tool."}
     ]},
    {"edge_kinds", "Edge kinds declared by a run's facts files, with their meaning.",
     [
       {"run_id", "INTEGER", nil, false, "The run the edge kind belongs to."},
       {"language", "TEXT", nil, false, "Language that declares the edge kind."},
       {"name", "TEXT", nil, false, "Edge kind name."},
       {"compile_time", "INTEGER", nil, false,
        "1 when a change to the target forces the source to recompile; 0 otherwise."},
       {"meaning", "TEXT", nil, false, "One sentence explaining the edge kind."},
       {"dependency", "INTEGER", nil, false,
        "1 when the kind is a code dependency, 0 otherwise (for example an Ecto association); coupling analyses, report graphs and diff edge counts use only dependency kinds by default."}
     ]},
    {"groups", "Units of build and release recorded by the extractor.",
     [
       {"run_id", "INTEGER", nil, false, "The run the group belongs to."},
       {"language", "TEXT", nil, false, "Language of the group."},
       {"name", "TEXT", nil, false, "Group name."},
       {"kind", "TEXT", nil, false, "Group kind recorded by the extractor."},
       {"path", "TEXT", nil, false,
        "Directory of the group relative to the project root; . for the root."},
       {"external", "INTEGER", nil, false, "1 for a dependency, 0 for the project's own code."}
     ]},
    {"group_edges", "Dependency edges between recorded groups.",
     [
       {"run_id", "INTEGER", nil, false, "The run the edge belongs to."},
       {"language", "TEXT", nil, false, "Language of the groups."},
       {"from_group", "TEXT", nil, false, "Name of the source group."},
       {"to_group", "TEXT", nil, false, "Name of the target group."},
       {"kind", "TEXT", nil, false, "Edge kind recorded by the extractor."}
     ]},
    {"units", "The language's units of code organisation.",
     [
       {"run_id", "INTEGER", nil, false, "The run the unit belongs to."},
       {"language", "TEXT", nil, false, "Language of the unit."},
       {"name", "TEXT", nil, false, "Fully qualified unit name."},
       {"kind", "TEXT", nil, false, "Unit kind recorded by the extractor."},
       {"group_name", "TEXT", nil, false, "Name of the group the unit belongs to."},
       {"file", "TEXT", nil, true, "File that defines the unit; null when it spans several."},
       {"line", "INTEGER", "line number", true,
        "Line where the definition starts; null when unknown."},
       {"loc", "INTEGER", "lines", false, "Lines of code, without blank and comment lines."},
       {"documented", "INTEGER", nil, false, "1 when the unit has documentation; 0 otherwise."}
     ]},
    {"unit_attributes",
     "Language-specific unit attributes as typed rows; the same key with positions forms a list.",
     [
       {"run_id", "INTEGER", nil, false, "The run the attribute belongs to."},
       {"language", "TEXT", nil, false, "Language of the unit."},
       {"unit_name", "TEXT", nil, false, "Name of the unit the attribute belongs to."},
       {"key", "TEXT", nil, false, "Attribute key."},
       {"position", "INTEGER", "index", false,
        "Position of the value in a list; 0 for a single value."},
       {"value_type", "TEXT", nil, false, "string, integer, boolean, null or json."},
       {"value", "TEXT", nil, true, "The value as text; null for a null value."}
     ]},
    {"symbols", "Named callable or type-level definitions inside a unit.",
     [
       {"run_id", "INTEGER", nil, false, "The run the symbol belongs to."},
       {"language", "TEXT", nil, false, "Language of the unit."},
       {"unit_name", "TEXT", nil, false, "Name of the unit that defines the symbol."},
       {"name", "TEXT", nil, false, "Symbol name."},
       {"arity", "INTEGER", "parameters", true,
        "Number of parameters where the language identifies by it; null otherwise."},
       {"kind", "TEXT", nil, false, "Symbol kind recorded by the extractor."},
       {"public", "INTEGER", nil, false, "1 when the symbol is exported or public; 0 otherwise."},
       {"file", "TEXT", nil, false, "File where the symbol is defined."},
       {"line_start", "INTEGER", "line number", false, "First line of the definition."},
       {"line_end", "INTEGER", "line number", false, "Last line of the definition."},
       {"loc", "INTEGER", "lines", false, "Lines of code, without blank and comment lines."},
       {"complexity", "INTEGER", "decision points", true,
        "Cyclomatic complexity; null when not computed."},
       {"documented", "INTEGER", nil, false, "1 when the symbol has documentation; 0 otherwise."},
       {"specced", "INTEGER", nil, true,
        "1 when the symbol has a type signature, 0 when not, null when the language always has one."}
     ]},
    {"edges", "A reference from one unit or symbol to another.",
     [
       {"run_id", "INTEGER", nil, false, "The run the edge belongs to."},
       {"language", "TEXT", nil, false, "Language of the referencing unit."},
       {"kind", "TEXT", nil, false, "Edge kind, declared in edge_kinds."},
       {"from_unit", "TEXT", nil, false, "Name of the unit containing the reference."},
       {"from_symbol_name", "TEXT", nil, true,
        "Name of the referencing symbol; null when the edge starts at unit level."},
       {"from_symbol_arity", "INTEGER", "parameters", true,
        "Arity of the referencing symbol; null when unknown or unit level."},
       {"to_unit", "TEXT", nil, false, "Name of the referenced unit."},
       {"to_symbol_name", "TEXT", nil, true,
        "Name of the referenced symbol; null when the edge targets the unit."},
       {"to_symbol_arity", "INTEGER", "parameters", true,
        "Arity of the referenced symbol; null when unknown or unit level."},
       {"file", "TEXT", nil, false, "File where the reference is written."},
       {"line", "INTEGER", "line number", true, "Line of the reference; null when unknown."}
     ]},
    {"unresolved", "References the extractor could not resolve; never dropped silently.",
     [
       {"run_id", "INTEGER", nil, false, "The run the entry belongs to."},
       {"language", "TEXT", nil, false, "Language of the facts file."},
       {"phase", "TEXT", nil, false, "Phase that met the unresolved reference."},
       {"file", "TEXT", nil, true, "File where the reference appears; null when unknown."},
       {"line", "INTEGER", "line number", true, "Line of the reference; null when unknown."},
       {"ref", "TEXT", nil, false, "Text or name that could not be resolved."},
       {"reason", "TEXT", nil, false, "Why it could not be resolved."}
     ]},
    {"coverage",
     "Executable line coverage per unit and per symbol; module rows use empty symbol fields.",
     [
       {"run_id", "INTEGER", nil, false, "The run the coverage row belongs to."},
       {"language", "TEXT", nil, false, "Language of the unit."},
       {"unit_name", "TEXT", nil, false, "Name of the unit the coverage belongs to."},
       {"symbol_name", "TEXT", nil, false, "Symbol name; empty string for the module-level row."},
       {"symbol_arity", "INTEGER", nil, false, "Symbol arity; -1 for the module-level row."},
       {"symbol_kind", "TEXT", nil, false, "Symbol kind; empty string for the module-level row."},
       {"covered_lines", "INTEGER", "lines", false,
        "Number of executable lines with a non-zero call count."},
       {"relevant_lines", "INTEGER", "lines", false,
        "Number of executable lines recorded by the coverage data."}
     ]},
    {"issues", "Credo issues imported for a run.",
     [
       {"run_id", "INTEGER", nil, false, "The run the issue belongs to."},
       {"language", "TEXT", nil, false, "Language of the file."},
       {"check_name", "TEXT", nil, false, "Name of the Credo check."},
       {"severity", "TEXT", nil, false, "Severity from the issue category."},
       {"module", "TEXT", nil, false, "Module name; empty string when unknown."},
       {"file", "TEXT", nil, false, "File where the issue was reported."},
       {"line", "INTEGER", "line number", false, "Line where the issue was reported."},
       {"message", "TEXT", nil, false, "Issue message."}
     ]},
    {"history_runs", "One history collection result per run; runs without history have no row.",
     [
       {"run_id", "INTEGER", nil, false, "The run the history belongs to."},
       {"status", "TEXT", nil, false, "Phase status: ok, skipped or failed."},
       {"message", "TEXT", nil, true,
        "Plain message for skipped or shallow history; null for an ordinary ok history."},
       {"shallow", "INTEGER", nil, false,
        "1 when the repository was a shallow clone, 0 otherwise."},
       {"commit_count", "INTEGER", "commits", false, "Number of stored commits."},
       {"file_count", "INTEGER", "files", false, "Number of tracked files at collection."}
     ]},
    {"history_commits", "Commits collected for a run, with mailmap author names and dates.",
     [
       {"run_id", "INTEGER", nil, false, "The run the commit belongs to."},
       {"commit_hash", "TEXT", nil, false, "Full commit hash."},
       {"author_name", "TEXT", nil, false, "Author name after git's mailmap."},
       {"authored_on", "TEXT", nil, false, "Author date as YYYY-MM-DD."},
       {"subject", "TEXT", nil, false, "Commit subject line."},
       {"is_merge", "INTEGER", nil, false, "1 for a merge commit, 0 otherwise."}
     ]},
    {"history_commit_files",
     "Files touched by each collected commit; merge commits have no rows.",
     [
       {"run_id", "INTEGER", nil, false, "The run the commit belongs to."},
       {"commit_hash", "TEXT", nil, false, "Commit hash from history_commits."},
       {"path", "TEXT", nil, false, "File path relative to the project root."}
     ]},
    {"history_files", "Files tracked at collection, used to count only files that still exist.",
     [
       {"run_id", "INTEGER", nil, false, "The run the files belong to."},
       {"path", "TEXT", nil, false, "Tracked file path relative to the project root."}
     ]}
  ]

  @entities [
    {"units", ["language", "name", "kind", "group_name", "file", "line", "loc", "documented"],
     [{"language", "asc"}, {"name", "asc"}], ["documented"]},
    {"symbols",
     [
       "language",
       "unit_name",
       "name",
       "arity",
       "kind",
       "public",
       "file",
       "line_start",
       "line_end",
       "loc",
       "complexity",
       "documented",
       "specced"
     ],
     [
       {"language", "asc"},
       {"unit_name", "asc"},
       {"name", "asc"},
       {"arity", "asc"},
       {"kind", "asc"}
     ], ["public", "documented", "specced"]},
    {"edges",
     [
       "language",
       "kind",
       "from_unit",
       "from_symbol_name",
       "from_symbol_arity",
       "to_unit",
       "to_symbol_name",
       "to_symbol_arity",
       "file",
       "line"
     ],
     [
       {"language", "asc"},
       {"from_unit", "asc"},
       {"to_unit", "asc"},
       {"kind", "asc"},
       {"file", "asc"},
       {"line", "asc"}
     ], []},
    {"groups", ["language", "name", "kind", "path", "external"],
     [{"language", "asc"}, {"name", "asc"}], ["external"]}
  ]

  @doc """
  Returns every store table in schema order, each with its meaning and its
  columns as maps with `name`, `type`, `unit`, `meaning` and `nullable`.
  """
  @spec tables() :: [map()]
  def tables do
    Enum.map(@tables, fn {name, meaning, columns} ->
      %{
        "name" => name,
        "meaning" => meaning,
        "columns" =>
          Enum.map(columns, fn {n, t, u, nullable, m} ->
            %{"name" => n, "type" => t, "unit" => u, "meaning" => m, "nullable" => nullable}
          end)
      }
    end)
  end

  @doc """
  Returns the table map whose name equals `name`, or `nil` when there is none.
  """
  @spec table(String.t()) :: map() | nil
  def table(name) do
    Enum.find(tables(), &(&1["name"] == name))
  end

  @doc """
  Returns the sorted names of all twenty store tables.
  """
  @spec table_names() :: [String.t()]
  def table_names do
    @tables |> Enum.map(&elem(&1, 0)) |> Enum.sort()
  end

  @doc """
  Returns one `find` entity as a map with its `fields`, `default_order` and
  `boolean_fields`, or `nil` for an unknown name.
  """
  @spec entity(String.t()) :: map() | nil
  def entity(name) do
    case Enum.find(@entities, &(elem(&1, 0) == name)) do
      nil ->
        nil

      {_name, fields, default_order, boolean_fields} ->
        %{fields: fields, default_order: default_order, boolean_fields: boolean_fields}
    end
  end

  @doc """
  Returns the sorted names of the four `find` entities.
  """
  @spec entity_names() :: [String.t()]
  def entity_names do
    @entities |> Enum.map(&elem(&1, 0)) |> Enum.sort()
  end

  @doc """
  Returns true only when `entity` exists and `field` is one of its boolean
  fields.
  """
  @spec boolean_field?(String.t(), String.t()) :: boolean()
  def boolean_field?(entity_name, field) do
    case entity(entity_name) do
      nil -> false
      spec -> field in spec.boolean_fields
    end
  end
end
