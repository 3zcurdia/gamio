defmodule Gamio.Query.ParamsTest do
  use ExUnit.Case, async: true

  alias Gamio.Query.Params

  @error "Option --params needs a JSON array of strings, numbers, booleans or null."

  test "parse/1 returns an empty list for nil and an empty array" do
    assert Params.parse(nil) == {:ok, []}
    assert Params.parse("[]") == {:ok, []}
  end

  test "parse/1 keeps strings, numbers and null and converts booleans to 1 and 0" do
    assert Params.parse(~s(["a'b", 42, 3.5, true, false, null])) ==
             {:ok, ["a'b", 42, 3.5, 1, 0, nil]}
  end

  test "parse/1 rejects malformed JSON and non-arrays" do
    for raw <- ["not json", "{}", "42", ~s("x")] do
      assert Params.parse(raw) == {:error, @error}
    end
  end

  test "parse/1 rejects nested arrays and objects" do
    for raw <- ["[[1]]", ~s([{"a": 1}])] do
      assert Params.parse(raw) == {:error, @error}
    end
  end
end
