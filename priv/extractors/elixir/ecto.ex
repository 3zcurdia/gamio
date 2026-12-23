defmodule FactsExtractor.Ecto do
  @moduledoc false

  @assoc_kinds ["belongs_to", "has_many", "has_one", "many_to_many"]
  @module_kinds %{"defmodule" => "module", "defprotocol" => "protocol", "defimpl" => "impl"}

  def collect(cwd, internal, units) do
    unit_names = MapSet.new(units, & &1["name"])
    {modules, parse_unresolved} = collect_modules(cwd, internal)
    by_name = Enum.group_by(modules, & &1.name)
    schemas = schema_names(by_name)
    {edges, unresolved} = resolve_all(by_name, unit_names)

    unresolved =
      (parse_unresolved ++ unresolved)
      |> Enum.sort_by(&unresolved_key/1)
      |> Enum.uniq_by(&unresolved_dedupe_key/1)

    {edge_kinds(), dedupe_edges(edges), Enum.map(units, &mark_schema(&1, schemas)), unresolved}
  end

  defp mark_schema(unit, schemas) do
    if MapSet.member?(schemas, unit["name"]) do
      Map.update(unit, "attributes", %{"ecto_schema" => true}, &Map.put(&1, "ecto_schema", true))
    else
      unit
    end
  end

  defp edge_kinds do
    for kind <- @assoc_kinds do
      %{
        "record" => "edge_kind",
        "name" => "ecto_" <> kind,
        "compile_time" => false,
        "meaning" => "an Ecto #{kind} association; from_symbol names the association",
        "dependency" => false
      }
    end
  end

  defp unresolved_key(record) do
    {record["phase"], record["file"] || "", record["line"] || 0, record["ref"]}
  end

  defp unresolved_dedupe_key(record) do
    {record["phase"], record["file"], record["line"], record["ref"]}
  end

  defp collect_modules(cwd, internal) do
    files =
      internal["groups"]
      |> Enum.sort_by(& &1["name"])
      |> Enum.flat_map(fn group -> Enum.map(group_files(group), &{group, &1}) end)

    Enum.reduce(files, {[], []}, fn {_group, path}, acc ->
      read_file(cwd, path, acc)
    end)
  end

  defp group_files(group) do
    (group["elixirc_paths"] || ["lib"])
    |> Enum.flat_map(fn path ->
      Path.wildcard(Path.join(Path.expand(path, group["dir"]), "**/*.ex"))
    end)
    |> Enum.sort()
  end

  defp read_file(cwd, path, {modules, unresolved}) do
    relative = Path.relative_to(path, cwd)
    content = File.read!(path)
    options = [static_atoms_encoder: fn token, _meta -> {:ok, token} end, token_metadata: true]

    case Code.string_to_quoted(content, options) do
      {:ok, ast} ->
        found = process_statements(statements(ast), nil, relative)
        {found ++ modules, unresolved}

      {:error, {meta, message, token}} ->
        {modules, [parse_error(relative, meta, message, token) | unresolved]}
    end
  end

  defp parse_error(file, meta, message, token) do
    text = message_text(message) <> to_string(token)

    %{
      "record" => "unresolved",
      "phase" => "ecto",
      "file" => file,
      "line" => meta[:line],
      "ref" => file,
      "reason" => "cannot parse: " <> first_line(text)
    }
  end

  defp message_text({prefix, suffix}), do: prefix <> suffix
  defp message_text(message), do: to_string(message)

  defp first_line(text), do: text |> String.split("\n") |> hd()

  defp statements(nil), do: []
  defp statements({:__block__, _meta, exprs}), do: exprs
  defp statements(expr), do: [expr]

  defp process_statements(stmts, prefix, file) do
    Enum.flat_map(stmts, &process_statement(&1, prefix, file))
  end

  defp process_statement({call, _meta, [name_ast | rest]} = _node, prefix, file)
       when is_map_key(@module_kinds, call) do
    opts = options(rest)

    case module_name(call, name_ast, opts, prefix) do
      {:ok, name} ->
        case option(opts, :do, "do") do
          {:ok, body} -> module_records(name, body, file)
          :error -> []
        end

      :error ->
        []
    end
  end

  defp process_statement(_other, _prefix, _file), do: []

  defp module_records(name, body, file) do
    body_statements = statements(body)

    record = %{
      name: name,
      schema?: schema_module?(body_statements),
      aliases: alias_map(body_statements),
      associations: collect_associations(body, name, file)
    }

    nested = process_statements(body_statements, name, file)
    [record | nested]
  end

  defp module_name("defimpl", protocol_ast, opts, prefix) do
    target =
      case option(opts, :for, "for") do
        {:ok, for_ast} -> alias_name(for_ast, nil)
        :error -> if prefix, do: {:ok, prefix}, else: :error
      end

    with {:ok, protocol} <- alias_name(protocol_ast, nil),
         {:ok, impl} <- target do
      {:ok, protocol <> "." <> impl}
    end
  end

  defp module_name(_call, name_ast, _opts, prefix), do: alias_name(name_ast, prefix)

  defp alias_name({:__aliases__, _meta, parts}, prefix) do
    if Enum.all?(parts, &is_binary/1) do
      {:ok, Enum.join(List.wrap(prefix) ++ parts, ".")}
    else
      :error
    end
  end

  defp alias_name(_other, _prefix), do: :error

  defp options(args), do: args |> Enum.filter(&is_list/1) |> Enum.concat()

  defp option(opts, atom_key, string_key) do
    case Enum.find(opts, &match?({key, _value} when key == atom_key or key == string_key, &1)) do
      {_key, value} -> {:ok, value}
      nil -> :error
    end
  end

  defp schema_module?(body_statements) do
    Enum.any?(body_statements, &schema_statement?/1)
  end

  defp schema_statement?({"use", _, [{:__aliases__, _, ["Ecto", "Schema"]} | _rest]}), do: true

  defp schema_statement?({"schema", _, [_source, second]}) when is_list(second) do
    do_block?(second)
  end

  defp schema_statement?({"embedded_schema", _, [first]}) when is_list(first) do
    do_block?(first)
  end

  defp schema_statement?(_other), do: false

  defp do_block?(list) do
    Enum.any?(list, fn
      {:do, _value} -> true
      {"do", _value} -> true
      _other -> false
    end)
  end

  defp alias_map(body_statements) do
    Enum.reduce(body_statements, %{}, fn statement, acc ->
      case alias_entry(statement) do
        {:ok, key, full} -> Map.put(acc, key, full)
        :error -> acc
      end
    end)
  end

  defp alias_entry({"alias", _, [{:__aliases__, _, parts} | rest]}) when is_list(parts) do
    if Enum.all?(parts, &is_binary/1) do
      full = Enum.join(parts, ".")
      key = alias_key(rest, parts)
      {:ok, key, full}
    else
      :error
    end
  end

  defp alias_entry(_other), do: :error

  defp alias_key(rest, parts) do
    opts = rest |> Enum.filter(&is_list/1) |> Enum.concat()

    case Enum.find(opts, &match?({key, _value} when key == "as" or key == :as, &1)) do
      {_key, {:__aliases__, _, [name]}} when is_binary(name) -> name
      _other -> List.last(parts)
    end
  end

  defp collect_associations(body, module, file) do
    body
    |> walk([])
    |> Enum.reverse()
    |> Enum.flat_map(fn assoc -> association_records(assoc, module, file) end)
  end

  defp walk(node, acc) when is_tuple(node) do
    cond do
      module_node?(node) ->
        acc

      association_node?(node) ->
        Enum.reduce(elem(node, 2), [node | acc], fn arg, inner -> walk(arg, inner) end)

      true ->
        walk_tuple(node, acc)
    end
  end

  defp walk(list, acc) when is_list(list) do
    Enum.reduce(list, acc, fn item, inner -> walk(item, inner) end)
  end

  defp walk(_other, acc), do: acc

  defp walk_tuple(node, acc) do
    node
    |> Tuple.to_list()
    |> Enum.reduce(acc, fn item, inner -> walk(item, inner) end)
  end

  defp module_node?({call, _meta, _args}) when is_map_key(@module_kinds, call), do: true
  defp module_node?(_other), do: false

  defp association_node?({call, _meta, args}) when call in @assoc_kinds and is_list(args) do
    match?([name | _rest] when is_binary(name), args)
  end

  defp association_node?(_other), do: false

  defp association_records({call, meta, args}, module, file) do
    [name | rest] = args
    line = if is_list(meta), do: meta[:line] || 1, else: 1

    base = %{
      call: call,
      name: name,
      line: line,
      file: file,
      module: module,
      kind: nil,
      chain: nil,
      target: nil
    }

    case through_chain(rest) do
      {:through, chain} ->
        [%{base | kind: :through, chain: chain, target: nil}]

      :no_through ->
        case target_alias(rest) do
          {:ok, target} ->
            [%{base | kind: :direct, chain: nil, target: target}]

          :error ->
            [
              %{
                base
                | kind: :invalid,
                  chain: nil,
                  target: nil
              }
            ]
        end

      :invalid_through ->
        [%{base | kind: :invalid, chain: nil, target: nil}]
    end
  end

  defp through_chain(args) do
    opts = Enum.find(args, &keyword_list?/1)

    case opts && Enum.find(opts, &match?({key, _value} when key == "through", &1)) do
      nil -> :no_through
      {_key, value} -> validate_chain(value)
    end
  end

  defp validate_chain(value) when is_list(value) and value != [] do
    if Enum.all?(value, &is_binary/1), do: {:through, value}, else: :invalid_through
  end

  defp validate_chain(_value), do: :invalid_through

  defp keyword_list?(arg) when is_list(arg) do
    arg != [] and
      Enum.all?(arg, fn
        {key, _value} when is_binary(key) -> true
        _other -> false
      end)
  end

  defp keyword_list?(_other), do: false

  defp target_alias(args) do
    Enum.find_value(args, :error, fn
      {:__aliases__, _meta, parts} = _node when is_list(parts) ->
        if Enum.all?(parts, &is_binary/1), do: {:ok, Enum.join(parts, ".")}, else: nil

      _other ->
        nil
    end)
  end

  defp resolve_all(by_name, unit_names) do
    ctx = context(by_name, unit_names)

    by_name
    |> schema_associations()
    |> Enum.reduce({[], []}, fn assoc, {edges, unresolved} ->
      case resolve_association(assoc, ctx) do
        {:ok, edge} -> {[edge | edges], unresolved}
        {:error, record} -> {edges, [record | unresolved]}
      end
    end)
  end

  defp context(by_name, unit_names) do
    %{
      units: unit_names,
      schemas: schema_names(by_name),
      aliases: alias_maps(by_name),
      assoc_map: association_map(by_name)
    }
  end

  defp schema_names(by_name) do
    for {name, records} <- by_name,
        Enum.any?(records, & &1.schema?),
        into: MapSet.new(),
        do: name
  end

  defp alias_maps(by_name) do
    Map.new(by_name, fn {name, records} ->
      {name, Enum.reduce(records, %{}, fn record, acc -> Map.merge(acc, record.aliases) end)}
    end)
  end

  defp association_map(by_name) do
    schemas = schema_names(by_name)

    for {name, records} <- by_name,
        MapSet.member?(schemas, name),
        record <- records,
        assoc <- record.associations,
        assoc.kind in [:direct, :through],
        into: %{},
        do: {{name, assoc.name}, assoc}
  end

  defp schema_associations(by_name) do
    schemas = schema_names(by_name)

    for {name, records} <- by_name,
        MapSet.member?(schemas, name),
        record <- records,
        assoc <- record.associations,
        do: assoc
  end

  defp resolve_association(%{kind: :invalid} = assoc, _ctx) do
    {:error,
     unresolved_record(
       assoc,
       "#{assoc.module}.#{assoc.name}",
       "association target is not a module alias"
     )}
  end

  defp resolve_association(%{kind: :direct} = assoc, ctx) do
    case resolve_target_module(assoc, ctx) do
      {:ok, target} -> schema_edge_or_error(assoc, target, ctx)
      {:error, _ref, _reason} = error -> direct_error(assoc, error)
    end
  end

  defp resolve_association(%{kind: :through} = assoc, ctx) do
    case resolve_chain(assoc.module, assoc.chain, MapSet.new(), ctx) do
      {:ok, target} -> schema_edge_or_error(assoc, target, ctx)
      {:error, ref, reason} -> {:error, unresolved_record(assoc, ref, reason)}
    end
  end

  defp direct_error(assoc, {:error, _ref, reason}) do
    {:error, unresolved_record(assoc, assoc.target, reason)}
  end

  defp schema_edge_or_error(assoc, target, ctx) do
    if MapSet.member?(ctx.schemas, target) do
      {:ok, edge_record(assoc, target)}
    else
      {:error, unresolved_record(assoc, target, "association target is not an Ecto schema")}
    end
  end

  defp resolve_target_module(assoc, ctx) do
    case Enum.find(candidates(assoc, ctx), &MapSet.member?(ctx.units, &1)) do
      nil -> {:error, assoc.target, "association target module not found in the recorded units"}
      target -> {:ok, target}
    end
  end

  defp candidates(assoc, ctx) do
    aliases = Map.get(ctx.aliases, assoc.module, %{})
    [first | rest] = String.split(assoc.target, ".")

    case Map.fetch(aliases, first) do
      {:ok, full} ->
        [Enum.join([full | rest], ".")]

      :error ->
        if String.contains?(assoc.target, ".") do
          [assoc.target]
        else
          [assoc.target, "#{assoc.module}.#{assoc.target}"]
        end
    end
  end

  defp resolve_chain(_current, [], _visited, _ctx),
    do: {:error, "", "through association not found"}

  defp resolve_chain(current, [name | rest], visited, ctx) do
    pair = {current, name}

    if MapSet.member?(visited, pair) do
      {:error, "#{current}.#{name}", "through association cycle"}
    else
      follow_step(current, name, rest, MapSet.put(visited, pair), ctx)
    end
  end

  defp follow_step(current, name, rest, visited, ctx) do
    case Map.fetch(ctx.assoc_map, {current, name}) do
      :error -> {:error, "#{current}.#{name}", "through association not found"}
      {:ok, %{kind: :direct} = assoc} -> follow_direct(assoc, rest, visited, ctx)
      {:ok, %{kind: :through} = assoc} -> follow_through(assoc, rest, visited, ctx)
      {:ok, _other} -> {:error, "#{current}.#{name}", "through association not found"}
    end
  end

  defp follow_direct(assoc, rest, visited, ctx) do
    case resolve_target_module(assoc, ctx) do
      {:ok, target} -> continue_chain(target, rest, visited, ctx)
      {:error, _ref, _reason} = error -> error
    end
  end

  defp follow_through(assoc, rest, visited, ctx) do
    case resolve_chain(assoc.module, assoc.chain, visited, ctx) do
      {:ok, target} -> continue_chain(target, rest, visited, ctx)
      {:error, _ref, _reason} = error -> error
    end
  end

  defp continue_chain(target, [], _visited, _ctx), do: {:ok, target}
  defp continue_chain(target, rest, visited, ctx), do: resolve_chain(target, rest, visited, ctx)

  defp edge_record(assoc, target) do
    %{
      "record" => "edge",
      "kind" => "ecto_" <> assoc.call,
      "from_unit" => assoc.module,
      "from_symbol" => %{"name" => assoc.name, "arity" => nil},
      "to_unit" => target,
      "to_symbol" => nil,
      "file" => assoc.file,
      "line" => assoc.line
    }
  end

  defp unresolved_record(assoc, ref, reason) do
    %{
      "record" => "unresolved",
      "phase" => "ecto",
      "file" => assoc.file,
      "line" => assoc.line,
      "ref" => ref,
      "reason" => reason
    }
  end

  defp dedupe_edges(edges) do
    edges
    |> Enum.group_by(&{&1["kind"], &1["from_unit"], &1["from_symbol"], &1["to_unit"], &1["file"]})
    |> Enum.map(fn {_key, group} -> Enum.min_by(group, & &1["line"]) end)
    |> Enum.sort_by(&{&1["from_unit"], &1["to_unit"], &1["file"], &1["line"], &1["kind"]})
  end
end
