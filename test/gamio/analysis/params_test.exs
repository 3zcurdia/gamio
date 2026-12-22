defmodule Gamio.Analysis.ParamsTest do
  use ExUnit.Case, async: true

  alias Gamio.Analysis.Params

  test "decode/1 accepts nil and JSON objects and rejects everything else" do
    assert Params.decode(nil) == {:ok, %{}}

    assert Params.decode(~s({"scope":"Shop","limit":5})) ==
             {:ok, %{"scope" => "Shop", "limit" => 5}}

    for bad <- ["{", "[]", ~s("text"), "1", "true", "null"] do
      assert Params.decode(bad) == {:error, "Option --params needs a JSON object."}
    end
  end

  test "validate_keys/3 names the first unknown parameter in sorted order" do
    assert Params.validate_keys(%{"scope" => "Shop"}, "a.id", ["scope", "limit"]) == :ok

    assert Params.validate_keys(%{"zeta" => 1, "alpha" => 2}, "a.id", ["scope", "limit"]) ==
             {:error,
              ~s{Unknown parameter "alpha" for analysis "a.id". Valid parameters: scope, limit.}}
  end

  test "scope/2 defaults to nil and requires a non-empty string" do
    assert Params.scope(%{}, "a.id") == {:ok, nil}
    assert Params.scope(%{"scope" => "Shop"}, "a.id") == {:ok, "Shop"}

    for bad <- ["", 1, true, nil, []] do
      assert Params.scope(%{"scope" => bad}, "a.id") ==
               {:error, ~s{Analysis "a.id" parameter "scope" needs a non-empty string.}}
    end
  end

  test "limit/3 applies the default and enforces 1 to 1000" do
    assert Params.limit(%{}, "a.id", 10) == {:ok, 10}
    assert Params.limit(%{"limit" => 1}, "a.id", 10) == {:ok, 1}
    assert Params.limit(%{"limit" => 1000}, "a.id", 10) == {:ok, 1000}

    for bad <- [0, 1001, -1, "5", 1.5, nil] do
      assert Params.limit(%{"limit" => bad}, "a.id", 10) ==
               {:error,
                ~s{Analysis "a.id" parameter "limit" needs a positive integer no larger than 1000.}}
    end
  end

  test "internal_segment/2 defaults to Internal and requires a non-empty string" do
    assert Params.internal_segment(%{}, "a.id") == {:ok, "Internal"}
    assert Params.internal_segment(%{"internal_segment" => "Private"}, "a.id") == {:ok, "Private"}

    for bad <- ["", 1, nil, []] do
      assert Params.internal_segment(%{"internal_segment" => bad}, "a.id") ==
               {:error,
                ~s{Analysis "a.id" parameter "internal_segment" needs a non-empty string.}}
    end
  end

  test "edge_kinds/3 defaults to all declared kinds and validates a non-empty list" do
    assert Params.edge_kinds(%{}, "a.id", ["remote_call", "macro"]) ==
             {:ok, ["macro", "remote_call"]}

    assert Params.edge_kinds(%{"edge_kinds" => ["remote_call"]}, "a.id", ["remote_call", "macro"]) ==
             {:ok, ["remote_call"]}

    for bad <- [[], ["remote_call", 1], "remote_call", nil, true] do
      assert Params.edge_kinds(%{"edge_kinds" => bad}, "a.id", ["remote_call"]) ==
               {:error,
                ~s{Analysis "a.id" parameter "edge_kinds" needs a non-empty array of edge kind names.}}
    end

    assert Params.edge_kinds(%{"edge_kinds" => ["bogus"]}, "a.id", ["remote_call", "macro"]) ==
             {:error,
              ~s{Unknown edge kind "bogus" for analysis "a.id". Declared edge kinds: macro, remote_call.}}

    assert Params.edge_kinds(%{"edge_kinds" => ["bogus"]}, "a.id", []) ==
             {:error,
              ~s{Unknown edge kind "bogus" for analysis "a.id". The run declares no edge kinds.}}

    assert Params.edge_kinds(%{}, "a.id", []) == {:ok, []}
  end

  test "allowed/3 defaults to an empty object and names unknown groups" do
    assert Params.allowed(%{}, "a.id", ["web", "shop"]) == {:ok, %{}}

    allowed = %{"web" => ["shop"], "shop" => []}

    assert Params.allowed(%{"allowed" => allowed}, "a.id", ["web", "shop", "dep"]) ==
             {:ok, allowed}

    for bad <- [[], ~s(text), %{"web" => "shop"}, %{"web" => [1]}, %{1 => ["web"]}] do
      assert Params.allowed(%{"allowed" => bad}, "a.id", ["web"]) ==
               {:error,
                ~s{Analysis "a.id" parameter "allowed" needs an object mapping group names to arrays of group names.}}
    end

    assert Params.allowed(%{"allowed" => %{"web" => ["bogus"]}}, "a.id", ["web", "shop"]) ==
             {:error,
              ~s{Analysis "a.id" parameter "allowed" names unknown group "bogus". Known groups: shop, web.}}

    assert Params.allowed(%{"allowed" => %{"bogus" => []}}, "a.id", []) ==
             {:error,
              ~s{Analysis "a.id" parameter "allowed" names unknown group "bogus". The run records no groups.}}
  end

  test "in_scope?/2 matches a namespace and its dotted children only" do
    assert Params.in_scope?("Foo.Bar", nil)
    assert Params.in_scope?("Foo", "Foo")
    assert Params.in_scope?("Foo.Bar", "Foo")
    assert Params.in_scope?("Foo.Bar.Baz", "Foo")
    refute Params.in_scope?("Food", "Foo")
    refute Params.in_scope?("Food.Bar", "Foo")
    refute Params.in_scope?("Foo", "Foo.Bar")
  end

  test "metadata helpers return the parameter descriptors" do
    assert Params.scope_meta()["name"] == "scope"
    assert Params.scope_meta()["type"] == "string"
    assert Params.scope_meta()["required"] == false
    assert Params.scope_meta()["default"] == nil

    assert Params.limit_meta(10)["name"] == "limit"
    assert Params.limit_meta(10)["default"] == 10
    assert Params.limit_meta(100)["default"] == 100

    assert Params.edge_kinds_meta("desc") == %{
             "name" => "edge_kinds",
             "type" => "array of strings",
             "required" => false,
             "default" => nil,
             "description" => "desc"
           }

    assert Params.allowed_meta()["name"] == "allowed"
    assert Params.allowed_meta()["default"] == %{}

    assert Params.internal_segment_meta()["name"] == "internal_segment"
    assert Params.internal_segment_meta()["default"] == "Internal"
  end

  test "dependency_kinds/3 selects dependency kinds by default and any declared kind by name" do
    kinds = [
      %{"name" => "remote_call"},
      %{"name" => "ecto_assoc", "dependency" => false},
      %{"name" => "macro", "dependency" => true}
    ]

    assert Params.dependency_kinds(%{}, "a.id", kinds) == {:ok, ["macro", "remote_call"]}

    assert Params.dependency_kinds(%{"edge_kinds" => ["ecto_assoc"]}, "a.id", kinds) ==
             {:ok, ["ecto_assoc"]}

    assert Params.dependency_kinds(%{"edge_kinds" => ["bogus"]}, "a.id", kinds) ==
             Params.edge_kinds(%{"edge_kinds" => ["bogus"]}, "a.id", [
               "ecto_assoc",
               "macro",
               "remote_call"
             ])
  end
end
