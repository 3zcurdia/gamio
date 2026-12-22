defmodule Gamio.Render.Markdown do
  @moduledoc """
  Renders a report document map, or one analysis result, as Markdown
  text. Pure text composition over data: no template is evaluated and
  no shell command runs.
  """

  @behaviour Gamio.Renderer

  alias Gamio.Render.Mermaid

  @impl true
  @doc """
  Renders a report document: header, dependency graph, optional Ecto
  association graph and one section per analysis, in order.
  """
  @spec render(map()) :: String.t()
  def render(document) do
    blocks = [header(document), graph_block("Dependency graph", document["graph"])]

    blocks = ecto_block(blocks, document["ecto_graph"])
    section_blocks = Enum.map(document["sections"], &section_block/1)
    Enum.join(blocks ++ section_blocks, "\n\n")
  end

  @doc """
  Renders one analysis result (`run_id`, `analysis` and `findings`) as a
  Markdown document.
  """
  @spec findings(map()) :: String.t()
  def findings(result) do
    header = "# Analysis: #{result["analysis"]}\n\n- Run: #{result["run_id"]}"

    blocks =
      case result["findings"] do
        [] -> [header, "No findings."]
        findings -> [header | Enum.map(findings, &finding_block(&1, "##"))]
      end

    Enum.join(blocks, "\n\n")
  end

  defp header(document) do
    run = document["run"]
    scope = document["scope"] || "all"

    Enum.join(
      [
        "# Gamio report: #{document["profile"]}",
        "",
        "- Run: #{run["id"]}",
        "- Root: #{run["root"]}",
        "- Git SHA: #{run["git_sha"]}",
        "- Scope: #{scope}"
      ],
      "\n"
    )
  end

  defp ecto_block(blocks, nil), do: blocks

  defp ecto_block(blocks, ecto_graph) do
    blocks ++ [graph_block("Ecto association graph", ecto_graph)]
  end

  defp graph_block(title, graph) do
    block = "## #{title}\n\n```mermaid\n#{Mermaid.graph(graph)}\n```"
    shown = length(graph["nodes"])
    total = graph["total_nodes"]

    if shown < total do
      block <> "\n\nGraph truncated: showing #{shown} of #{total} units."
    else
      block
    end
  end

  defp section_block(section) do
    "## #{section["id"]}\n\nQuestion: #{section["question"]}\n\n#{showing_line(section)}#{section_body(section)}"
  end

  defp showing_line(section) do
    total = Map.get(section, "total")
    shown = length(section["findings"])

    if is_integer(total) and total > shown do
      "Showing #{shown} of #{total} findings.\n\n"
    else
      ""
    end
  end

  defp section_body(%{"status" => "missing", "message" => message}) do
    "Not collected: #{message}"
  end

  defp section_body(%{"findings" => []}), do: "No findings."

  defp section_body(%{"findings" => findings}) do
    Enum.map_join(findings, "\n\n", &finding_block(&1, "###"))
  end

  defp finding_block(finding, marker) do
    Enum.join(
      [
        "#{marker} #{finding["title"]}: #{finding["subject"]}",
        "",
        "- Severity: #{finding["severity"]}",
        "- ID: #{finding["id"]}",
        "- Metrics: #{format_metrics(finding["metrics"])}",
        "- Evidence: #{format_evidence(finding["evidence"])}",
        "- Rationale: #{finding["rationale"]}"
      ],
      "\n"
    )
  end

  defp format_metrics(metrics) do
    metrics
    |> Enum.sort_by(fn {key, _value} -> key end)
    |> Enum.map_join(", ", fn {key, value} -> "#{key}=#{format_value(value)}" end)
  end

  defp format_value(value) when is_binary(value), do: value
  defp format_value(value) when is_boolean(value), do: if(value, do: "true", else: "false")
  defp format_value(value) when is_integer(value), do: Integer.to_string(value)
  defp format_value(nil), do: "null"

  defp format_value(value) when is_list(value) do
    "[" <> Enum.map_join(value, ", ", &format_value/1) <> "]"
  end

  defp format_value(value) when is_map(value) do
    pairs =
      value
      |> Enum.sort_by(fn {key, _item} -> key end)
      |> Enum.map_join(", ", fn {key, item} -> "#{key}=#{format_value(item)}" end)

    "{" <> pairs <> "}"
  end

  defp format_value(value), do: inspect(value)

  defp format_evidence([]), do: "none"

  defp format_evidence(evidence) do
    Enum.map_join(evidence, ", ", fn entry ->
      case entry["line"] do
        nil -> entry["file"]
        line -> entry["file"] <> ":" <> Integer.to_string(line)
      end
    end)
  end
end
