defmodule Gamio.Render.Table do
  @moduledoc """
  Renders one analysis result as a plain-text pipe table. Pure text
  composition over data.
  """

  @behaviour Gamio.Renderer

  @header "SEVERITY | ID | SUBJECT | TITLE | RATIONALE"
  @separator "--- | --- | --- | --- | ---"

  @impl true
  @doc """
  Returns the findings of `result` as a header, a separator and one
  pipe-separated line per finding, with carriage returns and newlines
  in cells replaced by spaces.
  """
  @spec render(map()) :: String.t()
  def render(result) do
    lines = Enum.map(result["findings"], &finding_line/1)
    Enum.join([@header, @separator | lines], "\n")
  end

  defp finding_line(finding) do
    finding
    |> cells()
    |> Enum.map_join(" | ", &cell/1)
  end

  defp cells(finding) do
    [
      finding["severity"],
      finding["id"],
      finding["subject"],
      finding["title"],
      finding["rationale"]
    ]
  end

  defp cell(nil), do: ""

  defp cell(value) do
    value
    |> to_string()
    |> String.replace("\r", " ")
    |> String.replace("\n", " ")
  end
end
