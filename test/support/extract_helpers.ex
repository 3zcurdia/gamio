defmodule Gamio.Test.ExtractHelpers do
  @moduledoc """
  Helpers shared by the test modules of the built-in Elixir extractor.
  """

  import ExUnit.Assertions
  import ExUnit.Callbacks, only: [on_exit: 1]

  alias Gamio.Extract.BuiltinElixir
  alias Gamio.Test.{ElixirProject, Sandbox}

  @doc "Decodes a facts file into its records."
  @spec decode_records(String.t()) :: [map()]
  def decode_records(path) do
    path
    |> File.read!()
    |> String.split("\n", trim: true)
    |> Enum.map(&Jason.decode!/1)
  end

  @doc "Keeps the records of one kind."
  @spec records_named([map()], String.t()) :: [map()]
  def records_named(records, name), do: Enum.filter(records, &(&1["record"] == name))

  @doc "Maps each phase name to its status, message and counts."
  @spec phase_view([map()]) :: map()
  def phase_view(records) do
    records
    |> records_named("phase")
    |> Map.new(fn phase ->
      {phase["name"],
       %{"status" => phase["status"], "message" => phase["message"], "counts" => phase["counts"]}}
    end)
  end

  @doc "The phase view without the tests, coverage, credo and ecto phases."
  @spec core_phase_view([map()]) :: map()
  def core_phase_view(records) do
    Map.drop(phase_view(records), ["tests", "coverage", "credo", "ecto"])
  end

  @doc "Generates a project in a temporary directory removed when the test exits."
  @spec project(atom(), boolean()) :: String.t()
  def project(generator, compile?) do
    root = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(root) end)
    apply(ElixirProject, generator, [root])
    if compile?, do: ElixirProject.compile_project(root)
    root
  end

  @doc "Runs the extractor on `root` and returns the decoded records."
  @spec extract(String.t(), String.t(), keyword()) :: [map()]
  def extract(root, name, opts \\ []) do
    out = Path.join(root, name)
    assert {:ok, ^out} = BuiltinElixir.run(root, out, opts)
    decode_records(out)
  end

  @doc "Maps each unit name to its record."
  @spec units_by_name([map()]) :: map()
  def units_by_name(records) do
    records |> records_named("unit") |> Map.new(&{&1["name"], &1})
  end

  @doc "Writes a file below `root`, creating its directory."
  @spec write_extra(String.t(), String.t(), String.t()) :: :ok
  def write_extra(root, relative, content) do
    path = Path.join(root, relative)
    File.mkdir_p!(Path.dirname(path))
    File.write!(path, content)
  end

  @doc "Lists the extractor's temporary source directories that exist now."
  @spec extract_dirs() :: [String.t()]
  def extract_dirs do
    Path.wildcard(Path.join(System.tmp_dir!(), "gamio-extract-elixir-*"))
  end

  @doc """
  Waits until every directory in `dirs` is gone and fails after `timeout` ms.

  Tests that run in parallel own some of the directories for a moment. The list
  is fixed, so directories they create later do not extend the wait.
  """
  @spec assert_removed([String.t()], non_neg_integer()) :: :ok
  def assert_removed(dirs, timeout \\ 30_000) do
    wait_removed(dirs, System.monotonic_time(:millisecond) + timeout)
  end

  defp wait_removed(dirs, deadline) do
    left = Enum.filter(dirs, &File.exists?/1)

    cond do
      left == [] ->
        :ok

      System.monotonic_time(:millisecond) >= deadline ->
        flunk("extractor temp dirs left behind: #{inspect(left)}")

      true ->
        Process.sleep(25)
        wait_removed(left, deadline)
    end
  end
end
