defmodule Gamio.Commands.OptionsTest do
  use ExUnit.Case, async: true

  alias Gamio.Commands.Options

  test "validate/3 accepts known options with cwd" do
    assert Options.validate(%{"cwd" => "/x", "db" => "/x.db"}, "runs", ["limit", "db"]) ==
             {:ok, %{"cwd" => "/x", "db" => "/x.db"}}
  end

  test "validate/3 rejects an unknown option naming it and the command" do
    assert Options.validate(%{"cwd" => "/x", "verbose" => "1"}, "runs", ["limit", "db"]) ==
             {:error, ~s(Unknown option --verbose for command "runs". Valid options: db, limit.)}
  end
end
