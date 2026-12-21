defmodule Gamio.Test.Sandbox do
  @moduledoc """
  Test helpers that generate temporary directories and git repositories.

  Generated directories live under the system temp directory and are removed
  by each test's `on_exit`.
  """

  @spec tmp_dir() :: String.t()
  def tmp_dir do
    path =
      Path.join(System.tmp_dir!(), "gamio-test-#{System.unique_integer([:positive, :monotonic])}")

    File.mkdir_p!(path)
    path
  end

  @spec git_repo() :: String.t()
  def git_repo do
    dir = tmp_dir()
    {_out, 0} = System.cmd("git", ["init", "-q"], cd: dir)
    commit(dir, "initial")
    dir
  end

  @spec git_repo_without_commit() :: String.t()
  def git_repo_without_commit do
    dir = tmp_dir()
    {_out, 0} = System.cmd("git", ["init", "-q"], cd: dir)
    dir
  end

  @spec commit(String.t()) :: :ok
  def commit(dir) do
    commit(dir, "second")
  end

  defp commit(dir, message) do
    {_out, 0} =
      System.cmd(
        "git",
        [
          "-c",
          "user.email=test@example.com",
          "-c",
          "user.name=Test",
          "commit",
          "-q",
          "--allow-empty",
          "-m",
          message
        ],
        cd: dir
      )

    :ok
  end

  @spec path_with_git() :: String.t()
  def path_with_git do
    Path.dirname(System.find_executable("git"))
  end

  @spec write_executable(String.t(), String.t(), String.t()) :: String.t()
  def write_executable(dir, name, body) do
    path = Path.join(dir, name)
    File.write!(path, body)
    File.chmod!(path, 0o755)
    path
  end

  @spec fixture(String.t()) :: String.t()
  def fixture(name), do: Path.expand("test/fixtures/facts/#{name}")
end
