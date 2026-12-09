defmodule GamioTest do
  use ExUnit.Case
  doctest Gamio

  test "greets the world" do
    assert Gamio.hello() == :world
  end
end
