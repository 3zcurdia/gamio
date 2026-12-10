defmodule Gamio.APITest do
  use ExUnit.Case, async: true

  alias Gamio.API

  test "run/3 returns an error message for a command that is not registered" do
    assert API.run("collect", [], []) == {:error, ~s(Unknown command: "collect".)}
  end

  test "run/3 returns an error message when no command is given" do
    assert API.run(nil, [], []) == {:error, "Missing command."}
  end
end
