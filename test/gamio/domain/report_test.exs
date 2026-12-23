defmodule Gamio.ReportTest do
  use ExUnit.Case, async: true

  alias Gamio.Report
  alias Gamio.Test.AnalysisData

  defp run, do: %{"id" => 1, "root" => "/tmp/r", "git_sha" => "abc123"}

  test "build/5 composes the document with a collapsed dependency graph" do
    doc = Report.build("overview", nil, run(), AnalysisData.sample_with_imports(), [])

    assert doc["profile"] == "overview"
    assert doc["scope"] == nil
    assert doc["run"] == run()
    assert doc["sections"] == []
    assert doc["ecto_graph"] == nil
    assert doc["graph"]["total_nodes"] == 4

    assert Enum.map(doc["graph"]["nodes"], & &1["name"]) == [
             "Shop.Accounts",
             "Shop.Accounts.Internal.Cache",
             "Shop.Billing",
             "Shop.Ledger"
           ]

    assert doc["graph"]["edges"] == [
             %{
               "language" => "elixir",
               "kind" => "remote_call",
               "from_unit" => "Shop.Accounts",
               "to_unit" => "Shop.Billing",
               "count" => 1,
               "file" => "lib/shop/accounts.ex",
               "line" => 8
             },
             %{
               "language" => "elixir",
               "kind" => "macro",
               "from_unit" => "Shop.Accounts",
               "to_unit" => "Shop.Ledger",
               "count" => 1,
               "file" => "lib/shop/accounts.ex",
               "line" => 9
             },
             %{
               "language" => "elixir",
               "kind" => "macro",
               "from_unit" => "Shop.Billing",
               "to_unit" => "Shop.Accounts",
               "count" => 1,
               "file" => "lib/shop/billing.ex",
               "line" => 7
             },
             %{
               "language" => "elixir",
               "kind" => "remote_call",
               "from_unit" => "Shop.Billing",
               "to_unit" => "Shop.Accounts",
               "count" => 1,
               "file" => "lib/shop/billing.ex",
               "line" => 6
             },
             %{
               "language" => "elixir",
               "kind" => "remote_call",
               "from_unit" => "Shop.Billing",
               "to_unit" => "Shop.Accounts.Internal.Cache",
               "count" => 1,
               "file" => "lib/shop/billing.ex",
               "line" => 10
             }
           ]
  end

  test "build/5 collapses repeated references into one edge with a count" do
    data = AnalysisData.sample()

    data = %{
      data
      | "edges" =>
          data["edges"] ++
            [
              %{
                "language" => "elixir",
                "kind" => "remote_call",
                "from_unit" => "Shop.Accounts",
                "from_symbol" => nil,
                "to_unit" => "Shop.Billing",
                "to_symbol" => nil,
                "file" => "lib/shop/accounts.ex",
                "line" => 3
              }
            ]
    }

    doc = Report.build("overview", nil, run(), data, [])

    edge =
      Enum.find(doc["graph"]["edges"], fn edge ->
        edge["from_unit"] == "Shop.Accounts" and edge["to_unit"] == "Shop.Billing" and
          edge["kind"] == "remote_call"
      end)

    assert edge["count"] == 2
    assert edge["file"] == "lib/shop/accounts.ex"
    assert edge["line"] == 3
  end

  test "build/5 keeps at most 100 nodes, ranked by edge count" do
    units =
      for i <- 0..100 do
        %{
          "language" => "elixir",
          "group" => "u",
          "loc" => 1,
          "name" => "U" <> String.pad_leading(Integer.to_string(i), 3, "0")
        }
      end

    edge = %{
      "language" => "elixir",
      "kind" => "remote_call",
      "from_unit" => "U050",
      "from_symbol" => nil,
      "to_unit" => "U100",
      "to_symbol" => nil,
      "file" => "lib/u.ex",
      "line" => 1
    }

    snapshot = %{
      "edge_kinds" => [%{"language" => "elixir", "name" => "remote_call"}],
      "groups" => [%{"language" => "elixir", "name" => "u", "external" => false}],
      "group_edges" => [],
      "units" => units,
      "edges" => [edge]
    }

    doc = Report.build("overview", nil, run(), snapshot, [])
    names = Enum.map(doc["graph"]["nodes"], & &1["name"])

    assert length(doc["graph"]["nodes"]) == 100
    assert doc["graph"]["total_nodes"] == 101
    assert "U100" in names
    refute "U099" in names
    assert length(doc["graph"]["edges"]) == 1
  end

  test "build/5 draws the Ecto graph from an ok data.ecto_graph section" do
    finding = %{
      "id" => "data.ecto_graph",
      "severity" => "low",
      "title" => "Ecto association graph",
      "subject" => "Ecto schema graph",
      "metrics" => %{
        "nodes" => ["Shop.Accounts", "Shop.Billing"],
        "edges" => [
          %{
            "from_unit" => "Shop.Accounts",
            "to_unit" => "Shop.Billing",
            "kind" => "belongs_to",
            "name" => "biller",
            "file" => "lib/shop/accounts.ex",
            "line" => 8
          }
        ],
        "evidence_total" => 1
      },
      "evidence" => [%{"file" => "lib/shop/accounts.ex", "line" => 8}],
      "rationale" =>
        "2 Ecto schema modules with 1 associations between them; 0 schemas have none."
    }

    section = %{
      "id" => "data.ecto_graph",
      "question" => "How are Ecto schemas associated?",
      "status" => "ok",
      "message" => nil,
      "total" => 1,
      "findings" => [finding]
    }

    doc = Report.build("overview", nil, run(), AnalysisData.sample_with_imports(), [section])

    assert doc["ecto_graph"] == %{
             "nodes" => [
               %{"language" => "elixir", "name" => "Shop.Accounts"},
               %{"language" => "elixir", "name" => "Shop.Billing"}
             ],
             "edges" => [
               %{
                 "language" => "elixir",
                 "kind" => "belongs_to biller",
                 "from_unit" => "Shop.Accounts",
                 "to_unit" => "Shop.Billing",
                 "count" => 1,
                 "file" => "lib/shop/accounts.ex",
                 "line" => 8
               }
             ],
             "total_nodes" => 2
           }

    risk = Report.build("risk", nil, run(), AnalysisData.sample_with_imports(), [section])
    assert risk["ecto_graph"] == nil

    missing_section = %{section | "status" => "missing"}

    missing =
      Report.build("overview", nil, run(), AnalysisData.sample_with_imports(), [missing_section])

    assert missing["ecto_graph"] == nil
  end

  test "build/5 filters graph nodes by namespace scope" do
    doc = Report.build("overview", "Shop.Accounts", run(), AnalysisData.sample_with_imports(), [])

    assert Enum.map(doc["graph"]["nodes"], & &1["name"]) == [
             "Shop.Accounts",
             "Shop.Accounts.Internal.Cache"
           ]

    assert doc["graph"]["edges"] == []
  end
end
