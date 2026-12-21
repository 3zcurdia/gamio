defmodule Gamio.Git.CLI do
  @moduledoc """
  Runs the `git` program: argument lists, explicit working directory,
  captured output, 10-second timeout.
  """

  @behaviour Gamio.Git

  @timeout 10

  @doc """
  Returns the HEAD sha of a clean repository, or the sentence that says why
  the root is unusable: missing git, missing directory, not a repository,
  no commit, uncommitted changes or a timeout.
  """
  @impl true
  @spec ensure_clean(String.t()) :: {:ok, String.t()} | {:error, String.t()}
  def ensure_clean(root) do
    with {:ok, sha} <- repo_state(root),
         {:ok, ""} <- changes(root) do
      {:ok, sha}
    else
      {:error, reason} -> {:error, sentence(root, reason)}
    end
  end

  @doc """
  Returns the HEAD sha of the root, or a short reason why it cannot be read.
  """
  @impl true
  @spec head(String.t()) :: {:ok, String.t()} | {:error, String.t()}
  def head(root), do: repo_state(root)

  defp repo_state(root) do
    with :ok <- require_git(),
         :ok <- require_directory(root),
         :ok <- require_work_tree(root) do
      require_sha(root)
    end
  end

  defp require_git do
    if System.find_executable("git") do
      :ok
    else
      {:error, "git is not installed"}
    end
  end

  defp require_directory(root) do
    if File.dir?(root) do
      :ok
    else
      {:error, "the directory does not exist"}
    end
  end

  defp require_work_tree(root) do
    case run(["rev-parse", "--is-inside-work-tree"], root) do
      {:ok, {"true\n", 0}} -> :ok
      {:ok, _other} -> {:error, "is not a git repository"}
      {:error, _timeout} -> {:error, g6()}
    end
  end

  defp require_sha(root) do
    case run(["rev-parse", "--verify", "HEAD"], root) do
      {:ok, {output, 0}} -> {:ok, String.trim(output)}
      {:ok, _other} -> {:error, "has no commit yet"}
      {:error, _timeout} -> {:error, g6()}
    end
  end

  defp changes(root) do
    case run(["status", "--porcelain", "--untracked-files=all"], root) do
      {:ok, {"", 0}} -> {:ok, ""}
      {:ok, {output, _status}} -> {:error, dirty(root, output)}
      {:error, _timeout} -> {:error, g6()}
    end
  end

  defp dirty(root, output) do
    paths =
      output
      |> String.split("\n", trim: true)
      |> Enum.map(&String.slice(&1, 3..-1//1))
      |> Enum.sort()

    g5(root, paths)
  end

  defp g5(root, paths) do
    shown = Enum.take(paths, 10)
    base = "The root #{root} has uncommitted changes: #{Enum.join(shown, ", ")}"

    if length(paths) > 10 do
      base <> " (and #{length(paths) - 10} more)."
    else
      base <> "."
    end
  end

  defp sentence(_root, "git is not installed"), do: "git is not installed."

  defp sentence(root, "the directory does not exist"),
    do: "The root #{root} does not exist."

  defp sentence(root, "is not a git repository"),
    do: "The root #{root} is not a git repository."

  defp sentence(root, "has no commit yet"), do: "The root #{root} has no commit yet."
  defp sentence(_root, reason), do: reason

  defp g6, do: "timed out after 10 seconds."

  defp run(args, root) do
    task = Task.async(fn -> System.cmd("git", args, cd: root, stderr_to_stdout: true) end)

    case Task.yield(task, @timeout * 1000) || Task.shutdown(task, :brutal_kill) do
      {:ok, {output, status}} -> {:ok, {output, status}}
      nil -> {:error, {:timeout, @timeout}}
    end
  end
end
