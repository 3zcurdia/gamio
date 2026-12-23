defmodule Gamio.Extract.BuiltinElixir.EctoTest do
  use ExUnit.Case, async: true

  import Gamio.Test.ExtractHelpers

  test "ecto phase records associations as ecto_assoc edges and resolves through chains" do
    root = project(:ecto_project, false)
    records = extract(root, "out.jsonl", phases: ["ecto"])
    view = phase_view(records)
    support = "recorded to support the requested phases"

    assert view["ecto"] == %{
             "status" => "ok",
             "message" => nil,
             "counts" => %{"edge" => 5, "edge_kind" => 1}
           }

    assert {view["groups"]["status"], view["groups"]["message"]} == {"ok", support}
    assert {view["source"]["status"], view["source"]["message"]} == {"ok", support}

    assert records_named(records, "edge_kind") == [
             %{
               "record" => "edge_kind",
               "name" => "ecto_assoc",
               "compile_time" => false,
               "meaning" => "an Ecto association between two schema modules",
               "dependency" => false
             }
           ]

    assert Enum.map(
             records_named(records, "edge"),
             &Map.take(&1, ["from_unit", "to_unit", "file", "line"])
           ) == [
             %{
               "from_unit" => "SampleApp.Blog.Author",
               "to_unit" => "SampleApp.Blog.Comment",
               "file" => "lib/sample_app/blog/author.ex",
               "line" => 10
             },
             %{
               "from_unit" => "SampleApp.Blog.Author",
               "to_unit" => "SampleApp.Blog.Post",
               "file" => "lib/sample_app/blog/author.ex",
               "line" => 9
             },
             %{
               "from_unit" => "SampleApp.Blog.Comment",
               "to_unit" => "SampleApp.Blog.Post",
               "file" => "lib/sample_app/blog/comment.ex",
               "line" => 6
             },
             %{
               "from_unit" => "SampleApp.Blog.Post",
               "to_unit" => "SampleApp.Blog.Author",
               "file" => "lib/sample_app/blog/post.ex",
               "line" => 8
             },
             %{
               "from_unit" => "SampleApp.Blog.Post",
               "to_unit" => "SampleApp.Blog.Comment",
               "file" => "lib/sample_app/blog/post.ex",
               "line" => 9
             }
           ]

    for edge <- records_named(records, "edge") do
      assert {edge["kind"], edge["from_symbol"], edge["to_symbol"]} == {"ecto_assoc", nil, nil}
    end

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

    assert phase_view(records)["ecto"]["counts"] == %{"edge" => 6, "edge_kind" => 1}

    assert %{
             "record" => "edge",
             "kind" => "ecto_assoc",
             "from_unit" => "SampleApp.Blog.Tag",
             "from_symbol" => nil,
             "to_unit" => "SampleApp.Blog.Post",
             "to_symbol" => nil,
             "file" => "lib/sample_app/blog/tag.ex",
             "line" => 6
           } in records_named(records, "edge")
  end
end
