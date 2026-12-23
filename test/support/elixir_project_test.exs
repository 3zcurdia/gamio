defmodule Gamio.Test.ElixirProjectTest do
  use ExUnit.Case, async: true

  alias Gamio.Test.{ElixirProject, Sandbox}

  defp files_under(root) do
    root
    |> Path.join("**")
    |> Path.wildcard(match_dot: true)
    |> Enum.filter(&File.regular?/1)
    |> Enum.map(&Path.relative_to(&1, root))
    |> Enum.sort()
  end

  defp generated(generator) do
    root = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(root) end)
    apply(ElixirProject, generator, [root])
    root
  end

  test "single_project writes the single-app file tree" do
    root = generated(:single_project)

    assert files_under(root) == [
             ".gitignore",
             "config/config.exs",
             "lib/sample_app.ex",
             "lib/sample_app/accounts.ex",
             "lib/sample_app/greeter.ex",
             "lib/sample_app/macros.ex",
             "lib/sample_app/repo.ex",
             "lib/sample_app/worker.ex",
             "mix.exs",
             "mix.lock"
           ]

    assert File.read!(Path.join(root, "lib/sample_app/greeter.ex")) =~ ~S(greeting \\ "hello")
  end

  test "umbrella_project writes root and child files" do
    root = generated(:umbrella_project)

    assert files_under(root) == [
             ".gitignore",
             "apps/sample_a/lib/sample_a.ex",
             "apps/sample_a/mix.exs",
             "apps/sample_b/lib/sample_b.ex",
             "apps/sample_b/mix.exs",
             "mix.exs",
             "mix.lock"
           ]
  end

  test "path_dep_project and runtime_project add their marker files" do
    dep_root = generated(:path_dep_project)
    assert File.exists?(Path.join(dep_root, "dep_app/mix.exs"))
    assert File.read!(Path.join(dep_root, "mix.exs")) =~ ~S({:dep_app, path: "dep_app"})

    runtime_root = generated(:runtime_project)
    assert File.read!(Path.join(runtime_root, "config/runtime.exs")) =~ "GAMIO_TEST_MISSING_ENV"
  end
end
