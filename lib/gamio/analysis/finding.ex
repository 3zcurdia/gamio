defmodule Gamio.Analysis.Finding do
  @moduledoc """
  Builds the findings every analysis returns.

  A finding carries the seven required fields. Its evidence is sorted
  by file and line, keeps at most 20 entries, and its metrics always
  carry `evidence_total`, the count before the cap.
  """

  @severities ["low", "medium", "high"]

  @doc """
  Builds one finding from its id, severity, title, subject, metrics,
  evidence and rationale.

  Raises `ArgumentError` naming an unknown severity.
  """
  @spec new(String.t(), String.t(), String.t(), String.t(), map(), [map()], String.t()) ::
          Gamio.Analysis.finding()
  def new(id, severity, title, subject, metrics, evidence, rationale) do
    if severity not in @severities do
      raise ArgumentError, "Unknown finding severity: #{inspect(severity)}."
    end

    sorted =
      evidence
      |> Enum.filter(&is_binary(&1["file"]))
      |> Enum.map(fn entry -> %{"file" => entry["file"], "line" => Map.get(entry, "line")} end)
      |> Enum.uniq()
      |> Enum.sort_by(fn entry -> {entry["file"], line_sort(entry["line"])} end)

    %{
      "id" => id,
      "severity" => severity,
      "title" => title,
      "subject" => subject,
      "metrics" => Map.put(metrics, "evidence_total", length(sorted)),
      "evidence" => Enum.take(sorted, 20),
      "rationale" => rationale
    }
  end

  defp line_sort(line) when is_integer(line), do: {0, line}
  defp line_sort(_line), do: {1, 0}
end
