defmodule Gamio.Extract.Runner do
  @moduledoc """
  Runs extractor executables with an argument list, a working directory, a
  timeout and captured output, writing their facts files into a temporary
  directory. On a timeout the extractor's whole process group is killed.
  """

  @timeout 600

  @doc """
  Runs every `{language, executable}` pair in order and returns the path of
  each facts file it wrote.

  The facts files go into `opts[:dir]` or a fresh directory under the system
  temporary directory. On the first failing extractor the directory is
  removed and its error is returned; the caller cleans up a successful run
  with `cleanup/1`. `opts[:timeout]` is in seconds (default 600).
  """
  @spec start([{String.t(), String.t()}], String.t(), keyword()) ::
          {:ok, %{paths: %{String.t() => String.t()}, dir: String.t()}} | {:error, String.t()}
  def start(executables, root, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, @timeout)
    dir = Keyword.get(opts, :dir) || temporary_dir()

    case File.mkdir_p(dir) do
      :ok -> run_all(executables, root, dir, timeout, %{})
      {:error, reason} -> {:error, x6(dir, reason)}
    end
  end

  @doc """
  Removes the temporary directory of a finished run.
  """
  @spec cleanup(String.t()) :: :ok
  def cleanup(dir) do
    File.rm_rf(dir)
    :ok
  end

  defp temporary_dir do
    Path.join(System.tmp_dir!(), "gamio-#{System.unique_integer([:positive, :monotonic])}")
  end

  defp run_all([], _root, dir, _timeout, paths) do
    {:ok, %{paths: paths, dir: dir}}
  end

  defp run_all([{language, exe} | rest], root, dir, timeout, paths) do
    out = Path.join(dir, language <> ".jsonl")

    case run_one(language, exe, root, out, timeout) do
      :ok ->
        run_all(rest, root, dir, timeout, Map.put(paths, language, out))

      {:error, message} ->
        cleanup(dir)
        {:error, message}
    end
  end

  defp run_one(language, exe, root, out, timeout) do
    case Gamio.Exec.run(exe, ["--root", root, "--out", out], root, timeout * 1000) do
      {:ok, {_output, 0}} -> :ok
      {:ok, {output, status}} -> {:error, x3(language, exe, status, output)}
      {:error, :timeout} -> {:error, x4(language, exe, timeout)}
      {:error, :not_found} -> {:error, x5(language, exe)}
    end
  end

  defp x3(language, exe, status, output) do
    "The extractor for \"#{language}\" (#{exe}) exited with status #{status}: #{output_text(output)}"
  end

  defp x4(language, exe, timeout) do
    "The extractor for \"#{language}\" (#{exe}) timed out after #{timeout} seconds."
  end

  defp x5(language, exe), do: "The extractor for \"#{language}\" (#{exe}) cannot be run."

  defp x6(dir, reason),
    do: "Cannot create the extractor directory #{dir}: #{:file.format_error(reason)}."

  defp output_text(output) do
    trimmed = String.trim_trailing(output)
    sliced = String.slice(trimmed, 0, 2000)

    if String.length(trimmed) > 2000 do
      sliced <> " ... (truncated)"
    else
      sliced
    end
  end
end
