defmodule FactsExtractor.Xref do
  @moduledoc false

  alias FactsExtractor.Facts

  @kinds [
    {"alias", false, "an alias of another module; an alias alone creates no dependency"},
    {"behaviour", true, "a behaviour implemented by a module"},
    {"import", true, "an imported module"},
    {"macro", true, "a macro call from another module"},
    {"remote_call", false, "a call to a function in another module"},
    {"require", true, "a required module"},
    {"struct", true, "a struct expansion of another module"}
  ]

  @collector {__MODULE__, :collector}
  @compile_args ["--force", "--return-errors", "--tracer", "FactsExtractor.Xref.Tracer"]

  def edge_kinds do
    for {name, compile_time, meaning} <- @kinds do
      %{
        "record" => "edge_kind",
        "name" => name,
        "compile_time" => compile_time,
        "meaning" => meaning
      }
    end
  end

  def collect(cwd, internal) do
    :persistent_term.put(@collector, self())
    result = Mix.Task.run("compile", @compile_args)
    events = drain([])
    :persistent_term.erase(@collector)

    if compiled?(result) do
      project = project_modules(internal)
      {:ok, events |> Enum.flat_map(&edge(&1, cwd, project)) |> Facts.references()}
    else
      {:error, failure(result)}
    end
  end

  def keep_recorded(edges, units) do
    names = MapSet.new(units, & &1["name"])

    {kept, dropped} =
      Enum.split_with(edges, fn edge ->
        MapSet.member?(names, edge["from_unit"]) and MapSet.member?(names, edge["to_unit"])
      end)

    {kept, Enum.map(dropped, &unresolved(&1, names))}
  end

  defp drain(events) do
    receive do
      {:gamio_xref_event, event} -> drain([event | events])
    after
      0 -> Enum.reverse(events)
    end
  end

  defp compiled?(result) when result in [:ok, :noop], do: true
  defp compiled?({status, _diagnostics}) when status in [:ok, :noop], do: true
  defp compiled?(_result), do: false

  defp failure({:error, diagnostics}) when is_list(diagnostics) do
    "Recompiling the project failed: " <> Enum.map_join(diagnostics, "; ", &message/1) <> "."
  end

  defp failure(result), do: "Recompiling the project failed: " <> inspect(result) <> "."

  defp message(%{message: text}), do: text |> IO.chardata_to_string() |> String.trim()
  defp message(other), do: inspect(other)

  defp edge(%{from_unit: same, to_unit: same}, _cwd, _project), do: []

  defp edge(event, cwd, project) do
    if MapSet.member?(project, event.from_unit) and MapSet.member?(project, event.to_unit) do
      [
        %{
          "record" => "edge",
          "kind" => event.kind,
          "from_unit" => event.from_unit,
          "from_symbol" => nil,
          "to_unit" => event.to_unit,
          "to_symbol" => event.to_symbol,
          "file" => Path.relative_to(event.file, cwd),
          "line" => event.line
        }
      ]
    else
      []
    end
  end

  defp unresolved(edge, names) do
    ref = if MapSet.member?(names, edge["to_unit"]), do: edge["from_unit"], else: edge["to_unit"]

    %{
      "record" => "unresolved",
      "phase" => "xref",
      "ref" => ref,
      "reason" => "module not found in the recorded units",
      "file" => edge["file"],
      "line" => edge["line"]
    }
  end

  defp project_modules(internal) do
    build = Mix.Project.build_path()

    internal["groups"]
    |> Enum.flat_map(&Path.wildcard(Path.join([build, "lib", &1["name"], "ebin", "*.beam"])))
    |> MapSet.new(&(&1 |> Path.basename(".beam") |> String.replace_prefix("Elixir.", "")))
  end
end
