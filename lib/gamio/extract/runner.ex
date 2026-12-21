defmodule Gamio.Extract.Runner do
  @moduledoc """
  Runs extractor executables with an argument list, a working directory, a
  timeout and captured output, writing their facts files into a temporary
  directory.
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
    File.mkdir_p!(dir)

    run_all(executables, root, dir, timeout, %{})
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
        File.rm_rf!(dir)
        {:error, message}
    end
  end

  defp run_one(language, exe, root, out, timeout) do
    task =
      Task.async(fn ->
        System.cmd(exe, ["--root", root, "--out", out], cd: root, stderr_to_stdout: true)
      end)

    case Task.yield(task, timeout * 1000) || Task.shutdown(task, :brutal_kill) do
      {:ok, {_output, 0}} -> :ok
      {:ok, {output, status}} -> {:error, x3(language, exe, status, output)}
      nil -> {:error, x4(language, exe, timeout)}
    end
  end

  defp x3(language, exe, status, output) do
    "The extractor for \"#{language}\" (#{exe}) exited with status #{status}: #{output_text(output)}"
  end

  defp x4(language, exe, timeout) do
    "The extractor for \"#{language}\" (#{exe}) timed out after #{timeout} seconds."
  end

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
