defmodule Gamio.APITest do
  use ExUnit.Case, async: true

  alias Gamio.API

  test "run/3 returns an error message for a command that is not registered" do
    assert API.run("__no_such_command__", [], []) ==
             {:error,
              ~s(Unknown command: "__no_such_command__". Run gamio help to list the commands.)}
  end

  test "run/3 returns an error message when no command is given" do
    assert API.run(nil, [], []) ==
             {:error, "Missing command. Run gamio help to list the commands."}
  end

  test "run/3 requires the working directory" do
    assert API.run("runs", [], %{}) ==
             {:error, "The working directory is missing from the options."}
  end

  test "help lists every command sorted by name" do
    assert {:ok, %{data: %{"commands" => commands}, warnings: []}} = API.run("help", [], %{})

    assert Enum.map(commands, & &1["name"]) ==
             [
               "analyze",
               "collect",
               "describe",
               "diff",
               "find",
               "graph",
               "help",
               "ingest",
               "module",
               "query",
               "report",
               "runs"
             ]

    assert commands == API.commands()
  end
end
