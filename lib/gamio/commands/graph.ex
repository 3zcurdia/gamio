defmodule Gamio.Commands.Graph do
  @moduledoc """
  The `graph` command: part of one run's dependency graph as unit nodes and
  collapsed edges, or the graph between the run's groups, optionally with a
  dependency matrix, Mermaid text or a picture file.
  """

  alias Gamio.Commands.{Images, Options, Read}
  alias Gamio.{GroupGraph, Matrix, Selection}
  alias Gamio.Render.{Dot, MatrixText, Mermaid}

  @unit_options ["scope", "direction", "depth", "edge-kinds"]
  @matrix_cap 100

  @doc """
  Returns the scoped graph of the selected run.
  """
  @spec run([String.t()], map(), keyword()) :: {:ok, map()} | {:error, String.t()}
  def run(args, opts, adapters) do
    with {:ok, opts} <-
           Options.validate(
             opts,
             "graph",
             [
               "scope",
               "direction",
               "depth",
               "edge-kinds",
               "image",
               "include-tests",
               "language",
               "level",
               "limit",
               "matrix",
               "mermaid",
               "run",
               "db"
             ]
           ),
         :ok <- Read.no_args(args, "graph"),
         {:ok, level} <- level(opts),
         {:ok, limit} <- Read.bounded_positive(opts, "limit", 500, 5000),
         {:ok, selection} <- selection(level, opts),
         {:ok, format} <- image_format(opts),
         ctx = Read.context(opts, adapters),
         {:ok, run} <- Read.resolve_run(opts, adapters, ctx),
         {:ok, graph, drawing} <- read(level, selection, adapters[:store], ctx, run["id"]),
         matrix = if(Map.has_key?(opts, "matrix"), do: Matrix.build(drawing, @matrix_cap)),
         drawing = Map.update!(drawing, "edges", &Enum.take(&1, limit)),
         {:ok, image} <- image(format, opts, adapters, matrix, drawing) do
      data =
        graph
        |> Map.update!("edges", &Enum.take(&1, limit))
        |> Map.merge(%{"truncated" => graph["total"] > limit, "run_id" => run["id"]})
        |> put("image", image)
        |> put("matrix", matrix && Map.put(matrix, "text", MatrixText.render(matrix)))
        |> put("mermaid", if(Map.has_key?(opts, "mermaid"), do: Mermaid.graph(drawing)))

      {:ok, %{data: data, warnings: []}}
    end
  end

  defp put(data, _key, nil), do: data
  defp put(data, key, value), do: Map.put(data, key, value)

  defp image_format(%{"image" => file}), do: Images.format_of(file)
  defp image_format(_opts), do: {:ok, nil}

  defp image(nil, _opts, _adapters, _matrix, _drawing), do: {:ok, nil}

  defp image(format, opts, adapters, matrix, drawing) do
    source = if matrix, do: Dot.matrix(matrix), else: Dot.graph(drawing)
    Images.write(adapters, opts, opts["image"], format, source)
  end

  defp level(%{"level" => "group"} = opts) do
    case Enum.find(@unit_options, &Map.has_key?(opts, &1)) do
      nil -> {:ok, :group}
      name -> {:error, "Option --#{name} does not apply to --level group."}
    end
  end

  defp level(%{"level" => value}) when value != "unit",
    do: {:error, "Option --level expects unit or group."}

  defp level(_opts), do: {:ok, :unit}

  defp selection(:group, opts), do: {:ok, base(opts)}

  defp selection(:unit, opts) do
    with {:ok, scope} <- scope(opts["scope"]),
         {:ok, direction} <- direction(opts["direction"]),
         {:ok, depth} <- depth(opts["depth"], scope),
         {:ok, edge_kinds} <- edge_kinds(opts) do
      unit_options = %{scope: scope, direction: direction, depth: depth, edge_kinds: edge_kinds}
      {:ok, Map.merge(base(opts), unit_options)}
    end
  end

  defp base(opts),
    do: %{include_tests: Map.has_key?(opts, "include-tests"), language: opts["language"]}

  # Returns the graph of the answer and the same graph as the renderers read it,
  # both with every edge: the matrix needs them all, and `run/3` applies --limit.
  defp read(:unit, selection, store, ctx, run_id) do
    with {:ok, graph} <- store.graph(ctx, run_id, Map.put(selection, :limit, nil)) do
      {:ok, graph, graph}
    end
  end

  defp read(:group, selection, store, ctx, run_id) do
    with {:ok, snapshot} <- store.analysis_data(ctx, run_id) do
      %{"nodes" => nodes, "edges" => edges} =
        snapshot |> Selection.tests(selection.include_tests) |> GroupGraph.build()

      edges = Enum.filter(edges, &language?(&1, selection.language))

      graph = %{
        "nodes" => Enum.filter(nodes, &language?(&1, selection.language)),
        "edges" => edges,
        "total" => length(edges)
      }

      {:ok, graph, GroupGraph.to_render(graph)}
    end
  end

  defp language?(_row, nil), do: true
  defp language?(row, language), do: row["language"] == language

  defp scope(nil), do: {:ok, :all}
  defp scope("all"), do: {:ok, :all}
  defp scope("unit:" <> name) when name != "", do: {:ok, {:unit, name}}
  defp scope("group:" <> name) when name != "", do: {:ok, {:group, name}}

  defp scope("namespace:" <> name) when name != "", do: {:ok, {:namespace, name}}

  defp scope("units:" <> names = scope) do
    names = names |> String.split(",") |> Enum.map(&String.trim/1) |> Enum.uniq()
    if "" in names, do: invalid_scope(scope), else: {:ok, {:units, names}}
  end

  defp scope(other), do: invalid_scope(other)

  defp invalid_scope(scope) do
    {:error,
     ~s(Invalid scope "#{scope}"; expected all, unit:NAME, units:NAME,NAME, group:NAME or namespace:NAME.)}
  end

  # A namespace or a list of units is itself the selection, so neighbours are
  # added only on request.
  defp depth(nil, {kind, _names}) when kind in [:namespace, :units], do: {:ok, 0}
  defp depth(nil, _scope), do: {:ok, 1}

  defp depth(value, _scope) do
    case Integer.parse(value) do
      {depth, ""} when depth in 0..5 -> {:ok, depth}
      _other -> {:error, "Option --depth needs an integer from 0 to 5."}
    end
  end

  defp direction(nil), do: {:ok, "both"}
  defp direction(dir) when dir in ["out", "in", "both"], do: {:ok, dir}
  defp direction(_other), do: {:error, "Option --direction expects out, in or both."}

  defp edge_kinds(%{"edge-kinds" => value}) do
    items = value |> String.split(",") |> Enum.map(&String.trim/1)

    if Enum.any?(items, &(&1 == "")) do
      {:error, "Option --edge-kinds needs a comma-separated list of edge kinds."}
    else
      {:ok, items |> Enum.uniq() |> Enum.sort()}
    end
  end

  defp edge_kinds(%{"matrix" => _flag}), do: {:ok, :dependency}
  defp edge_kinds(_opts), do: {:ok, nil}
end
