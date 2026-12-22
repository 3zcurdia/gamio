defmodule Gamio.Test.HistoryData do
  @moduledoc """
  Test helper carrying one hand-built git history snapshot that the history
  analyses read, in the shape the store snapshot callback returns.
  """

  @doc """
  Returns the sample history snapshot.
  """
  @spec sample() :: map()
  def sample do
    %{
      "status" => "ok",
      "message" => nil,
      "shallow" => false,
      "commits" => [
        %{
          "hash" => "c01",
          "author" => "Alice",
          "date" => "2024-01-10",
          "subject" => "initial import",
          "merge" => false,
          "files" => ["README.md", "lib/a.ex"]
        },
        %{
          "hash" => "c09",
          "author" => "Carol",
          "date" => "2026-05-01",
          "subject" => "old feature",
          "merge" => false,
          "files" => ["lib/c.ex"]
        },
        %{
          "hash" => "c02",
          "author" => "Alice",
          "date" => "2026-07-01",
          "subject" => "add feature",
          "merge" => false,
          "files" => ["lib/a.ex", "lib/b.ex"]
        },
        %{
          "hash" => "c03",
          "author" => "Bob",
          "date" => "2026-08-03",
          "subject" => "fix crash in a",
          "merge" => false,
          "files" => ["lib/a.ex", "mix.lock"]
        },
        %{
          "hash" => "c04",
          "author" => "Alice",
          "date" => "2026-09-05",
          "subject" => "hotfix urgent rollback",
          "merge" => false,
          "files" => ["_build/app.ex", "lib/b.ex"]
        },
        %{
          "hash" => "c05",
          "author" => "Bob",
          "date" => "2026-10-07",
          "subject" => "bug regression in b",
          "merge" => false,
          "files" => ["lib/b.ex", "lib/gone.ex"]
        },
        %{
          "hash" => "c06",
          "author" => "Carol",
          "date" => "2026-11-02",
          "subject" => "update docs (#42)",
          "merge" => false,
          "files" => ["doc/generated.html", "docs/guide.md"]
        },
        %{
          "hash" => "c07",
          "author" => "Alice",
          "date" => "2026-12-01",
          "subject" => "Merge pull request #7 from side",
          "merge" => true,
          "files" => []
        },
        %{
          "hash" => "c08",
          "author" => "Bob",
          "date" => "2026-12-10",
          "subject" => "emergency patch",
          "merge" => false,
          "files" => ["lib/a.ex", "lib/b.ex", "lib/c.ex"]
        }
      ],
      "files" => [
        "README.md",
        "_build/app.ex",
        "doc/generated.html",
        "docs/guide.md",
        "lib/a.ex",
        "lib/b.ex",
        "lib/c.ex",
        "mix.lock"
      ]
    }
  end
end
