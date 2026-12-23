defmodule Gamio.Extract.BuiltinElixir do
  @moduledoc """
  Launches the built-in Elixir extractor.

  The extractor sources under `priv/extractors/elixir/` are embedded at
  compile time. `run/3` writes them to a temporary directory and runs them
  inside the target with `mix run --no-start --no-compile`, so the target's
  own Elixir evaluates them and Gamio never compiles the target.
  """

  @version Mix.Project.config()[:version]
  @timeout 600
  @default_phases ["source", "beam", "groups", "xref"]
  @files [
    "extractor.exs",
    "facts.ex",
    "groups.ex",
    "source.ex",
    "beam.ex",
    "tracer.ex",
    "xref.ex",
    "coverage.ex",
    "credo.ex",
    "ecto.ex"
  ]
  @paths Enum.map(@files, &Path.expand("../../../priv/extractors/elixir/" <> &1, __DIR__))

  for path <- @paths do
    @external_resource path
  end

  @sources Enum.map(@paths, &{Path.basename(&1), File.read!(&1)})

  @doc """
  Runs the built-in Elixir extractor in `root` and writes its facts file to
  `out`.

  Options: `:phases` (list of phase names, default all four),
  `:include_deps` (default `false`), `:timeout` in seconds (default 600) and
  `:dir`, a directory for the extractor sources that the caller removes.
  Without `:dir` the sources go to a fresh temporary directory that is
  removed after the run. `:coverage` (an Erlang cover data file) and
  `:credo_json` (a `mix credo --format json` file) are paths passed to the
  extractor as `--coverage` and `--credo-json`; without them nothing is
  passed.
  """
  @spec run(String.t(), String.t(), keyword()) :: {:ok, String.t()} | {:error, String.t()}
  def run(root, out, opts \\ []) do
    phases = Keyword.get(opts, :phases, @default_phases)
    include_deps = Keyword.get(opts, :include_deps, false)
    timeout = Keyword.get(opts, :timeout, @timeout)

    case System.find_executable("mix") do
      nil ->
        {:error, x6()}

      mix ->
        with_sources(opts[:dir], fn dir ->
          run_mix(mix, dir, root, out, phases, include_deps, timeout, importer_args(opts))
        end)
    end
  end

  defp with_sources(nil, fun) do
    prefix = Path.join(System.tmp_dir!(), "gamio-extract-elixir-")

    case Gamio.TempDir.create(prefix) do
      {:ok, dir} ->
        write_sources(dir)
        result = fun.(dir)
        File.rm_rf!(dir)
        result

      {:error, reason} ->
        {:error, x9(prefix, reason)}
    end
  end

  defp with_sources(dir, fun) do
    write_sources(dir)
    fun.(dir)
  end

  defp write_sources(dir) do
    File.mkdir_p!(dir)

    for {name, content} <- @sources do
      File.write!(Path.join(dir, name), content)
    end

    :ok
  end

  defp run_mix(mix, dir, root, out, phases, include_deps, timeout, extra) do
    args = [
      "run",
      "--no-start",
      "--no-compile",
      Path.join(dir, "extractor.exs"),
      "--root",
      root,
      "--out",
      out,
      "--phases",
      Enum.join(phases, ","),
      "--include-deps",
      to_string(include_deps),
      "--extractor-version",
      @version
    ]

    task = Task.async(fn -> System.cmd(mix, args ++ extra, cd: root, stderr_to_stdout: true) end)

    case Task.yield(task, timeout * 1000) || Task.shutdown(task, :brutal_kill) do
      {:ok, {_output, 0}} -> {:ok, out}
      {:ok, {output, status}} -> {:error, x7(status, output)}
      nil -> {:error, x8(timeout)}
    end
  end

  defp importer_args(opts) do
    Enum.flat_map([coverage: "--coverage", credo_json: "--credo-json"], fn {key, flag} ->
      if opts[key], do: [flag, opts[key]], else: []
    end)
  end

  defp x6, do: "The extractor for \"elixir\" needs the mix executable on PATH."

  defp x7(status, output) do
    text = output |> String.replace_invalid() |> String.trim_trailing()
    "The extractor for \"elixir\" (mix) exited with status #{status}: #{text}"
  end

  defp x8(timeout), do: "The extractor for \"elixir\" (mix) timed out after #{timeout} seconds."

  defp x9(prefix, reason),
    do: "Cannot create the extractor directory #{prefix}: #{:file.format_error(reason)}."
end
