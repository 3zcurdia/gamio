defmodule Gamio.Facts do
  @moduledoc """
  Decodes and validates the lines of a facts file into records.

  Pure: `parse/1` takes the lines of a facts file and returns the parsed file
  or exactly one rejection message that names the line number. It never reads
  a file — `Gamio.Facts.Reader` does that — and it never turns a value from
  the file into an atom (design rule 11). The rules are those of
  `.opencode/docs/facts-format.md` section 3.
  """

  @type header :: %{
          schema_version: 1,
          language: String.t(),
          extractor: String.t(),
          extractor_version: String.t(),
          toolchain: %{String.t() => String.t()},
          root: String.t(),
          created_at: String.t()
        }

  @type file :: %{
          header: header(),
          phases: [map()],
          edge_kinds: [map()],
          groups: [map()],
          group_edges: [map()],
          units: [map()],
          symbols: [map()],
          edges: [map()],
          unresolved: [map()],
          coverage: [map()],
          issues: [map()],
          counts: %{String.t() => non_neg_integer()},
          warnings: [String.t()]
        }

  @record_types [
    "phase",
    "edge_kind",
    "group",
    "group_edge",
    "unit",
    "symbol",
    "edge",
    "unresolved",
    "coverage",
    "issue"
  ]

  @header_spec [
    {"schema_version", :schema_version, :integer},
    {"language", :language, :string},
    {"extractor", :extractor, :string},
    {"extractor_version", :extractor_version, :string},
    {"toolchain", :toolchain, :string_object},
    {"root", :root, :string},
    {"created_at", :created_at, :string}
  ]

  @record_specs %{
    "phase" => [
      {"name", :name, :string},
      {"status", :status, :phase_status},
      {"message", :message, :string_or_null},
      {"counts", :counts, :integer_object}
    ],
    "edge_kind" => [
      {"name", :name, :string},
      {"compile_time", :compile_time, :boolean},
      {"meaning", :meaning, :string},
      {"dependency", :dependency, :boolean}
    ],
    "group" => [
      {"name", :name, :string},
      {"kind", :kind, :string},
      {"path", :path, :string},
      {"external", :external, :boolean}
    ],
    "group_edge" => [
      {"from", :from, :string},
      {"to", :to, :string},
      {"kind", :kind, :string}
    ],
    "unit" => [
      {"name", :name, :string},
      {"kind", :kind, :string},
      {"group", :group, :string},
      {"file", :file, :string_or_null},
      {"line", :line, :integer_or_null},
      {"loc", :loc, :integer},
      {"documented", :documented, :boolean},
      {"attributes", :attributes, :object}
    ],
    "symbol" => [
      {"unit", :unit, :string},
      {"name", :name, :string},
      {"arity", :arity, :integer_or_null},
      {"kind", :kind, :string},
      {"public", :public, :boolean},
      {"file", :file, :string},
      {"line_start", :line_start, :integer},
      {"line_end", :line_end, :integer},
      {"loc", :loc, :integer},
      {"complexity", :complexity, :integer_or_null},
      {"documented", :documented, :boolean},
      {"specced", :specced, :boolean_or_null}
    ],
    "edge" => [
      {"kind", :kind, :string},
      {"from_unit", :from_unit, :string},
      {"from_symbol", :from_symbol, :symbol_object},
      {"to_unit", :to_unit, :string},
      {"to_symbol", :to_symbol, :symbol_object},
      {"file", :file, :string},
      {"line", :line, :integer_or_null}
    ],
    "unresolved" => [
      {"phase", :phase, :string},
      {"ref", :ref, :string},
      {"reason", :reason, :string},
      {"file", :file, :string_or_null},
      {"line", :line, :integer_or_null}
    ],
    "coverage" => [
      {"unit", :unit, :string},
      {"symbol", :symbol, :coverage_symbol_or_null},
      {"covered_lines", :covered_lines, :integer},
      {"relevant_lines", :relevant_lines, :integer}
    ],
    "issue" => [
      {"check", :check, :string},
      {"severity", :severity, :string},
      {"module", :module, :string_or_null},
      {"file", :file, :string},
      {"line", :line, :integer},
      {"message", :message, :string}
    ]
  }

  @defaults %{"edge_kind" => %{"dependency" => true}}

  @type_names %{
    string: "a string",
    integer: "an integer",
    boolean: "a boolean",
    object: "an object",
    string_or_null: "a string or null",
    integer_or_null: "an integer or null",
    boolean_or_null: "a boolean or null",
    object_or_null: "an object or null",
    phase_status: ~s("ok", "failed" or "skipped"),
    string_object: "an object whose values are strings",
    integer_object: "an object whose values are integers",
    symbol_object: ~s(an object with a string name and an integer or null arity, or null),
    coverage_symbol_or_null:
      "an object with a string name, an integer arity and a string kind, or null"
  }

  @doc """
  Parses the lines of a facts file into a validated file.

  Blank lines are skipped and line numbers always refer to the original file.
  Returns `{:ok, file}` with the records in the type order of
  `facts-format.md` section 2, or `{:error, message}` with exactly one
  message naming the line of the rejection.
  """
  @spec parse([String.t()]) :: {:ok, file()} | {:error, String.t()}
  def parse(lines) do
    numbered =
      lines
      |> Enum.with_index(1)
      |> Enum.reject(fn {line, _number} -> String.trim(line) == "" end)

    with {:ok, header, records, unknown_types, unknown_fields} <- read(numbered),
         :ok <- check_references(records),
         :ok <- check_duplicates(records) do
      {:ok, build(header, records, unknown_types, unknown_fields)}
    end
  end

  defp read([]), do: {:error, r1(1)}

  defp read([{line, number} | rest]) do
    with {:ok, map} <- decode(line, number),
         :ok <- check_first_record(map, number),
         {:ok, header, fields} <- validate_header(map, number) do
      read_rest(rest, [], %{}, fields, header)
    end
  end

  defp read_rest([], records, types, fields, header) do
    {:ok, header, Enum.reverse(records), types, fields}
  end

  defp read_rest([{line, number} | rest], records, types, fields, header) do
    with {:ok, map} <- decode(line, number),
         {:ok, records, types, fields} <- classify(map, number, records, types, fields) do
      read_rest(rest, records, types, fields, header)
    end
  end

  defp classify(map, number, records, types, fields) do
    case map["record"] do
      "header" ->
        {:error, r3(number)}

      type ->
        classify_type(type, map, number, records, types, fields)
    end
  end

  defp classify_type(type, map, number, records, types, fields) do
    case Map.fetch(@record_specs, type) do
      :error ->
        {:ok, records, Map.update(types, type, 1, &(&1 + 1)), fields}

      {:ok, spec} ->
        with {:ok, record, fields} <- validate_record(type, spec, map, number, fields) do
          {:ok, [{type, number, record} | records], types, fields}
        end
    end
  end

  defp decode(line, number) do
    case Jason.decode(line) do
      {:ok, map} when is_map(map) -> check_record_key(map, number)
      {:ok, _other} -> {:error, r2(number)}
      {:error, _reason} -> {:error, r10(number)}
    end
  end

  defp check_record_key(map, number) do
    case map["record"] do
      record when is_binary(record) -> {:ok, map}
      _other -> {:error, r2(number)}
    end
  end

  defp check_first_record(map, number) do
    case map["record"] do
      "header" -> :ok
      _other -> {:error, r1(number)}
    end
  end

  defp validate_header(map, number) do
    with {:ok, header, fields} <- validate_record("header", @header_spec, map, number, %{}),
         :ok <- check_version(header.schema_version, number) do
      {:ok, header, fields}
    end
  end

  defp check_version(1, _number), do: :ok

  defp check_version(version, number) do
    {:error, r4(number, Jason.encode!(version))}
  end

  defp validate_record(type, spec, map, number, fields) do
    map = Map.merge(Map.get(@defaults, type, %{}), map)
    check_fields(type, spec, map, number, count_unknown(type, map, spec, fields), %{})
  end

  defp check_fields(_type, [], _map, _number, fields, record), do: {:ok, record, fields}

  defp check_fields(type, [{field, key, kind} | rest], map, number, fields, record) do
    with {:ok, value} <- fetch_field(map, field, type, number, field),
         {:ok, fields} <- check_value(type, field, kind, value, number, fields) do
      check_fields(type, rest, map, number, fields, Map.put(record, key, value))
    end
  end

  defp fetch_field(map, key, type, number, path) do
    case Map.fetch(map, key) do
      :error -> {:error, r5(number, type, path)}
      {:ok, value} -> {:ok, value}
    end
  end

  defp check_value(type, field, :symbol_object, value, number, fields) do
    check_symbol_object(type, field, value, number, fields)
  end

  defp check_value(type, field, :coverage_symbol_or_null, value, number, fields) do
    check_coverage_symbol(type, field, value, number, fields)
  end

  defp check_value(type, field, kind, value, number, fields) do
    if valid?(kind, value) do
      {:ok, fields}
    else
      {:error, r6(number, type, field, kind)}
    end
  end

  defp check_symbol_object(_type, _field, nil, _number, fields), do: {:ok, fields}

  defp check_symbol_object(type, field, value, number, fields) when is_map(value) do
    with :ok <- check_nested_field(value, "name", type, field, number, :string),
         :ok <- check_nested_field(value, "arity", type, field, number, :integer_or_null) do
      {:ok, count_nested_unknown(value, type, field, fields)}
    end
  end

  defp check_symbol_object(type, field, _value, number, _fields) do
    {:error, r6(number, type, field, :symbol_object)}
  end

  defp check_coverage_symbol(_type, _field, nil, _number, fields), do: {:ok, fields}

  defp check_coverage_symbol(type, field, value, number, fields) when is_map(value) do
    with :ok <- check_nested_field(value, "name", type, field, number, :string),
         :ok <- check_nested_field(value, "arity", type, field, number, :integer),
         :ok <- check_nested_field(value, "kind", type, field, number, :string) do
      {:ok, fields}
    end
  end

  defp check_coverage_symbol(type, field, _value, number, _fields) do
    {:error, r6(number, type, field, :coverage_symbol_or_null)}
  end

  defp check_nested_field(map, key, type, field, number, kind) do
    path = field <> "." <> key

    with {:ok, value} <- fetch_field(map, key, type, number, path) do
      if valid?(kind, value) do
        :ok
      else
        {:error, r6(number, type, path, kind)}
      end
    end
  end

  defp valid?(:string, value), do: is_binary(value)
  defp valid?(:integer, value), do: is_integer(value)
  defp valid?(:boolean, value), do: is_boolean(value)
  defp valid?(:object, value), do: is_map(value)
  defp valid?(:string_or_null, value), do: is_binary(value) or is_nil(value)
  defp valid?(:integer_or_null, value), do: is_integer(value) or is_nil(value)
  defp valid?(:boolean_or_null, value), do: is_boolean(value) or is_nil(value)
  defp valid?(:object_or_null, value), do: is_map(value) or is_nil(value)
  defp valid?(:phase_status, value), do: value in ["ok", "failed", "skipped"]

  defp valid?(:string_object, value) do
    is_map(value) and Enum.all?(value, fn {_key, item} -> is_binary(item) end)
  end

  defp valid?(:integer_object, value) do
    is_map(value) and Enum.all?(value, fn {_key, item} -> is_integer(item) end)
  end

  defp count_unknown(type, map, spec, fields) do
    spec_fields = for {field, _key, _kind} <- spec, do: field
    known = ["record" | spec_fields]

    map
    |> Map.keys()
    |> Enum.reject(&(&1 in known))
    |> Enum.reduce(fields, fn key, acc ->
      Map.update(acc, type <> "." <> key, 1, &(&1 + 1))
    end)
  end

  defp count_nested_unknown(map, type, field, fields) do
    map
    |> Map.keys()
    |> Enum.reject(&(&1 in ["name", "arity"]))
    |> Enum.reduce(fields, fn key, acc ->
      Map.update(acc, type <> "." <> field <> "." <> key, 1, &(&1 + 1))
    end)
  end

  defp check_references(records) do
    unit_names = for {"unit", _number, record} <- records, into: MapSet.new(), do: record.name
    group_names = for {"group", _number, record} <- records, into: MapSet.new(), do: record.name

    kind_names =
      for {"edge_kind", _number, record} <- records, into: MapSet.new(), do: record.name

    Enum.reduce_while(records, :ok, fn record, :ok ->
      case check_record_references(record, unit_names, group_names, kind_names) do
        :ok -> {:cont, :ok}
        {:error, _message} = error -> {:halt, error}
      end
    end)
  end

  defp check_record_references({"symbol", number, record}, units, _groups, _kinds) do
    require_reference(number, "symbol", "unit", "unit", record.unit, units)
  end

  defp check_record_references({"unit", number, record}, _units, groups, _kinds) do
    require_reference(number, "unit", "group", "group", record.group, groups)
  end

  defp check_record_references({"group_edge", number, record}, _units, groups, _kinds) do
    with :ok <- require_reference(number, "group_edge", "from", "group", record.from, groups) do
      require_reference(number, "group_edge", "to", "group", record.to, groups)
    end
  end

  defp check_record_references({"coverage", number, record}, units, _groups, _kinds) do
    require_reference(number, "coverage", "unit", "unit", record.unit, units)
  end

  defp check_record_references({"edge", number, record}, units, _groups, kinds) do
    with :ok <- require_reference(number, "edge", "from_unit", "unit", record.from_unit, units),
         :ok <- require_reference(number, "edge", "to_unit", "unit", record.to_unit, units) do
      require_kind(number, record.kind, kinds)
    end
  end

  defp check_record_references(_record, _units, _groups, _kinds), do: :ok

  defp require_reference(number, type, field, word, name, defined) do
    if name in defined do
      :ok
    else
      {:error, r7(number, type, field, word, name)}
    end
  end

  defp require_kind(number, kind, kinds) do
    if kind in kinds do
      :ok
    else
      {:error, r8(number, kind)}
    end
  end

  defp check_duplicates(records) do
    result =
      Enum.reduce_while(records, %{}, fn {type, number, record}, seen ->
        key = {type, natural_key(type, record)}

        case Map.fetch(seen, key) do
          :error -> {:cont, Map.put(seen, key, number)}
          {:ok, first} -> {:halt, {:error, r9(number, type, first)}}
        end
      end)

    case result do
      {:error, _message} = error -> error
      _seen -> :ok
    end
  end

  defp natural_key("phase", record), do: record.name
  defp natural_key("edge_kind", record), do: record.name
  defp natural_key("group", record), do: record.name
  defp natural_key("group_edge", record), do: {record.from, record.to, record.kind}
  defp natural_key("unit", record), do: record.name
  defp natural_key("symbol", record), do: {record.unit, record.name, record.arity, record.kind}

  defp natural_key("edge", record) do
    {record.kind, record.from_unit, symbol_key(record.from_symbol), record.to_unit,
     symbol_key(record.to_symbol), record.file}
  end

  defp natural_key("unresolved", record), do: {record.phase, record.file, record.line, record.ref}

  defp natural_key("coverage", record),
    do: {record.unit, coverage_symbol_key(record.symbol)}

  defp natural_key("issue", record) do
    {record.check, record.severity, record.module, record.file, record.line, record.message}
  end

  defp coverage_symbol_key(nil), do: nil

  defp coverage_symbol_key(symbol),
    do: {symbol["name"], symbol["arity"], symbol["kind"]}

  defp symbol_key(nil), do: :none
  defp symbol_key(symbol), do: {symbol["name"], symbol["arity"]}

  defp build(header, records, unknown_types, unknown_fields) do
    lists =
      Map.new(@record_types, fn type ->
        matching = for {^type, _number, record} <- records, do: record
        {type, matching}
      end)

    counts = Map.new(@record_types, fn type -> {type, length(lists[type])} end)

    %{
      header: header,
      phases: lists["phase"],
      edge_kinds: lists["edge_kind"],
      groups: lists["group"],
      group_edges: lists["group_edge"],
      units: lists["unit"],
      symbols: lists["symbol"],
      edges: lists["edge"],
      unresolved: lists["unresolved"],
      coverage: lists["coverage"],
      issues: lists["issue"],
      counts: counts,
      warnings: warnings(unknown_types, unknown_fields)
    }
  end

  defp warnings(unknown_types, unknown_fields) do
    by_type =
      for {type, count} <- unknown_types do
        "ignored #{count} record(s) of unknown type \"#{type}\"."
      end

    by_field =
      for {field, count} <- unknown_fields do
        "ignored unknown field \"#{field}\" (#{count} records)."
      end

    Enum.sort(by_type ++ by_field)
  end

  defp r1(number), do: "facts file line #{number}: the first record must be a header."

  defp r2(number),
    do: "facts file line #{number}: expected a JSON object with a string \"record\" key."

  defp r3(number), do: "facts file line #{number}: only the first record may be a header."

  defp r4(number, version),
    do:
      "facts file line #{number}: unknown schema_version #{version}; this Gamio reads schema_version 1."

  defp r5(number, type, field),
    do:
      "facts file line #{number}: record \"#{type}\" is missing the required field \"#{field}\"."

  defp r6(number, type, field, kind),
    do: "facts file line #{number}: #{type}.#{field} must be #{Map.fetch!(@type_names, kind)}."

  defp r7(number, type, field, word, name),
    do:
      "facts file line #{number}: #{type}.#{field} refers to #{word} \"#{name}\" that the file does not define."

  defp r8(number, kind),
    do: "facts file line #{number}: edge uses kind \"#{kind}\" that no edge_kind record declares."

  defp r9(number, type, first),
    do: "facts file line #{number}: duplicate #{type}; the first is on line #{first}."

  defp r10(number), do: "facts file line #{number}: invalid JSON."
end
