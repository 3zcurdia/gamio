defmodule FactsExtractor.Source do
  @moduledoc false

  @def_kinds ["def", "defp", "defmacro", "defmacrop"]
  @public_kinds ["def", "defmacro"]
  @module_kinds %{"defmodule" => "module", "defprotocol" => "protocol", "defimpl" => "impl"}

  def collect(cwd, internal) do
    initial = %{units: [], symbols: [], unresolved: []}

    acc =
      internal["groups"]
      |> Enum.sort_by(& &1["name"])
      |> Enum.flat_map(fn group -> Enum.map(group_files(group), &{group["name"], &1}) end)
      |> Enum.reduce(initial, fn {group, path}, acc -> read_file(cwd, group, path, acc) end)

    units = merge(Enum.reverse(acc.units), & &1["name"], &merge_unit/2)
    symbols = merge(Enum.reverse(acc.symbols), &symbol_key/1, &merge_symbol/2)
    {units, symbols, Enum.reverse(acc.unresolved)}
  end

  defp group_files(group) do
    (group["elixirc_paths"] || ["lib"])
    |> Enum.flat_map(fn path ->
      Path.wildcard(Path.join(Path.expand(path, group["dir"]), "**/*.ex"))
    end)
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
        Enum.reduce(statements(ast), acc, &top_statement(&1, ctx, &2))

      {:error, {meta, message, token}} ->
        record = parse_error(file, meta, message, token)
        %{acc | unresolved: [record | acc.unresolved]}
    end
  end

  defp parse_error(file, meta, message, token) do
    text = message_text(message) <> to_string(token)

    %{
      "record" => "unresolved",
      "phase" => "source",
      "ref" => file,
      "reason" => "cannot parse: " <> hd(String.split(text, "\n")),
      "file" => file,
      "line" => meta[:line]
    }
  end

  defp message_text({prefix, suffix}), do: prefix <> suffix
  defp message_text(message), do: to_string(message)

  defp statements(nil), do: []
  defp statements({:__block__, _meta, exprs}), do: exprs
  defp statements(expr), do: [expr]

  defp top_statement({call, meta, [name_ast | rest]} = node, ctx, acc)
       when is_map_key(@module_kinds, call) do
    opts = options(rest)

    with {:ok, name} <- module_name(call, name_ast, opts, ctx.prefix),
         {:ok, body} <- option(opts, :do, "do") do
      module_form(@module_kinds[call], name, meta, node, body, ctx, acc)
    else
      :error -> acc
    end
  end

  defp top_statement(_other, _ctx, acc), do: acc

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

  defp module_form(kind, name, meta, node, body, ctx, acc) do
    body_statements = statements(body)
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
      "documented" => Enum.any?(body_statements, &moduledoc?/1),
      "attributes" => %{}
    }

    acc = %{acc | units: [unit | acc.units]}
    acc = Enum.reduce(body_statements, acc, &top_statement(&1, inner, &2))
    symbols = body_statements |> definitions() |> Enum.flat_map(&symbols(&1, inner))
    %{acc | symbols: Enum.reverse(symbols) ++ acc.symbols}
  end

  defp moduledoc?({:@, _meta, [{"moduledoc", _attr_meta, [value]}]}), do: is_binary(value)
  defp moduledoc?(_other), do: false

  defp definitions(body_statements) do
    initial = %{pending_doc: false, pending_spec: false, order: [], groups: %{}}
    state = Enum.reduce(body_statements, initial, &scan/2)
    Enum.map(Enum.reverse(state.order), &state.groups[&1])
  end

  defp scan({:@, _meta, [{"doc", _attr_meta, [value]}]}, state) do
    cond do
      is_binary(value) -> %{state | pending_doc: true}
      value in [false, nil] -> %{state | pending_doc: false}
      true -> state
    end
  end

  defp scan({:@, _meta, [{"spec", _attr_meta, _args}]}, state), do: %{state | pending_spec: true}

  defp scan({kind, _meta, [head | _rest]} = node, state) when kind in @def_kinds do
    case call_of(head) do
      {:ok, name, params} -> add_clause(state, {name, kind}, params, node)
      :error -> state
    end
  end

  defp scan(_other, state), do: state

  defp call_of({:when, _meta, [call | _guards]}), do: call_of(call)

  defp call_of({name, _meta, params}) when is_binary(name) and is_list(params),
    do: {:ok, name, params}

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
            documented: state.pending_doc,
            specced: state.pending_spec
          }

          Map.put(state.groups, key, group)
      end

    order = if Map.has_key?(state.groups, key), do: state.order, else: [key | state.order]
    %{state | groups: groups, order: order, pending_doc: false, pending_spec: false}
  end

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

  defp decision({call, _meta, _args}) when call in ["if", "unless"], do: 1
  defp decision({op, _meta, [_left, _right]}) when op in [:&&, :||, :and, :or], do: 1
  defp decision({"case", _meta, [_subject | rest]}), do: clauses(rest, :do, "do")
  defp decision({"cond", _meta, args}), do: clauses(args, :do, "do")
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
