defmodule Gamio.Selection do
  @moduledoc """
  Selects the part of a run snapshot that a command works on: with or without
  test units, and the names inside a scope. Pure functions over data.
  """

  @typedoc """
  A resolved scope: everything, a namespace, or a fixed set of names.
  """
  @type scope :: nil | String.t() | MapSet.t(String.t())

  @doc """
  Removes the units an extractor marked with the attribute `test`, with their
  symbols, coverage and every edge that touches them. Returns the snapshot
  unchanged when `include?` is true.
  """
  @spec tests(map(), boolean()) :: map()
  def tests(snapshot, true), do: snapshot

  def tests(snapshot, false) do
    {tests, units} = Enum.split_with(snapshot["units"], &("test" in Map.get(&1, "flags", [])))
    names = MapSet.new(tests, &{&1["language"], &1["name"]})
    test? = fn row, key -> MapSet.member?(names, {row["language"], row[key]}) end

    Map.merge(snapshot, %{
      "units" => units,
      "symbols" => Enum.reject(snapshot["symbols"], &test?.(&1, "unit")),
      "coverage" => Enum.reject(Map.get(snapshot, "coverage", []), &test?.(&1, "unit")),
      "edges" =>
        Enum.reject(snapshot["edges"], &(test?.(&1, "from_unit") or test?.(&1, "to_unit")))
    })
  end

  @doc """
  Resolves a scope written by the caller: `group:NAME` becomes the names of
  that group and of its units, and any other value is a namespace.
  """
  @spec resolve_scope(map(), String.t() | nil) :: {:ok, scope()} | {:error, String.t()}
  def resolve_scope(snapshot, "group:" <> group) do
    if Enum.any?(snapshot["groups"], &(&1["name"] == group)) do
      units = for unit <- snapshot["units"], unit["group"] == group, do: unit["name"]
      {:ok, MapSet.new([group | units])}
    else
      names = snapshot["groups"] |> Enum.map(& &1["name"]) |> Enum.uniq() |> Enum.join(", ")
      {:error, ~s(Unknown group "#{group}" in the scope. The groups of the run: #{names}.)}
    end
  end

  def resolve_scope(_snapshot, scope), do: {:ok, scope}

  @doc """
  Returns whether `name` is inside `scope`: always for `nil`, a member of a
  set, or equal to a namespace or under it after a dot.

  ## Examples

      iex> Gamio.Selection.in_scope?("Shop.Cart", "Shop")
      true

      iex> Gamio.Selection.in_scope?("Shopping", "Shop")
      false
  """
  @spec in_scope?(String.t(), scope()) :: boolean()
  def in_scope?(_name, nil), do: true
  def in_scope?(name, %MapSet{} = names), do: MapSet.member?(names, name)
  def in_scope?(name, scope), do: name == scope or String.starts_with?(name, scope <> ".")
end
