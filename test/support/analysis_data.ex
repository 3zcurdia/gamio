defmodule Gamio.Test.AnalysisData do
  @moduledoc """
  Test helper carrying one hand-built run snapshot that every analysis
  reads, in the shape the store snapshot callback returns.
  """

  alias Gamio.Test.HistoryData

  @doc """
  Returns the sample snapshot with imported coverage, issues and Ecto data.
  """
  @spec sample_with_imports() :: map()
  def sample_with_imports do
    base = sample()

    Map.merge(base, %{
      "phases" => [
        %{"language" => "elixir", "name" => "coverage", "status" => "ok"},
        %{"language" => "elixir", "name" => "ecto", "status" => "ok"},
        %{"language" => "elixir", "name" => "source", "status" => "ok"}
      ],
      "coverage" => [
        %{
          "language" => "elixir",
          "unit" => "Shop.Accounts",
          "symbol" => nil,
          "covered_lines" => 3,
          "relevant_lines" => 10
        },
        %{
          "language" => "elixir",
          "unit" => "Shop.Accounts",
          "symbol" => %{"name" => "create_user", "arity" => 1, "kind" => "def"},
          "covered_lines" => 2,
          "relevant_lines" => 8
        },
        %{
          "language" => "elixir",
          "unit" => "Shop.Billing",
          "symbol" => %{"name" => "charge", "arity" => 2, "kind" => "def"},
          "covered_lines" => 5,
          "relevant_lines" => 8
        }
      ],
      "issues" => [],
      "unresolved" => [],
      "edge_kinds" =>
        base["edge_kinds"] ++
          [
            %{
              "language" => "elixir",
              "name" => "ecto_assoc",
              "compile_time" => false,
              "meaning" => "an Ecto association between two schema modules",
              "dependency" => false
            }
          ],
      "edges" =>
        base["edges"] ++
          [
            %{
              "language" => "elixir",
              "kind" => "ecto_assoc",
              "from_unit" => "Shop.Accounts",
              "from_symbol" => nil,
              "to_unit" => "Shop.Billing",
              "to_symbol" => nil,
              "file" => "lib/shop/accounts.ex",
              "line" => 8
            }
          ]
    })
  end

  @doc """
  Returns the sample snapshot.
  """
  @spec sample() :: map()
  def sample do
    %{
      "history" => HistoryData.sample(),
      "languages" => ["elixir"],
      "edge_kinds" => [
        %{
          "language" => "elixir",
          "name" => "macro",
          "compile_time" => true,
          "meaning" => "a macro call"
        },
        %{
          "language" => "elixir",
          "name" => "remote_call",
          "compile_time" => false,
          "meaning" => "a remote call"
        }
      ],
      "groups" => [
        %{
          "language" => "elixir",
          "name" => "dep",
          "kind" => "otp_app",
          "path" => "deps/dep",
          "external" => true
        },
        %{
          "language" => "elixir",
          "name" => "shop",
          "kind" => "otp_app",
          "path" => ".",
          "external" => false
        },
        %{
          "language" => "elixir",
          "name" => "web",
          "kind" => "otp_app",
          "path" => "apps/web",
          "external" => false
        }
      ],
      "group_edges" => [
        %{"language" => "elixir", "from" => "shop", "to" => "dep", "kind" => "dependency"},
        %{"language" => "elixir", "from" => "web", "to" => "shop", "kind" => "dependency"}
      ],
      "units" => [
        %{
          "language" => "elixir",
          "name" => "Shop.Accounts",
          "kind" => "module",
          "group" => "shop",
          "file" => "lib/shop/accounts.ex",
          "line" => 1,
          "loc" => 520,
          "documented" => true
        },
        %{
          "language" => "elixir",
          "name" => "Shop.Accounts.Internal.Cache",
          "kind" => "module",
          "group" => "shop",
          "file" => "lib/shop/accounts/internal/cache.ex",
          "line" => 1,
          "loc" => 40,
          "documented" => false
        },
        %{
          "language" => "elixir",
          "name" => "Shop.Billing",
          "kind" => "module",
          "group" => "shop",
          "file" => "lib/shop/billing.ex",
          "line" => 1,
          "loc" => 210,
          "documented" => true
        },
        %{
          "language" => "elixir",
          "name" => "Shop.Ledger",
          "kind" => "module",
          "group" => "shop",
          "file" => "lib/shop/ledger.ex",
          "line" => 1,
          "loc" => 30,
          "documented" => true
        }
      ],
      "symbols" => [
        %{
          "language" => "elixir",
          "unit" => "Shop.Accounts",
          "name" => "create_user",
          "arity" => 1,
          "kind" => "def",
          "public" => true,
          "file" => "lib/shop/accounts.ex",
          "line_start" => 4,
          "line_end" => 20,
          "loc" => 17,
          "complexity" => 12,
          "documented" => false,
          "specced" => false
        },
        %{
          "language" => "elixir",
          "unit" => "Shop.Accounts",
          "name" => "validate",
          "arity" => 1,
          "kind" => "def",
          "public" => true,
          "file" => "lib/shop/accounts.ex",
          "line_start" => 22,
          "line_end" => 25,
          "loc" => 4,
          "complexity" => 3,
          "documented" => true,
          "specced" => false
        },
        %{
          "language" => "elixir",
          "unit" => "Shop.Billing",
          "name" => "charge",
          "arity" => 2,
          "kind" => "def",
          "public" => true,
          "file" => "lib/shop/billing.ex",
          "line_start" => 3,
          "line_end" => 12,
          "loc" => 10,
          "complexity" => 8,
          "documented" => true,
          "specced" => true
        },
        %{
          "language" => "elixir",
          "unit" => "Shop.Billing",
          "name" => "unused",
          "arity" => 0,
          "kind" => "def",
          "public" => true,
          "file" => "lib/shop/billing.ex",
          "line_start" => 14,
          "line_end" => 16,
          "loc" => 3,
          "complexity" => 1,
          "documented" => true,
          "specced" => true
        }
      ],
      "edges" => [
        %{
          "language" => "elixir",
          "kind" => "remote_call",
          "from_unit" => "Shop.Accounts",
          "from_symbol" => nil,
          "to_unit" => "Shop.Billing",
          "to_symbol" => %{"name" => "charge", "arity" => 2},
          "file" => "lib/shop/accounts.ex",
          "line" => 8
        },
        %{
          "language" => "elixir",
          "kind" => "macro",
          "from_unit" => "Shop.Accounts",
          "from_symbol" => nil,
          "to_unit" => "Shop.Ledger",
          "to_symbol" => nil,
          "file" => "lib/shop/accounts.ex",
          "line" => 9
        },
        %{
          "language" => "elixir",
          "kind" => "remote_call",
          "from_unit" => "Shop.Billing",
          "from_symbol" => nil,
          "to_unit" => "Shop.Accounts",
          "to_symbol" => %{"name" => "create_user", "arity" => 1},
          "file" => "lib/shop/billing.ex",
          "line" => 6
        },
        %{
          "language" => "elixir",
          "kind" => "macro",
          "from_unit" => "Shop.Billing",
          "from_symbol" => nil,
          "to_unit" => "Shop.Accounts",
          "to_symbol" => nil,
          "file" => "lib/shop/billing.ex",
          "line" => 7
        },
        %{
          "language" => "elixir",
          "kind" => "remote_call",
          "from_unit" => "Shop.Billing",
          "from_symbol" => nil,
          "to_unit" => "Shop.Accounts.Internal.Cache",
          "to_symbol" => nil,
          "file" => "lib/shop/billing.ex",
          "line" => 10
        }
      ]
    }
  end
end
