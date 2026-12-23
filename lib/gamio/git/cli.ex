defmodule Gamio.Git.CLI do
  @moduledoc """
  Runs the git program: argument lists, explicit working directory, captured output, a 10-second timeout for the state checks and a 120-second timeout for the history reads.
  """

  @behaviour Gamio.Ports.Git

  @timeout 10
  @root_pathspec ["--", ".", ":(exclude).gamio"]
  @history_timeout 120

  @log_args [
    "log",
    "--no-color",
    "--use-mailmap",
    "--no-renames",
    "--full-history",
    "--relative",
    "--date=short",
    "--format=%x1e%H%x1f%aN%x1f%ad%x1f%P%x1f%s",
    "--name-only",
    "-z",
    "--",
    ".",
    ":(exclude).gamio"
  ]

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

  @doc """
  Reads the commits, their touched files, the tracked files and the shallow
  flag of the repository at the root. Paths are relative to the root. When
  history cannot be read, returns `skipped` for a missing git, directory,
  repository or commit, and `failed` with the whole message otherwise.
  """
  @impl true
  @spec history(String.t()) ::
          {:ok, %{shallow: boolean(), commits: [map()], files: [String.t()]}}
          | {:error, %{status: String.t(), message: String.t()}}
  def history(root) do
    with {:ok, _sha} <- history_state(repo_state(root)),
         {:ok, shallow} <- shallow(root),
         {:ok, log} <- run_data(@log_args, root),
         {:ok, tracked} <- run_data(["ls-files", "-z" | @root_pathspec], root) do
      {:ok, %{shallow: shallow, commits: parse_log(log), files: split_paths(tracked)}}
    end
  end

  @doc """
  Parses the output of the history `git log` command into commit maps sorted
  by date and hash, each with its sorted unique files. Invalid UTF-8 in
  authors, subjects and paths becomes U+FFFD.
  """
  @spec parse_log(String.t()) :: [map()]
  def parse_log(output) do
    output
    |> String.split(<<0>>)
    |> Enum.reduce([], &log_chunk/2)
    |> Enum.map(fn commit ->
      Map.update!(commit, "files", &(&1 |> Enum.uniq() |> Enum.sort()))
    end)
    |> Enum.sort_by(&{&1["date"], &1["hash"]})
  end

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
      {:error, reason} -> {:error, failure(reason)}
    end
  end

  defp require_sha(root) do
    case run(["rev-parse", "--verify", "HEAD"], root) do
      {:ok, {output, 0}} -> {:ok, String.trim(output)}
      {:ok, _other} -> {:error, "has no commit yet"}
      {:error, reason} -> {:error, failure(reason)}
    end
  end

  defp changes(root) do
    case run(["status", "--porcelain", "--untracked-files=all" | @root_pathspec], root) do
      {:ok, {"", 0}} -> {:ok, ""}
      {:ok, {output, _status}} -> {:error, dirty(root, output)}
      {:error, reason} -> {:error, failure(reason)}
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

  defp failure(:timeout), do: g6()
  defp failure(:not_found), do: "git is not installed"

  defp g6, do: "timed out after 10 seconds."

  defp run(args, root), do: Gamio.Exec.run("git", args, root, @timeout * 1000)

  defp history_state({:ok, sha}), do: {:ok, sha}
  defp history_state({:error, "git is not installed"}), do: skipped("git is not installed")

  defp history_state({:error, "the directory does not exist"}),
    do: skipped("the directory does not exist")

  defp history_state({:error, "is not a git repository"}), do: skipped("not a git repository")
  defp history_state({:error, "has no commit yet"}), do: skipped("has no commit yet")
  defp history_state({:error, message}), do: {:error, %{status: "failed", message: message}}

  defp skipped(message), do: {:error, %{status: "skipped", message: message}}

  defp shallow(root) do
    case run_data(["rev-parse", "--is-shallow-repository"], root) do
      {:ok, output} -> {:ok, String.trim(output) == "true"}
      {:error, _failure} = error -> error
    end
  end

  defp log_chunk(<<0x1E, header::binary>>, commits), do: [commit(header) | commits]
  defp log_chunk(_chunk, []), do: []

  defp log_chunk(chunk, [current | rest] = commits) do
    case String.trim_leading(chunk, "\n") do
      "" -> commits
      path -> [Map.update!(current, "files", &[clean(path) | &1]) | rest]
    end
  end

  defp commit(header) do
    [hash, author, date, parents, subject] = String.split(header, <<0x1F>>, parts: 5)

    %{
      "hash" => hash,
      "author" => clean(author),
      "date" => date,
      "subject" => clean(subject),
      "merge" => length(String.split(parents, " ", trim: true)) > 1,
      "files" => []
    }
  end

  defp split_paths(output) do
    output
    |> String.split(<<0>>, trim: true)
    |> Enum.map(&clean/1)
    |> Enum.uniq()
    |> Enum.sort()
  end

  defp clean(text), do: String.replace_invalid(text)

  defp run_data(args, root) do
    full = ["-c", "log.showSignature=false" | args]

    case Gamio.Exec.run("git", full, root, @history_timeout * 1000) do
      {:ok, {output, 0}} -> {:ok, output}
      {:ok, {_output, status}} -> {:error, failed(h8(full, status))}
      {:error, :timeout} -> {:error, failed(h9())}
      {:error, :not_found} -> {:error, failed("git history failed: git is not installed.")}
    end
  end

  defp failed(message), do: %{status: "failed", message: message}

  defp h8(args, status),
    do: "git history failed: git #{Enum.join(args, " ")} exited with status #{status}."

  defp h9, do: "git history failed: timed out after #{@history_timeout} seconds."
end
