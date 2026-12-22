defmodule Gamio.Centrality do
  @moduledoc """
  Degree centrality of a directed graph whose vertices are strings.

  An edge `{from, to}` means `from` depends on `to`. It is a pure
  function: the same graph, in any input order, gives the same result.
  """

  @doc """
  Counts the distinct directed edges incident to each vertex.

  Self-edges, duplicate edges and edges to unknown vertices are ignored.
  Every vertex appears in the result with its in-degree, out-degree and
  total degree.

  ## Examples

      iex> Gamio.Centrality.degree_centrality(["A", "B", "C"], [{"A", "B"}, {"A", "B"}, {"B", "C"}, {"A", "A"}])
      %{
        "A" => %{in_degree: 0, out_degree: 1, degree: 1},
        "B" => %{in_degree: 1, out_degree: 1, degree: 2},
        "C" => %{in_degree: 1, out_degree: 0, degree: 1}
      }
  """
  @spec degree_centrality([String.t()], [{String.t(), String.t()}]) :: %{
          String.t() => %{
            in_degree: non_neg_integer(),
            out_degree: non_neg_integer(),
            degree: non_neg_integer()
          }
        }
  def degree_centrality(vertices, edges) do
    vertices = Enum.uniq(vertices)
    known = MapSet.new(vertices)

    kept =
      edges
      |> Enum.filter(fn {from, to} ->
        from != to and MapSet.member?(known, from) and MapSet.member?(known, to)
      end)
      |> Enum.uniq()
      |> Enum.sort()

    initial = Map.new(vertices, &{&1, %{in_degree: 0, out_degree: 0, degree: 0}})

    counted =
      Enum.reduce(kept, initial, fn {from, to}, acc ->
        acc
        |> Map.update!(from, fn entry -> %{entry | out_degree: entry.out_degree + 1} end)
        |> Map.update!(to, fn entry -> %{entry | in_degree: entry.in_degree + 1} end)
      end)

    Map.new(counted, fn {vertex, entry} ->
      {vertex, %{entry | degree: entry.in_degree + entry.out_degree}}
    end)
  end
end
