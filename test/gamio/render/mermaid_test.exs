defmodule Gamio.Render.MermaidTest do
  use ExUnit.Case, async: true

  alias Gamio.Render.Mermaid

  test "graph/1 renders sorted nodes and edges as Mermaid text" do
    data = %{
      "nodes" => [
        %{"language" => "elixir", "name" => "Shop.Billing"},
        %{"language" => "elixir", "name" => "Shop.Accounts"}
      ],
      "edges" => [
        %{
          "language" => "elixir",
          "kind" => "import",
          "from_unit" => "Shop.Billing",
          "to_unit" => "Shop.Accounts",
          "count" => 1,
          "file" => "lib/shop/billing.ex",
          "line" => 1
        },
        %{
          "language" => "elixir",
          "kind" => "remote_call",
          "from_unit" => "Shop.Accounts",
          "to_unit" => "Shop.Billing",
          "count" => 3,
          "file" => "lib/shop/accounts.ex",
          "line" => 7
        }
      ]
    }

    assert Mermaid.graph(data) ==
             Enum.join(
               [
                 "flowchart LR",
                 ~s{  n0["Shop.Accounts"]},
                 ~s{  n1["Shop.Billing"]},
                 "  n0 -->|remote_call| n1",
                 "  n1 -->|import| n0"
               ],
               "\n"
             )
  end

  test "graph/1 returns just the header for an empty graph" do
    assert Mermaid.graph(%{"nodes" => [], "edges" => []}) == "flowchart LR"
  end

  test "graph/1 replaces double quotes and pipes in labels" do
    data = %{
      "nodes" => [%{"language" => "elixir", "name" => ~s{A"B|C}}],
      "edges" => []
    }

    assert Mermaid.graph(data) == ~s{flowchart LR\n  n0["A'B'C"]}
  end

  test "implements the renderer behaviour by delegating to graph/1" do
    data = %{
      "nodes" => [
        %{"language" => "elixir", "name" => "Shop.Billing"},
        %{"language" => "elixir", "name" => "Shop.Accounts"}
      ],
      "edges" => [
        %{
          "language" => "elixir",
          "kind" => "remote_call",
          "from_unit" => "Shop.Accounts",
          "to_unit" => "Shop.Billing",
          "count" => 1,
          "file" => "lib/shop/accounts.ex",
          "line" => 7
        }
      ]
    }

    assert Mermaid.render(data) == Mermaid.graph(data)

    assert Gamio.Renderer in (Mermaid.module_info(:attributes)[:behaviour] || [])
    assert Gamio.Renderer.behaviour_info(:callbacks) == [render: 1]
  end
end
