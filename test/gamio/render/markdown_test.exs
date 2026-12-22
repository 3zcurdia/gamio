defmodule Gamio.Render.MarkdownTest do
  use ExUnit.Case, async: true

  alias Gamio.Render.Markdown

  defp finding do
    %{
      "id" => "size.largest_modules:Shop.Accounts",
      "severity" => "high",
      "title" => "Large module",
      "subject" => "Shop.Accounts",
      "metrics" => %{"loc" => 20, "symbols" => 2},
      "evidence" => [%{"file" => "lib/a.ex", "line" => 1}],
      "rationale" => "Ranked by lines of code; 20 lines across 2 symbols."
    }
  end

  defp document do
    %{
      "profile" => "overview",
      "scope" => nil,
      "run" => %{"id" => 1, "root" => "/tmp/r", "git_sha" => "abc123"},
      "graph" => %{
        "nodes" => [
          %{"language" => "elixir", "name" => "Shop.Accounts"},
          %{"language" => "elixir", "name" => "Shop.Billing"}
        ],
        "edges" => [
          %{
            "language" => "elixir",
            "kind" => "remote_call",
            "from_unit" => "Shop.Accounts",
            "to_unit" => "Shop.Billing",
            "count" => 1,
            "file" => "lib/a.ex",
            "line" => 2
          }
        ],
        "total_nodes" => 2
      },
      "ecto_graph" => %{
        "nodes" => [%{"language" => "elixir", "name" => "Shop.Post"}],
        "edges" => [],
        "total_nodes" => 1
      },
      "sections" => [
        %{
          "id" => "size.largest_modules",
          "question" => "Where is the bulk of the code?",
          "status" => "ok",
          "message" => nil,
          "findings" => [finding()]
        },
        %{
          "id" => "data.ecto_graph",
          "question" => "How are Ecto schemas associated?",
          "status" => "missing",
          "message" =>
            "This run has no Ecto association data. Run gamio collect with --phases ecto.",
          "findings" => []
        }
      ]
    }
  end

  test "render/1 renders a report document with header, graph, ecto graph and sections" do
    expected =
      Enum.join(
        [
          "# Gamio report: overview",
          "",
          "- Run: 1",
          "- Root: /tmp/r",
          "- Git SHA: abc123",
          "- Scope: all",
          "",
          "## Dependency graph",
          "",
          "```mermaid",
          "flowchart LR",
          ~s{  n0["Shop.Accounts"]},
          ~s{  n1["Shop.Billing"]},
          "  n0 -->|remote_call| n1",
          "```",
          "",
          "## Ecto association graph",
          "",
          "```mermaid",
          "flowchart LR",
          ~s{  n0["Shop.Post"]},
          "```",
          "",
          "## size.largest_modules",
          "",
          "Question: Where is the bulk of the code?",
          "",
          "### Large module: Shop.Accounts",
          "",
          "- Severity: high",
          "- ID: size.largest_modules:Shop.Accounts",
          "- Metrics: loc=20, symbols=2",
          "- Evidence: lib/a.ex:1",
          "- Rationale: Ranked by lines of code; 20 lines across 2 symbols.",
          "",
          "## data.ecto_graph",
          "",
          "Question: How are Ecto schemas associated?",
          "",
          "Not collected: This run has no Ecto association data. Run gamio collect with --phases ecto."
        ],
        "\n"
      )

    assert Markdown.render(document()) == expected
  end

  test "render/1 prints the truncation line under a cut graph" do
    doc = %{
      document()
      | "graph" => %{
          "nodes" => [%{"language" => "elixir", "name" => "Shop.Accounts"}],
          "edges" => [],
          "total_nodes" => 3
        }
    }

    assert Markdown.render(doc) =~
             "flowchart LR\n  n0[\"Shop.Accounts\"]\n```\n\nGraph truncated: showing 1 of 3 units.\n\n## Ecto association graph"
  end

  test "render/1 renders a scoped header and no findings" do
    doc = %{
      document()
      | "scope" => "Shop",
        "ecto_graph" => nil,
        "sections" => [
          %{
            "id" => "size.largest_modules",
            "question" => "Where is the bulk of the code?",
            "status" => "ok",
            "message" => nil,
            "findings" => []
          }
        ]
    }

    text = Markdown.render(doc)
    assert text =~ "- Scope: Shop"

    assert text =~
             "## size.largest_modules\n\nQuestion: Where is the bulk of the code?\n\nNo findings."

    refute text =~ "Ecto association graph"
  end

  test "render/1 formats list, map and nil metric values deterministically" do
    metric_finding = %{
      finding()
      | "metrics" => %{
          "members" => ["A", "B"],
          "meta" => %{"b" => 1, "a" => nil},
          "size" => 2
        }
    }

    doc = %{
      document()
      | "sections" => [
          %{
            "id" => "size.largest_modules",
            "question" => "Where is the bulk of the code?",
            "status" => "ok",
            "message" => nil,
            "findings" => [metric_finding]
          }
        ]
    }

    assert Markdown.render(doc) =~ "- Metrics: members=[A, B], meta={a=null, b=1}, size=2"
  end

  test "findings/1 renders an analysis result as a Markdown document" do
    result = %{"run_id" => 1, "analysis" => "size.largest_modules", "findings" => [finding()]}

    expected =
      Enum.join(
        [
          "# Analysis: size.largest_modules",
          "",
          "- Run: 1",
          "",
          "## Large module: Shop.Accounts",
          "",
          "- Severity: high",
          "- ID: size.largest_modules:Shop.Accounts",
          "- Metrics: loc=20, symbols=2",
          "- Evidence: lib/a.ex:1",
          "- Rationale: Ranked by lines of code; 20 lines across 2 symbols."
        ],
        "\n"
      )

    text = Markdown.findings(result)

    assert text == expected

    empty =
      Markdown.findings(%{"run_id" => 1, "analysis" => "size.largest_modules", "findings" => []})

    assert String.ends_with?(empty, "\n\nNo findings.")
  end

  test "render/1 prints Showing N of M findings under a truncated section" do
    section = %{
      "id" => "size.largest_modules",
      "question" => "Where is the bulk of the code?",
      "status" => "ok",
      "message" => nil,
      "total" => 3,
      "findings" => [finding()]
    }

    doc = %{document() | "sections" => [section], "ecto_graph" => nil}
    text = Markdown.render(doc)

    assert text =~
             "Question: Where is the bulk of the code?\n\nShowing 1 of 3 findings.\n\n### Large module:"
  end

  test "implements the renderer behaviour" do
    Code.ensure_loaded!(Markdown)
    assert function_exported?(Markdown, :render, 1)
    assert Gamio.Renderer in (Markdown.module_info(:attributes)[:behaviour] || [])
  end
end
