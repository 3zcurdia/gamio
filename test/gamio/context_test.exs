defmodule Gamio.ContextTest do
  use ExUnit.Case, async: true

  alias Gamio.Context

  test "new/3 builds a context with the database path, store and git" do
    assert Context.new("/tmp/x.db", Gamio.Store.SQLite, Gamio.Git.CLI) ==
             %Context{db_path: "/tmp/x.db", store: Gamio.Store.SQLite, git: Gamio.Git.CLI}
  end
end
