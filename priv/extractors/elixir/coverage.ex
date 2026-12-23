defmodule FactsExtractor.Coverage do
  @moduledoc false

  # `:cover` adds up the calls of a module that several files cover.
  def collect(paths, units, symbols) do
    Mix.ensure_application!(:tools)

    case start_cover() do
      :ok ->
        result = import_and_analyse(paths, units, symbols)
        _ = :cover.stop()
        result

      {:error, message} ->
        {:error, message}
    end
  end

  defp start_cover do
    case :cover.start() do
      {:ok, _pid} -> :ok
      {:error, {:already_started, _pid}} -> :ok
      other -> {:error, "Cannot start :cover: #{inspect(other)}."}
    end
  end

  defp import_and_analyse(paths, units, symbols) do
    with :ok <- import_files(paths) do
      unit_names = MapSet.new(units, & &1["name"])

      :cover.imported_modules()
      |> Enum.map(&module_name/1)
      |> Enum.sort()
      |> Enum.reduce_while({:ok, {[], []}}, &add_module(&1, &2, unit_names, symbols))
      |> sort_result()
    end
  end

  defp add_module(name, {:ok, {coverage, unresolved}}, unit_names, symbols) do
    if MapSet.member?(unit_names, name) do
      name |> analyse(symbols) |> continue_with(coverage, unresolved)
    else
      {:cont, {:ok, {coverage, [missing_unit(name) | unresolved]}}}
    end
  end

  defp continue_with({:ok, rows}, coverage, unresolved),
    do: {:cont, {:ok, {rows ++ coverage, unresolved}}}

  defp continue_with({:error, message}, _coverage, _unresolved), do: {:halt, {:error, message}}

  defp import_files([]), do: :ok

  defp import_files([path | rest]) do
    with :ok <- import_file(path), do: import_files(rest)
  end

  defp import_file(path) do
    case :cover.import(String.to_charlist(path)) do
      :ok -> :ok
      {:error, reason} -> {:error, "Cannot read coverage file #{path}: #{inspect(reason)}."}
    end
  catch
    :exit, _reason -> {:error, "Cannot read coverage file #{path}: it is not Erlang cover data."}
  end

  defp module_name(module) do
    module |> Atom.to_string() |> String.replace_prefix("Elixir.", "")
  end

  defp analyse(name, symbols) do
    module = Enum.find(:cover.imported_modules(), &(module_name(&1) == name))

    case :cover.analyse(module, :calls, :line) do
      {:ok, entries} ->
        lines = line_counts(entries)
        unit_row = row(name, nil, Map.to_list(lines))
        {:ok, [unit_row | symbol_rows(name, symbols, lines)]}

      {:error, reason} ->
        {:error, "Cannot analyse coverage for #{name}: #{inspect(reason)}."}
    end
  end

  defp line_counts(entries) do
    Enum.reduce(entries, %{}, fn {{_module, line}, calls}, acc ->
      if is_integer(line) and line > 0 do
        Map.update(acc, line, calls, &max(&1, calls))
      else
        acc
      end
    end)
  end

  defp symbol_rows(name, symbols, lines) do
    for symbol <- symbols,
        symbol["unit"] == name,
        span =
          Enum.filter(lines, fn {line, _calls} ->
            line in symbol["line_start"]..symbol["line_end"]//1
          end),
        span != [] do
      row(
        name,
        %{"name" => symbol["name"], "arity" => symbol["arity"], "kind" => symbol["kind"]},
        span
      )
    end
  end

  defp row(name, symbol, line_calls) do
    %{
      "record" => "coverage",
      "unit" => name,
      "symbol" => symbol,
      "covered_lines" => Enum.count(line_calls, fn {_line, calls} -> calls > 0 end),
      "relevant_lines" => length(line_calls)
    }
  end

  defp missing_unit(name) do
    %{
      "record" => "unresolved",
      "phase" => "coverage",
      "file" => nil,
      "line" => nil,
      "ref" => name,
      "reason" => "module not found in the recorded units"
    }
  end

  defp sort_result({:ok, {coverage, unresolved}}) do
    {:ok, {Enum.sort_by(coverage, &coverage_key/1), Enum.sort_by(unresolved, & &1["ref"])}}
  end

  defp sort_result({:error, message}), do: {:error, message}

  defp coverage_key(%{"unit" => unit, "symbol" => nil}), do: {unit, "", -1, ""}

  defp coverage_key(%{"unit" => unit, "symbol" => s}),
    do: {unit, s["name"], s["arity"] || -1, s["kind"]}
end
