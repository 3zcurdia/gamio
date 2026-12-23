defmodule Gamio.Extract.BuiltinElixir.EctoTest do
  use ExUnit.Case, async: true

  import Gamio.Test.ExtractHelpers

  test "ecto phase records associations by kind and name and resolves through chains" do
    root = project(:ecto_project, false)
    records = extract(root, "out.jsonl", phases: ["ecto"])
    view = phase_view(records)
    support = "recorded to support the requested phases"

    assert view["ecto"] == %{
             "status" => "ok",
             "message" => nil,
             "counts" => %{"edge" => 5, "edge_kind" => 4}
           }

    assert {view["groups"]["status"], view["groups"]["message"]} == {"ok", support}
    assert {view["source"]["status"], view["source"]["message"]} == {"ok", support}

    assert Enum.map(
             records_named(records, "edge_kind"),
             &{&1["name"], &1["compile_time"], &1["dependency"]}
           ) == [
             {"ecto_belongs_to", false, false},
             {"ecto_has_many", false, false},
             {"ecto_has_one", false, false},
             {"ecto_many_to_many", false, false}
           ]

    assert associations(records) == [
             {"Author", "ecto_has_many", "comments", "Comment", 10},
             {"Author", "ecto_has_many", "posts", "Post", 9},
             {"Comment", "ecto_belongs_to", "post", "Post", 6},
             {"Post", "ecto_belongs_to", "author", "Author", 8},
             {"Post", "ecto_has_many", "comments", "Comment", 9}
           ]

    assert records_named(records, "unresolved") == []
  end

  test "an unresolvable association is an unresolved reference" do
    root = project(:ecto_project, false)

    write_extra(root, "lib/sample_app/blog/broken.ex", """
    defmodule SampleApp.Blog.Broken do
      @moduledoc "Broken associations."
      use Ecto.Schema

      schema "broken" do
        has_many :things, Missing
        has_many :ghosts, through: [:nope, :x]
      end
    end
    """)

    records = extract(root, "out.jsonl", phases: ["ecto"])
    file = "lib/sample_app/blog/broken.ex"

    assert records_named(records, "unresolved") == [
             %{
               "record" => "unresolved",
               "phase" => "ecto",
               "file" => file,
               "line" => 6,
               "ref" => "Missing",
               "reason" => "association target module not found in the recorded units"
             },
             %{
               "record" => "unresolved",
               "phase" => "ecto",
               "file" => file,
               "line" => 7,
               "ref" => "SampleApp.Blog.Broken.nope",
               "reason" => "through association not found"
             }
           ]

    refute Enum.any?(
             records_named(records, "edge"),
             &(&1["from_unit"] == "SampleApp.Blog.Broken")
           )
  end

  test "a module with a schema block but a wrapper use is a schema" do
    root = project(:ecto_project, false)

    write_extra(root, "lib/sample_app/blog/tag.ex", """
    defmodule SampleApp.Blog.Tag do
      @moduledoc "Tag through a wrapper macro."
      use SampleApp.Schema

      schema "tags" do
        belongs_to :post, SampleApp.Blog.Post
      end
    end
    """)

    records = extract(root, "out.jsonl", phases: ["ecto"])

    assert phase_view(records)["ecto"]["counts"] == %{"edge" => 6, "edge_kind" => 4}

    assert %{
             "record" => "edge",
             "kind" => "ecto_belongs_to",
             "from_unit" => "SampleApp.Blog.Tag",
             "from_symbol" => %{"name" => "post", "arity" => nil},
             "to_unit" => "SampleApp.Blog.Post",
             "to_symbol" => nil,
             "file" => "lib/sample_app/blog/tag.ex",
             "line" => 6
           } in records_named(records, "edge")
  end

  test "two associations to one schema stay separate and every schema is marked" do
    root = project(:ecto_project, false)

    write_extra(root, "lib/sample_app/blog/review.ex", """
    defmodule SampleApp.Blog.Review do
      @moduledoc "Review."
      use Ecto.Schema

      schema "reviews" do
        belongs_to :author, SampleApp.Blog.Author
        belongs_to :editor, SampleApp.Blog.Author
        has_one :post, SampleApp.Blog.Post
        many_to_many :comments, SampleApp.Blog.Comment, join_through: "x"
      end
    end
    """)

    write_extra(root, "lib/sample_app/blog/lonely.ex", """
    defmodule SampleApp.Blog.Lonely do
      @moduledoc "No associations."
      use Ecto.Schema

      embedded_schema do
        field :name
      end
    end
    """)

    records = extract(root, "out.jsonl", phases: ["ecto"])

    assert Enum.filter(associations(records), &(elem(&1, 0) == "Review")) == [
             {"Review", "ecto_belongs_to", "author", "Author", 6},
             {"Review", "ecto_belongs_to", "editor", "Author", 7},
             {"Review", "ecto_has_one", "post", "Post", 8},
             {"Review", "ecto_many_to_many", "comments", "Comment", 9}
           ]

    schemas =
      for unit <- records_named(records, "unit"),
          unit["attributes"]["ecto_schema"],
          do: String.replace_prefix(unit["name"], "SampleApp.Blog.", "")

    assert schemas == ["Author", "Comment", "Lonely", "Post", "Review"]
  end

  defp associations(records) do
    records
    |> records_named("edge")
    |> Enum.map(
      &{short(&1["from_unit"]), &1["kind"], &1["from_symbol"]["name"], short(&1["to_unit"]),
       &1["line"]}
    )
    |> Enum.sort()
  end

  defp short(name), do: String.replace_prefix(name, "SampleApp.Blog.", "")
end
