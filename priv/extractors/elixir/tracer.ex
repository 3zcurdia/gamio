defmodule FactsExtractor.Xref.Tracer do
  @moduledoc false

  def trace(event, env) do
    with pid when is_pid(pid) <- :persistent_term.get({FactsExtractor.Xref, :collector}, nil),
         true <- env.module != nil and is_atom(env.module),
         {kind, meta, module, symbol} when is_atom(module) <- classify(event, env) do
      send(pid, {:gamio_xref_event, event_map(kind, meta, module, symbol, env)})
    end

    :ok
  end

  defp event_map(kind, meta, module, symbol, env) do
    %{
      kind: kind,
      from_unit: name(env.module),
      to_unit: name(module),
      to_symbol: symbol,
      file: to_string(env.file),
      line: line(meta) || env.line || 1
    }
  end

  defp classify({:remote_function, meta, module, :behaviour_info, 1}, %{function: function})
       when meta == [] or function == {:__info__, 1},
       do: {"behaviour", meta, module, nil}

  defp classify({:remote_function, meta, module, name, arity}, _env),
    do: {"remote_call", meta, module, symbol(name, arity)}

  defp classify({:imported_function, meta, module, name, arity}, _env),
    do: {"remote_call", meta, module, symbol(name, arity)}

  defp classify({:remote_macro, meta, module, name, arity}, _env),
    do: {"macro", meta, module, symbol(name, arity)}

  defp classify({:imported_macro, meta, module, name, arity}, _env),
    do: {"macro", meta, module, symbol(name, arity)}

  defp classify({:import, meta, module, _opts}, _env), do: {"import", meta, module, nil}
  defp classify({:alias, meta, module, _as, _opts}, _env), do: {"alias", meta, module, nil}
  defp classify({:alias_reference, meta, module}, _env), do: {"reference", meta, module, nil}
  defp classify({:require, meta, module, _opts}, _env), do: {"require", meta, module, nil}
  defp classify({:struct_expansion, meta, module, _keys}, _env), do: {"struct", meta, module, nil}
  defp classify(_event, _env), do: :ignore

  defp symbol(name, arity), do: %{"name" => Atom.to_string(name), "arity" => arity}

  defp name(module), do: module |> Atom.to_string() |> String.replace_prefix("Elixir.", "")

  defp line(meta) do
    if Keyword.keyword?(meta), do: Keyword.get(meta, :line), else: nil
  end
end
