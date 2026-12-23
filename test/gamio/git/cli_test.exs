defmodule Gamio.Git.CLITest do
  use ExUnit.Case, async: true

  alias Gamio.Git.CLI
  alias Gamio.Test.Sandbox

  test "ensure_clean/1 accepts a clean repository and returns the sha" do
    dir = Sandbox.git_repo()
    on_exit(fn -> File.rm_rf!(dir) end)

    {expected, 0} = System.cmd("git", ["rev-parse", "HEAD"], cd: dir)

    assert CLI.ensure_clean(dir) == {:ok, String.trim(expected)}
  end

  test "ensure_clean/1 reports a dirty tree naming the changed paths" do
    dir = Sandbox.git_repo()
    on_exit(fn -> File.rm_rf!(dir) end)

    File.mkdir_p!(Path.join(dir, "lib"))
    File.write!(Path.join(dir, "lib/a.ex"), "x")
    File.write!(Path.join(dir, "lib/b.ex"), "x")

    assert CLI.ensure_clean(dir) ==
             {:error, "The root #{dir} has uncommitted changes: lib/a.ex, lib/b.ex."}
  end

  test "ensure_clean/1 reports a directory that is not a git repository" do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)

    assert CLI.ensure_clean(dir) == {:error, "The root #{dir} is not a git repository."}
  end

  test "ensure_clean/1 reports a repository with no commit yet" do
    dir = Sandbox.git_repo_without_commit()
    on_exit(fn -> File.rm_rf!(dir) end)

    assert CLI.ensure_clean(dir) == {:error, "The root #{dir} has no commit yet."}
  end

  test "ensure_clean/1 reports a directory that does not exist" do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)
    path = Path.join(dir, "missing")

    assert CLI.ensure_clean(path) == {:error, "The root #{path} does not exist."}
  end

  test "head/1 returns the commit hash of a repository" do
    dir = Sandbox.git_repo()
    on_exit(fn -> File.rm_rf!(dir) end)

    {expected, 0} = System.cmd("git", ["rev-parse", "HEAD"], cd: dir)

    assert CLI.head(dir) == {:ok, String.trim(expected)}
  end

  test "head/1 reports the same reasons as ensure_clean/1" do
    plain = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(plain) end)
    no_commit = Sandbox.git_repo_without_commit()
    on_exit(fn -> File.rm_rf!(no_commit) end)

    assert CLI.head(plain) == {:error, "is not a git repository"}
    assert CLI.head(no_commit) == {:error, "has no commit yet"}
  end

  defp git!(dir, args, env \\ []) do
    {output, 0} = System.cmd("git", args, cd: dir, env: env, stderr_to_stdout: true)
    String.trim(output)
  end

  defp commit_env(name, date) do
    email = (name |> String.downcase() |> String.replace(" ", ".")) <> "@example.com"

    [
      {"GIT_AUTHOR_NAME", name},
      {"GIT_AUTHOR_EMAIL", email},
      {"GIT_AUTHOR_DATE", date},
      {"GIT_COMMITTER_NAME", name},
      {"GIT_COMMITTER_EMAIL", email},
      {"GIT_COMMITTER_DATE", date}
    ]
  end

  defp commit!(dir, files, subject, author, date) do
    Enum.each(files, fn {path, content} ->
      full = Path.join(dir, path)
      File.mkdir_p!(Path.dirname(full))
      File.write!(full, content)
    end)

    message = Path.join([dir, ".git", "gamio-test-message"])
    File.write!(message, subject)
    git!(dir, ["add", "-A"])

    git!(
      dir,
      ["-c", "commit.gpgsign=false", "commit", "-q", "-F", message],
      commit_env(author, date)
    )
  end

  test "history/1 reads commits, mailmap authors, merge flags, files and shallow state" do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)
    git!(dir, ["init", "-q", "-b", "main"])

    File.write!(
      Path.join(dir, ".mailmap"),
      "Canonical Alice <alice@example.com> Alias Alice <alias.alice@example.com>\n"
    )

    commit!(dir, [{"lib/a.ex", "a\n"}], "first fix", "Alias Alice", "2026-01-02T10:00:00+00:00")
    commit!(dir, [{"lib/b.ex", "b\n"}], "second", "Bob", "2026-02-03T10:00:00+00:00")
    git!(dir, ["checkout", "-q", "-b", "side"])
    commit!(dir, [{"lib/c.ex", "c\n"}], "side work", "Bob", "2026-02-04T10:00:00+00:00")
    git!(dir, ["checkout", "-q", "main"])

    git!(
      dir,
      ["-c", "commit.gpgsign=false", "merge", "-q", "--no-ff", "side", "-m", "Merge side"],
      commit_env("Carol", "2026-02-05T10:00:00+00:00")
    )

    assert {:ok, history} = CLI.history(dir)
    assert history.shallow == false
    assert history.files == [".mailmap", "lib/a.ex", "lib/b.ex", "lib/c.ex"]
    assert length(history.commits) == 4

    first = Enum.find(history.commits, &(&1["subject"] == "first fix"))

    assert first == %{
             "hash" => first["hash"],
             "author" => "Canonical Alice",
             "date" => "2026-01-02",
             "subject" => "first fix",
             "merge" => false,
             "files" => [".mailmap", "lib/a.ex"]
           }

    merge = Enum.find(history.commits, &(&1["subject"] == "Merge side"))
    assert merge["merge"] == true
    assert merge["files"] == []

    assert Enum.map(history.commits, & &1["date"]) ==
             ["2026-01-02", "2026-02-03", "2026-02-04", "2026-02-05"]
  end

  test "history/1 run in a subdirectory keeps only that subtree, relative to it" do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)
    git!(dir, ["init", "-q", "-b", "main"])

    commit!(
      dir,
      [{"lib/a.ex", "a\n"}, {"other/x.txt", "x\n"}],
      "one",
      "Bob",
      "2026-01-02T10:00:00+00:00"
    )

    commit!(dir, [{"lib/b.ex", "b\n"}], "two", "Bob", "2026-01-03T10:00:00+00:00")
    commit!(dir, [{"other/y.txt", "y\n"}], "three", "Bob", "2026-01-04T10:00:00+00:00")

    assert {:ok, history} = CLI.history(Path.join(dir, "lib"))
    assert history.files == ["a.ex", "b.ex"]

    assert Enum.map(history.commits, &{&1["subject"], &1["files"]}) == [
             {"one", ["a.ex"]},
             {"two", ["b.ex"]}
           ]
  end

  test "history/1 reports a shallow clone" do
    parent = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(parent) end)
    source = Path.join(parent, "source")
    dest = Path.join(parent, "shallow")
    File.mkdir_p!(source)
    git!(source, ["init", "-q", "-b", "main"])
    commit!(source, [{"lib/a.ex", "a\n"}], "only", "Alice", "2026-01-02T10:00:00+00:00")
    commit!(source, [{"lib/b.ex", "b\n"}], "later", "Alice", "2026-01-03T10:00:00+00:00")
    git!(parent, ["clone", "-q", "--depth", "1", "file://#{source}", dest])

    assert {:ok, history} = CLI.history(dest)
    assert history.shallow == true
    assert length(history.commits) == 1
  end

  test "parse_log/1 splits commits and files, sorts them and replaces invalid UTF-8" do
    output =
      <<0x1E, "h2", 0x1F, "Bob", 0x1F, "2026-02-03", 0x1F, "p1", 0x1F, "bad ", 0xFF, " subject",
        0, "\n", "lib/b", 0xFF, ".ex", 0, "lib/a.ex", 0, "lib/a.ex", 0, 0x1E, "h3", 0x1F, "Carol",
        0x1F, "2026-02-04", 0x1F, "h2 x9", 0x1F, "Merge", 0, 0x1E, "h1", 0x1F, "Alice", 0x1F,
        "2026-02-03", 0x1F, "", 0x1F, "first", 0, "\n", "README.md", 0>>

    assert CLI.parse_log(output) == [
             %{
               "hash" => "h1",
               "author" => "Alice",
               "date" => "2026-02-03",
               "subject" => "first",
               "merge" => false,
               "files" => ["README.md"]
             },
             %{
               "hash" => "h2",
               "author" => "Bob",
               "date" => "2026-02-03",
               "subject" => "bad \uFFFD subject",
               "merge" => false,
               "files" => ["lib/a.ex", "lib/b\uFFFD.ex"]
             },
             %{
               "hash" => "h3",
               "author" => "Carol",
               "date" => "2026-02-04",
               "subject" => "Merge",
               "merge" => true,
               "files" => []
             }
           ]

    assert CLI.parse_log("") == []
  end

  test "ensure_clean/1 ignores the .gamio directory even without its .gitignore" do
    dir = Sandbox.git_repo()
    on_exit(fn -> File.rm_rf!(dir) end)
    File.mkdir_p!(Path.join(dir, ".gamio"))
    File.write!(Path.join(dir, ".gamio/facts.db"), "db")

    {expected, 0} = System.cmd("git", ["rev-parse", "HEAD"], cd: dir)

    assert CLI.ensure_clean(dir) == {:ok, String.trim(expected)}
  end

  test "history/1 never counts a path under .gamio" do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)
    git!(dir, ["init", "-q", "-b", "main"])
    commit!(dir, [{"lib/a.ex", "a"}], "add a", "Ana", "2026-01-01T10:00:00Z")
    commit!(dir, [{".gamio/x", "x"}], "store only", "Ana", "2026-01-02T10:00:00Z")

    commit!(
      dir,
      [{".gamio/x", "y"}, {"lib/a.ex", "b"}],
      "store and a",
      "Ana",
      "2026-01-03T10:00:00Z"
    )

    assert {:ok, history} = CLI.history(dir)

    assert Enum.map(history.commits, &{&1["subject"], &1["files"]}) == [
             {"add a", ["lib/a.ex"]},
             {"store and a", ["lib/a.ex"]}
           ]

    assert history.files == ["lib/a.ex"]
  end
end

# Sync: this module replaces PATH, which is global to the VM.
defmodule Gamio.Git.CLIWithoutGitTest do
  use ExUnit.Case

  alias Gamio.Git.CLI
  alias Gamio.Test.Sandbox

  test "history/1 reports skipped reasons for unusable roots and git" do
    plain = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(plain) end)
    no_commit = Sandbox.git_repo_without_commit()
    on_exit(fn -> File.rm_rf!(no_commit) end)

    assert CLI.history(plain) == {:error, %{status: "skipped", message: "not a git repository"}}
    assert CLI.history(no_commit) == {:error, %{status: "skipped", message: "has no commit yet"}}

    assert CLI.history(Path.join(plain, "missing")) ==
             {:error, %{status: "skipped", message: "the directory does not exist"}}

    original = System.get_env("PATH")
    on_exit(fn -> System.put_env("PATH", original) end)
    bin = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(bin) end)
    System.put_env("PATH", bin)
    assert CLI.history(bin) == {:error, %{status: "skipped", message: "git is not installed"}}
  end
end
