defmodule Gamio.APITest do
  use ExUnit.Case, async: true

  alias Gamio.API

  test "run/3 returns an error message for a command that is not registered" do
    assert API.run("__no_such_command__", [], []) ==
             {:error, ~s(Unknown command: "__no_such_command__".)}
  end

  test "run/3 returns an error message when no command is given" do
    assert API.run(nil, [], []) == {:error, "Missing command."}
  end

  test "run/3 requires the working directory" do
    assert API.run("runs", [], %{}) ==
             {:error, "The working directory is missing from the options."}
  end
end
