defmodule FactsExtractor.Source do
  @moduledoc false

  @def_kinds ["def", "defp", "defmacro", "defmacrop"]
  @public_kinds ["def", "defmacro"]
  @module_kinds %{"defmodule" => "module", "defprotocol" => "protocol", "defimpl" => "impl"}

  def collect(cwd, internal), do: read_groups(cwd, internal["groups"], &group_files/1, "source")

  # The modules of the project's own test files, marked with the attribute
  # `test`. A test module never merges into a recorded unit of the same name.
  def collect_tests(cwd, internal, recorded) do
    own = Enum.reject(internal["groups"], & &1["external"])
    {units, symbols, unresolved} = read_groups(cwd, own, &test_files/1, "tests")
    files = Map.new(recorded, &{&1["name"], &1["file"]})
    {taken, units} = Enum.split_with(units, &is_map_key(files, &1["name"]))
    names = MapSet.new(units, & &1["name"])

    clashes =
      for unit <- taken, files[unit["name"]] != unit["file"] do
        %{
          "record" => "unresolved",
          "phase" => "tests",
          "ref" => unit["name"],
          "reason" => "a module of the project already has this name",
          "file" => unit["file"],
          "line" => unit["line"]
        }
      end

    {Enum.map(units, &Map.put(&1, "attributes", %{"test" => true})),
     Enum.filter(symbols, &MapSet.member?(names, &1["unit"])), unresolved ++ clashes}
  end

  defp read_groups(cwd, groups, files_fun, phase) do
    initial = %{units: [], symbols: [], unresolved: [], phase: phase}

    acc =
      groups
      |> Enum.sort_by(& &1["name"])
      |> Enum.flat_map(fn group -> Enum.map(files_fun.(group), &{group["name"], &1}) end)
      |> Enum.reduce(initial, fn {group, path}, acc -> read_file(cwd, group, path, acc) end)

    units = merge(Enum.reverse(acc.units), & &1["name"], &merge_unit/2)
    symbols = merge(Enum.reverse(acc.symbols), &symbol_key/1, &merge_symbol/2)
    {units, symbols, acc.unresolved |> Enum.reverse() |> Enum.uniq()}
  end

  def group_files(group) do
    (group["elixirc_paths"] || ["lib"])
    |> Enum.flat_map(fn path ->
      Path.wildcard(Path.join(Path.expand(path, group["dir"]), "**/*.ex"))
    end)
    |> Enum.sort()
  end

  defp test_files(group) do
    group["test_paths"]
    |> Enum.flat_map(&Path.wildcard(Path.join(Path.expand(&1, group["dir"]), "**/*.{ex,exs}")))
    |> Enum.uniq()
    |> Enum.sort()
  end

  defp read_file(cwd, group, path, acc) do
    file = Path.relative_to(path, cwd)
    content = File.read!(path)
    options = [static_atoms_encoder: fn token, _meta -> {:ok, token} end, token_metadata: true]

    case Code.string_to_quoted(content, options) do
      {:ok, ast} ->
        lines = List.to_tuple(String.split(content, "\n"))
        ctx = %{group: group, file: file, lines: lines, prefix: nil}
        ast |> forms() |> Enum.reduce(acc, &module_statement(&1, ctx, &2))

      {:error, {meta, message, token}} ->
        record = parse_error(acc.phase, file, meta, message, token)
        %{acc | unresolved: [record | acc.unresolved]}
    end
  end

  defp parse_error(phase, file, meta, message, token) do
    text = message_text(message) <> to_string(token)

    %{
      "record" => "unresolved",
      "phase" => phase,
      "ref" => file,
      "reason" => "cannot parse: " <> hd(String.split(text, "\n")),
      "file" => file,
      "line" => meta[:line]
    }
  end

  defp message_text({prefix, suffix}), do: prefix <> suffix
  defp message_text(message), do: to_string(message)

  # The definitions and attributes that belong to the enclosing module, in source
  # order, also below `if`, `for` and any other call. A `quote` holds code of
  # another module, and the body of a definition or a nested module is its own.
  defp forms({call, _meta, args} = node)
       when is_list(args) and
              (call == :@ or call in @def_kinds or is_map_key(@module_kinds, call)),
       do: [node]

  defp forms({"quote", _meta, args}) when is_list(args), do: []
  defp forms({call, _meta, args}) when is_list(args), do: forms(call) ++ forms(args)
  defp forms({left, right}), do: forms(left) ++ forms(right)
  defp forms(list) when is_list(list), do: Enum.flat_map(list, &forms/1)
  defp forms(_other), do: []

  defp module_statement({call, meta, [name_ast | rest]} = node, ctx, acc)
       when is_map_key(@module_kinds, call) do
    opts = options(rest)

    case {module_names(call, name_ast, opts, ctx.prefix), option(opts, :do, "do")} do
      {{:ok, names}, {:ok, body}} ->
        Enum.reduce(names, acc, &module_form(@module_kinds[call], &1, meta, node, body, ctx, &2))

      {:error, {:ok, _body}} ->
        add_unresolved(acc, node, ctx, "module name is computed at compile time")

      {_names, :error} ->
        acc
    end
  end

  defp module_statement(_other, _ctx, acc), do: acc

  # One `defimpl` with a list in `:for` defines one module per type.
  defp module_names("defimpl", protocol_ast, opts, prefix) do
    targets =
      case option(opts, :for, "for") do
        {:ok, for_ast} -> for_ast |> List.wrap() |> Enum.map(&full_name(&1, prefix))
        :error -> [if(prefix, do: {:ok, prefix}, else: :error)]
      end

    with {:ok, protocol} <- full_name(protocol_ast, prefix),
         false <- :error in targets do
      {:ok, Enum.map(targets, fn {:ok, target} -> protocol <> "." <> target end)}
    else
      _unknown -> :error
    end
  end

  defp module_names(_call, name_ast, _opts, prefix) do
    with {:ok, name} <- full_name(name_ast, prefix) do
      {:ok, [if(prefix && nested?(name_ast), do: prefix <> "." <> name, else: name)]}
    end
  end

  # `defmodule Inner` is nested in the enclosing module; `__MODULE__.Inner` and
  # an Erlang-style `:inner` already name the whole module.
  defp nested?({:__aliases__, _meta, [first | _rest]}), do: is_binary(first)
  defp nested?(_other), do: false

  defp full_name({"__MODULE__", _meta, nil}, module) when is_binary(module), do: {:ok, module}

  defp full_name({:__aliases__, meta, [{"__MODULE__", _, nil} | rest]}, module)
       when is_binary(module),
       do: full_name({:__aliases__, meta, [module | rest]}, module)

  defp full_name({:__aliases__, _meta, parts}, _module) do
    if Enum.all?(parts, &is_binary/1), do: {:ok, Enum.join(parts, ".")}, else: :error
  end

  defp full_name(name, _module) when is_binary(name), do: {:ok, name}
  defp full_name(_other, _module), do: :error

  defp add_unresolved(acc, {_call, meta, _args}, ctx, reason) do
    record = %{
      "record" => "unresolved",
      "phase" => acc.phase,
      "ref" => ctx.lines |> elem(meta[:line] - 1) |> String.trim(),
      "reason" => reason,
      "file" => ctx.file,
      "line" => meta[:line]
    }

    %{acc | unresolved: [record | acc.unresolved]}
  end

  defp options(args), do: args |> Enum.filter(&is_list/1) |> Enum.concat()

  defp option(opts, atom_key, string_key) do
    case Enum.find(opts, &match?({key, _value} when key == atom_key or key == string_key, &1)) do
      {_key, value} -> {:ok, value}
      nil -> :error
    end
  end

  defp module_form(kind, name, meta, node, body, ctx, acc) do
    body_forms = forms(body)
    inner = %{ctx | prefix: name}
    first = meta[:line]

    unit = %{
      "record" => "unit",
      "name" => name,
      "kind" => kind,
      "group" => ctx.group,
      "file" => ctx.file,
      "line" => first,
      "loc" => loc(ctx.lines, first, end_line(node)),
      "documented" => Enum.any?(body_forms, &moduledoc?/1),
      "attributes" => %{}
    }

    acc = %{acc | units: [unit | acc.units]}
    acc = Enum.reduce(body_forms, acc, &module_statement(&1, inner, &2))
    {groups, unnamed} = definitions(body_forms, kind)
    symbols = Enum.flat_map(groups, &symbols(&1, inner))
    acc = %{acc | symbols: Enum.reverse(symbols) ++ acc.symbols}

    Enum.reduce(
      unnamed,
      acc,
      &add_unresolved(&2, &1, inner, "definition name is computed at compile time")
    )
  end

  defp moduledoc?({:@, _meta, [{"moduledoc", _attr_meta, [value]}]}), do: doc_text?(value)
  defp moduledoc?(_other), do: false

  # A sigil, an interpolated string or a call is documentation too. A keyword
  # list holds only metadata, such as `since:`.
  defp doc_text?(value), do: value not in [false, nil] and not is_list(value)

  defp definitions(body_forms, module_kind) do
    initial = %{
      module_kind: module_kind,
      doc: false,
      spec: false,
      impl: false,
      order: [],
      groups: %{},
      unnamed: []
    }

    state = Enum.reduce(body_forms, initial, &scan/2)
    {Enum.map(Enum.reverse(state.order), &state.groups[&1]), Enum.reverse(state.unnamed)}
  end

  defp scan({:@, _meta, [{"doc", _attr_meta, [value]}]}, state) do
    if is_list(value), do: state, else: %{state | doc: doc_text?(value)}
  end

  defp scan({:@, _meta, [{"spec", _attr_meta, _args}]}, state), do: %{state | spec: true}

  defp scan({:@, _meta, [{"impl", _attr_meta, [value]}]}, state),
    do: %{state | impl: value not in [false, nil]}

  defp scan({kind, _meta, [head | _rest]} = node, state) when kind in @def_kinds do
    state =
      case call_of(head) do
        {:ok, name, params} -> add_clause(state, {name, kind}, params, node)
        :error -> %{state | unnamed: [node | state.unnamed]}
      end

    %{state | doc: false, spec: false, impl: false}
  end

  defp scan(_other, state), do: state

  defp call_of({:when, _meta, [call | _guards]}), do: call_of(call)

  # `def unquote(name)` and `def unquote(name)(args)`: the name is not in the source.
  defp call_of({"unquote", _meta, _args}), do: :error

  defp call_of({name, _meta, params}) when is_binary(name) and is_list(params),
    do: {:ok, name, params}

  # The parser keeps the name of an operator, such as `+`, as an atom.
  defp call_of({name, _meta, params}) when is_atom(name) and is_list(params),
    do: {:ok, Atom.to_string(name), params}

  defp call_of({name, _meta, nil}) when is_binary(name), do: {:ok, name, []}
  defp call_of(_other), do: :error

  defp add_clause(state, key, params, node) do
    groups =
      case state.groups do
        %{^key => group} ->
          Map.put(state.groups, key, %{group | nodes: group.nodes ++ [node]})

        _missing ->
          group = %{
            key: key,
            params: params,
            nodes: [node],
            documented: state.doc or callback?(state, key),
            specced: state.spec or callback?(state, key)
          }

          Map.put(state.groups, key, group)
      end

    order = if Map.has_key?(state.groups, key), do: state.order, else: [key | state.order]
    %{state | groups: groups, order: order}
  end

  # A callback is documented and typed by its behaviour or its protocol.
  defp callback?(%{impl: true}, _key), do: true

  defp callback?(%{module_kind: module_kind}, {_name, kind}),
    do: {module_kind, kind} == {"impl", "def"}

  defp symbols(group, ctx) do
    {name, kind} = group.key
    total = length(group.params)
    required = Enum.count(group.params, &(not default_param?(&1)))
    line_start = group.nodes |> Enum.map(&start_line/1) |> Enum.min()
    line_end = group.nodes |> Enum.map(&end_line/1) |> Enum.max()
    loc = Enum.sum(Enum.map(group.nodes, &loc(ctx.lines, start_line(&1), end_line(&1))))
    complexity = 1 + Enum.sum(Enum.map(group.nodes, &decisions/1))

    for arity <- required..total//1 do
      %{
        "record" => "symbol",
        "unit" => ctx.prefix,
        "name" => name,
        "arity" => arity,
        "kind" => kind,
        "public" => kind in @public_kinds,
        "file" => ctx.file,
        "line_start" => line_start,
        "line_end" => line_end,
        "loc" => loc,
        "complexity" => complexity,
        "documented" => group.documented,
        "specced" => group.specced
      }
    end
  end

  defp default_param?({:\\, _meta, _args}), do: true
  defp default_param?(_param), do: false

  defp start_line({_name, meta, _args}), do: meta[:line]

  defp end_line(node) do
    {_node, max} =
      Macro.prewalk(node, 0, fn
        {_name, meta, _args} = current, max when is_list(meta) -> {current, max_line(meta, max)}
        current, max -> {current, max}
      end)

    max
  end

  defp max_line(meta, max) do
    [meta, meta[:end], meta[:closing], meta[:end_of_expression]]
    |> Enum.map(fn keywords -> if is_list(keywords), do: keywords[:line], else: nil end)
    |> Enum.reject(&is_nil/1)
    |> Enum.reduce(max, &Kernel.max/2)
  end

  defp loc(lines, first, last) do
    Enum.count(first..last//1, fn number ->
      line = String.trim(elem(lines, number - 1))
      line != "" and not String.starts_with?(line, "#")
    end)
  end

  defp decisions(node) do
    {_node, count} =
      Macro.prewalk(node, 0, fn current, count -> {current, count + decision(current)} end)

    count
  end

  # Without arguments, `for` in `@for` or `case` used as a variable is only a name.
  defp decision({name, _meta, args}) when is_binary(name) and not is_list(args), do: 0
  defp decision({call, _meta, _args}) when call in ["if", "unless"], do: 1
  defp decision({op, _meta, [_left, _right]}) when op in [:&&, :||, :and, :or], do: 1
  defp decision({call, _meta, args}) when call in ["case", "cond"], do: clauses(args, :do, "do")
  defp decision({"with", _meta, args}), do: clauses(args, :else, "else")
  defp decision({"for", _meta, args}), do: Enum.count(args, &filter?/1)
  defp decision({:fn, _meta, fn_clauses}), do: max(length(fn_clauses) - 1, 0)

  defp decision({kind, _meta, [_head | rest]}) when kind in @def_kinds do
    clauses(rest, :rescue, "rescue") + clauses(rest, :catch, "catch")
  end

  defp decision(_node), do: 0

  defp clauses(args, atom_key, string_key) do
    case option(options(args), atom_key, string_key) do
      {:ok, list} when is_list(list) -> length(list)
      _other -> 0
    end
  end

  defp filter?({:<-, _meta, _args}), do: false
  defp filter?({:<<>>, _meta, _args}), do: false
  defp filter?(arg), do: not is_list(arg)

  defp symbol_key(record) do
    {record["unit"], record["name"], record["arity"], record["kind"]}
  end

  defp merge(records, key_fun, merge_fun) do
    records
    |> Enum.group_by(key_fun)
    |> Enum.map(fn {_key, [first | rest]} -> Enum.reduce(rest, first, &merge_fun.(&2, &1)) end)
  end

  defp merge_unit(kept, other) do
    same_file = kept["file"] == other["file"]

    %{
      kept
      | "file" => if(same_file, do: kept["file"], else: nil),
        "line" => if(same_file, do: kept["line"], else: nil),
        "loc" => kept["loc"] + other["loc"],
        "documented" => kept["documented"] or other["documented"]
    }
  end

  defp merge_symbol(kept, other) do
    %{
      kept
      | "loc" => kept["loc"] + other["loc"],
        "complexity" => kept["complexity"] + other["complexity"],
        "documented" => kept["documented"] or other["documented"],
        "specced" => kept["specced"] or other["specced"]
    }
  end
end
