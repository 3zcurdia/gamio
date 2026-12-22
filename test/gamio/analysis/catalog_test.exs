defmodule Gamio.Analysis.CatalogTest do
  use ExUnit.Case, async: true

  alias Gamio.Analysis.Catalog

  test "list/1 returns an empty list until feature 004 adds analyses" do
    assert Catalog.list(["elixir"]) == []
    assert Catalog.list([]) == []
  end
end
