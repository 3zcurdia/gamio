defmodule Gamio.Test.Exploration do
  @moduledoc """
  Test helpers for the read-only exploration commands: the hand-written
  exploration fixtures, seeding runs from them and decoding golden files.
  """

  alias Gamio.Store.SQLite.Writer

  @doc """
  Parses `test/fixtures/facts/exploration_v1.jsonl`.
  """
  @spec facts() :: Gamio.Facts.file()
  def facts, do: parse_file("test/fixtures/facts/exploration_v1.jsonl")

  @doc """
  Parses `test/fixtures/facts/exploration_minimal.jsonl`.
  """
  @spec minimal_facts() :: Gamio.Facts.file()
  def minimal_facts, do: parse_file("test/fixtures/facts/exploration_minimal.jsonl")

  @doc """
  Parses `test/fixtures/facts/exploration_go.jsonl`.
  """
  @spec go_facts() :: Gamio.Facts.file()
  def go_facts, do: parse_file("test/fixtures/facts/exploration_go.jsonl")

  @doc """
  Parses `test/fixtures/facts/imports_v1.jsonl`.
  """
  @spec imports_facts() :: Gamio.Facts.file()
  def imports_facts, do: parse_file("test/fixtures/facts/imports_v1.jsonl")

  @doc """
  Parses `test/fixtures/facts/imports_v2.jsonl`.
  """
  @spec imports_v2_facts() :: Gamio.Facts.file()
  def imports_v2_facts, do: parse_file("test/fixtures/facts/imports_v2.jsonl")

  @doc """
  Writes one run from the imports fixture to the store at `db_path`.
  """
  @spec seed_imports(String.t()) :: :ok
  def seed_imports(db_path) do
    {:ok, %{run_id: _run_id}} =
      Writer.write_run(
        db_path,
        %{
          root: "/tmp/gamio-imports-root",
          git_sha: "abc123",
          started_at: "2026-12-21T10:00:00Z",
          finished_at: "2026-12-21T10:00:01Z"
        },
        [imports_facts()]
      )

    :ok
  end

  @doc """
  Writes one run from the second imports fixture to the store at `db_path`.
  """
  @spec seed_imports_v2(String.t()) :: :ok
  def seed_imports_v2(db_path) do
    {:ok, %{run_id: _run_id}} =
      Writer.write_run(
        db_path,
        %{
          root: "/tmp/gamio-imports-root",
          git_sha: "def456",
          started_at: "2026-12-21T10:00:00Z",
          finished_at: "2026-12-21T10:00:01Z"
        },
        [imports_v2_facts()]
      )

    :ok
  end

  @doc """
  Writes one run of two applications with a test module, a cycle and Ecto
  schemas (`test/fixtures/facts/apps_v1.jsonl`) to the store at `db_path`.
  """
  @spec seed_apps(String.t()) :: :ok
  def seed_apps(db_path) do
    {:ok, %{run_id: _run_id}} =
      Writer.write_run(
        db_path,
        %{
          root: "/tmp/gamio-apps-root",
          git_sha: "abc123",
          started_at: "2026-12-23T10:00:00Z",
          finished_at: "2026-12-23T10:00:01Z"
        },
        [parse_file("test/fixtures/facts/apps_v1.jsonl")]
      )

    :ok
  end

  @doc """
  Writes one run from the exploration fixture to the store at `db_path`.
  """
  @spec seed(String.t()) :: :ok
  def seed(db_path) do
    {:ok, %{run_id: _run_id}} =
      Writer.write_run(
        db_path,
        %{
          root: "/tmp/gamio-exploration-root",
          git_sha: "abc123",
          started_at: "2026-12-21T10:00:00Z",
          finished_at: "2026-12-21T10:00:01Z"
        },
        [facts()]
      )

    :ok
  end

  @doc """
  Writes one run from the minimal fixture to the store at `db_path`.
  """
  @spec seed_minimal(String.t()) :: :ok
  def seed_minimal(db_path) do
    {:ok, %{run_id: _run_id}} =
      Writer.write_run(
        db_path,
        %{
          root: "/tmp/gamio-minimal-root",
          git_sha: "def456",
          started_at: "2026-12-21T10:00:00Z",
          finished_at: "2026-12-21T10:00:01Z"
        },
        [minimal_facts()]
      )

    :ok
  end

  @doc """
  Writes one mixed-language run (elixir and go fixtures) to `db_path`.
  """
  @spec seed_mixed(String.t()) :: :ok
  def seed_mixed(db_path) do
    {:ok, %{run_id: _run_id}} =
      Writer.write_run(
        db_path,
        %{
          root: "/tmp/gamio-exploration-root",
          git_sha: "abc123",
          started_at: "2026-12-21T10:00:00Z",
          finished_at: "2026-12-21T10:00:01Z"
        },
        [facts(), go_facts()]
      )

    :ok
  end

  @doc """
  Writes the exploration fixture twice, producing two runs.
  """
  @spec seed_twice(String.t()) :: :ok
  def seed_twice(db_path) do
    :ok = seed(db_path)
    seed(db_path)
  end

  @doc """
  Decodes the golden file `test/golden/<name>.json`.
  """
  @spec golden(String.t()) :: map()
  def golden(name) do
    "test/golden/#{name}.json" |> File.read!() |> Jason.decode!()
  end

  defp parse_file(path) do
    {:ok, file} = path |> File.read!() |> String.split("\n") |> Gamio.Facts.parse()
    file
  end
end
