defmodule Gamio.Image.Graphviz do
  @moduledoc """
  Writes picture files. The format `dot` is the source text itself; `svg` and
  `png` run the Graphviz program `dot` with an argument list, in a temporary
  directory, with a 60-second timeout.
  """

  @behaviour Gamio.Ports.Image

  @timeout 60
  @arguments %{"svg" => ["-Tsvg"], "png" => ["-Tpng", "-Gdpi=144"]}

  @doc """
  Writes the picture to `path`. Missing parent directories are created and an
  existing file is replaced, but only after the picture was drawn.
  """
  @impl true
  @spec write(String.t(), String.t(), String.t()) :: :ok | {:error, String.t()}
  def write(source, path, "dot"), do: store(path, source)

  def write(source, path, format) when is_map_key(@arguments, format) do
    case Gamio.TempDir.create(Path.join(System.tmp_dir!(), "gamio-image-")) do
      {:ok, dir} ->
        result = draw(source, dir, @arguments[format])
        File.rm_rf(dir)
        with {:ok, picture} <- result, do: store(path, picture)

      {:error, reason} ->
        {:error, "Cannot create a temporary directory: #{:file.format_error(reason)}."}
    end
  end

  defp draw(source, dir, arguments) do
    File.write!(Path.join(dir, "graph.dot"), source)

    case Gamio.Exec.run("dot", arguments ++ ["-o", "picture", "graph.dot"], dir, @timeout * 1000) do
      {:ok, {_output, 0}} ->
        {:ok, File.read!(Path.join(dir, "picture"))}

      {:ok, {output, status}} ->
        line = output |> String.trim() |> String.split("\n") |> hd()
        {:error, "Graphviz failed with status #{status}: #{line}"}

      {:error, :timeout} ->
        {:error,
         "Graphviz did not finish in #{@timeout} seconds. Draw a smaller part of the graph, for example with --scope."}

      {:error, :not_found} ->
        {:error,
         "The Graphviz program dot was not found on PATH. Install Graphviz, or write a dot file, which does not need it."}
    end
  end

  defp store(path, content) do
    with :ok <- File.mkdir_p(Path.dirname(path)),
         :ok <- File.write(path, content) do
      :ok
    else
      {:error, reason} -> {:error, "Cannot write #{path}: #{:file.format_error(reason)}."}
    end
  end
end
