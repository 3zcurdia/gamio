defmodule FactsExtractor.Beam do
  @moduledoc false

  def beam_files(internal) do
    build = Mix.Project.build_path()

    internal["groups"]
    |> Enum.sort_by(& &1["name"])
    |> Enum.flat_map(fn group ->
      Path.join([build, "lib", group["name"], "ebin", "*.beam"])
      |> Path.wildcard()
      |> Enum.sort()
      |> Enum.map(&{group["name"], &1})
    end)
  end

  def collect(cwd, files, source_units) do
    initial = %{units: Map.new(source_units, &{&1["name"], &1}), seen: [], unresolved: []}

    acc =
      Enum.reduce(files, initial, fn {group, path}, acc -> read_beam(cwd, group, path, acc) end)

    {Map.values(acc.units), length(acc.seen), Enum.reverse(acc.unresolved)}
  end

  defp read_beam(cwd, group, path, acc) do
    case :beam_lib.chunks(String.to_charlist(path), [:attributes, :exports, :compile_info]) do
      {:ok, {module, chunks}} ->
        add_unit(cwd, group, path, module_name(module), chunks, acc)

      {:error, :beam_lib, reason} ->
        file = Path.relative_to(path, cwd)

        record = %{
          "record" => "unresolved",
          "phase" => "beam",
          "ref" => file,
          "reason" => "cannot read beam file: " <> inspect(reason),
          "file" => file,
          "line" => nil
        }

        %{acc | unresolved: [record | acc.unresolved]}
    end
  end

  defp add_unit(cwd, group, path, name, chunks, acc) do
    if name in acc.seen do
      acc
    else
      unit = beam_unit(cwd, group, path, name, chunks, Map.get(acc.units, name))
      %{acc | units: Map.put(acc.units, name, unit), seen: [name | acc.seen]}
    end
  end

  defp beam_unit(_cwd, _group, _path, _name, chunks, %{} = source_unit) do
    Map.put(source_unit, "attributes", attributes(chunks))
  end

  defp beam_unit(cwd, group, path, name, chunks, nil) do
    attributes = attributes(chunks)

    %{
      "record" => "unit",
      "name" => name,
      "kind" => if("__protocol__/1" in attributes["exports"], do: "protocol", else: "module"),
      "group" => group,
      "file" => source_file(chunks, cwd),
      "line" => nil,
      "loc" => 0,
      "documented" => documented?(path),
      "attributes" => attributes
    }
  end

  defp attributes(chunks) do
    exports =
      chunks[:exports]
      |> Enum.map(fn {name, arity} -> Atom.to_string(name) <> "/" <> Integer.to_string(arity) end)
      |> Enum.sort()

    behaviours =
      chunks[:attributes]
      |> Keyword.get_values(:behaviour)
      |> List.flatten()
      |> Enum.map(&module_name/1)
      |> Enum.sort()

    %{"behaviours" => behaviours, "exports" => exports, "struct" => "__struct__/0" in exports}
  end

  defp module_name(module) do
    module
    |> Atom.to_string()
    |> String.replace_prefix("Elixir.", "")
  end

  defp source_file(chunks, cwd) do
    case chunks[:compile_info][:source] do
      nil ->
        nil

      source ->
        relative = Path.relative_to(List.to_string(source), cwd)
        if Path.type(relative) == :relative, do: relative, else: nil
    end
  end

  defp documented?(path) do
    case Code.fetch_docs(path) do
      {:docs_v1, _anno, _language, _format, %{} = module_doc, _metadata, _docs} ->
        map_size(module_doc) > 0

      _other ->
        false
    end
  end
end
