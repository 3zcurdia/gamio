defmodule Gamio.Test.CollectHelpers do
  @moduledoc """
  Helpers shared by the test modules of the `collect` command.
  """

  import ExUnit.Callbacks, only: [on_exit: 1]

  alias Gamio.Test.{ElixirProject, Sandbox}

  @doc "Runs `collect` on `root` through the API."
  @spec call(String.t(), map()) :: {:ok, map()} | {:error, String.t()}
  def call(root, opts \\ %{}) do
    Gamio.API.run("collect", [], Map.merge(%{"cwd" => root, "root" => root}, opts))
  end

  @doc "Commits every file in `root`."
  @spec track(String.t()) :: :ok
  def track(root) do
    {_out, 0} = System.cmd("git", ["add", "-A"], cd: root)
    Sandbox.commit(root)
  end

  @doc "Generates a committed project in a repository removed when the test exits."
  @spec generated(atom(), boolean()) :: String.t()
  def generated(generator, compile?) do
    root = Sandbox.git_repo()
    on_exit(fn -> File.rm_rf!(root) end)
    apply(ElixirProject, generator, [root])
    if compile?, do: ElixirProject.compile_project(root)
    ElixirProject.track(root)
    root
  end

  @doc "The default store path below `root`."
  @spec db_path(String.t()) :: String.t()
  def db_path(root), do: Path.join(root, ".gamio/facts.db")
end
