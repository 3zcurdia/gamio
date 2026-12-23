defmodule Gamio.Render.MatrixText do
  @moduledoc """
  Renders a dependency matrix (`Gamio.Matrix`) as plain text with aligned
  columns. Pure: it reads only its argument.
  """

  @behaviour Gamio.Renderer

  @doc """
  Returns one line of column numbers and one line per row: its number, its
  name, the number of references to each column, `.` for none and `#` on the
  diagonal.
  """
  @impl true
  @spec render(map()) :: String.t()
  def render(%{"units" => units, "cells" => cells}) do
    counts = Map.new(cells, &{{&1["row"], &1["column"]}, to_string(&1["count"])})
    size = length(units)
    digits = size |> to_string() |> String.length()
    names = units |> Enum.map(&String.length/1) |> Enum.max(fn -> 0 end)
    width = Enum.max([digits | counts |> Map.values() |> Enum.map(&String.length/1)])
    columns = Enum.take(1..max(size, 1), size)

    header = [String.duplicate(" ", digits + 1 + names) | Enum.map(columns, &pad(&1, width))]

    rows =
      for {name, row} <- Enum.with_index(units, 1) do
        marks = Enum.map(columns, &pad(mark(counts, row, &1), width))
        [pad(row, digits) <> " " <> String.pad_trailing(name, names) | marks]
      end

    Enum.map_join([header | rows], "\n", &Enum.join(&1, " "))
  end

  defp mark(_counts, index, index), do: "#"
  defp mark(counts, row, column), do: Map.get(counts, {row, column}, ".")

  defp pad(value, width), do: value |> to_string() |> String.pad_leading(width)
end
