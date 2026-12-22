defmodule Gamio.DSM do
  @moduledoc """
  DSM triangularization of a directed graph whose vertices are strings.

  An edge `{from, to}` means `from` depends on `to`. The result orders
  dependencies before their dependents and lists the cyclic groups. It is
  a pure function: the same graph, in any input order, gives the same
  result.
  """

  @doc """
  Orders `vertices` so that dependencies come before dependents, and
  returns every strongly connected component with more than one member as
  a sorted list in `groups` (sorted by first member).

  Self-edges, duplicate edges and edges to unknown vertices are ignored.
  Inside a cyclic group, `order` lists the members by in-group out-degree
  minus in-group in-degree (smallest first), then by name.

  ## Examples

      iex> Gamio.DSM.triangularize(["A", "B", "C"], [{"A", "B"}, {"B", "C"}])
      %{order: ["C", "B", "A"], groups: []}

      iex> Gamio.DSM.triangularize(["B", "A"], [{"A", "B"}, {"B", "A"}, {"A", "A"}])
      %{order: ["A", "B"], groups: [["A", "B"]]}
  """
  @spec triangularize([String.t()], [{String.t(), String.t()}]) ::
          %{order: [String.t()], groups: [[String.t()]]}
  def triangularize(vertices, edges) do
    vertices = vertices |> Enum.uniq() |> Enum.sort()
    known = MapSet.new(vertices)

    edges =
      edges
      |> Enum.filter(fn {from, to} ->
        from != to and MapSet.member?(known, from) and MapSet.member?(known, to)
      end)
      |> Enum.uniq()
      |> Enum.sort()

    components =
      vertices
      |> strong_components(adjacency(vertices, edges))
      |> Enum.map(&Enum.sort/1)
      |> Enum.sort()

    groups = Enum.filter(components, &match?([_, _ | _], &1))
    order = components |> condensation_order(edges) |> Enum.flat_map(&layer(&1, edges))
    %{order: order, groups: groups}
  end

  defp adjacency(vertices, edges) do
    empty = Map.new(vertices, &{&1, []})

    edges
    |> Enum.reduce(empty, fn {from, to}, acc -> Map.update!(acc, from, &[to | &1]) end)
    |> Map.new(fn {vertex, targets} -> {vertex, Enum.sort(targets)} end)
  end

  defp strong_components(vertices, adjacency) do
    state = %{
      index: 0,
      indices: %{},
      lowlinks: %{},
      stack: [],
      on_stack: MapSet.new(),
      components: []
    }

    vertices
    |> Enum.reduce(state, fn vertex, acc ->
      if Map.has_key?(acc.indices, vertex), do: acc, else: connect(vertex, adjacency, acc)
    end)
    |> Map.fetch!(:components)
  end

  defp connect(vertex, adjacency, state) do
    state = %{
      state
      | index: state.index + 1,
        indices: Map.put(state.indices, vertex, state.index),
        lowlinks: Map.put(state.lowlinks, vertex, state.index),
        stack: [vertex | state.stack],
        on_stack: MapSet.put(state.on_stack, vertex)
    }

    state = Enum.reduce(Map.fetch!(adjacency, vertex), state, &visit(vertex, &1, adjacency, &2))

    if Map.fetch!(state.lowlinks, vertex) == Map.fetch!(state.indices, vertex) do
      pop_component(vertex, state, [])
    else
      state
    end
  end

  defp visit(vertex, next, adjacency, state) do
    cond do
      not Map.has_key?(state.indices, next) ->
        state = connect(next, adjacency, state)
        lower(state, vertex, Map.fetch!(state.lowlinks, next))

      MapSet.member?(state.on_stack, next) ->
        lower(state, vertex, Map.fetch!(state.indices, next))

      true ->
        state
    end
  end

  defp lower(state, vertex, value) do
    %{state | lowlinks: Map.update!(state.lowlinks, vertex, &min(&1, value))}
  end

  defp pop_component(root, %{stack: [top | rest]} = state, members) do
    state = %{state | stack: rest, on_stack: MapSet.delete(state.on_stack, top)}

    if top == root do
      %{state | components: [[top | members] | state.components]}
    else
      pop_component(root, state, [top | members])
    end
  end

  defp condensation_order(components, edges) do
    owner = for component <- components, member <- component, into: %{}, do: {member, component}

    dependencies =
      edges
      |> Enum.map(fn {from, to} -> {Map.fetch!(owner, from), Map.fetch!(owner, to)} end)
      |> Enum.reject(fn {from, to} -> from == to end)
      |> Enum.uniq()

    remaining =
      Map.new(components, fn component ->
        {component, Enum.count(dependencies, fn {from, _to} -> from == component end)}
      end)

    dependents = Enum.group_by(dependencies, fn {_from, to} -> to end, fn {from, _to} -> from end)
    ready = for {component, 0} <- remaining, do: component
    kahn(Enum.sort(ready), remaining, dependents, [])
  end

  defp kahn([], _remaining, _dependents, done), do: Enum.reverse(done)

  defp kahn([next | ready], remaining, dependents, done) do
    {ready, remaining} =
      dependents
      |> Map.get(next, [])
      |> Enum.reduce({ready, remaining}, &release/2)

    kahn(Enum.sort(ready), remaining, dependents, [next | done])
  end

  defp release(dependent, {ready, remaining}) do
    remaining = Map.update!(remaining, dependent, &(&1 - 1))

    if Map.fetch!(remaining, dependent) == 0 do
      {[dependent | ready], remaining}
    else
      {ready, remaining}
    end
  end

  defp layer([_single] = component, _edges), do: component

  defp layer(component, edges) do
    members = MapSet.new(component)

    inner =
      Enum.filter(edges, fn {from, to} ->
        MapSet.member?(members, from) and MapSet.member?(members, to)
      end)

    Enum.sort_by(component, fn member ->
      out_degree = Enum.count(inner, fn {from, _to} -> from == member end)
      in_degree = Enum.count(inner, fn {_from, to} -> to == member end)
      {out_degree - in_degree, member}
    end)
  end
end
