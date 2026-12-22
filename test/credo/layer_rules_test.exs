Code.require_file("../../credo/checks/layer_rules.ex", __DIR__)

defmodule Gamio.Credo.LayerRulesTest do
  use Credo.Test.Case, async: false

  alias Gamio.Credo.LayerRules

  @pure [
    "lib/gamio/domain/foo.ex",
    "lib/gamio/query/foo.ex",
    "lib/gamio/analysis/foo.ex",
    "lib/gamio/render/foo.ex"
  ]
  @calls """
  defmodule Foo do
    def run do
      Code.eval_string("1")
      System.cmd("ls", [])
      Mix.Shell.cmd("ls", [], [])
    end
  end
  """
  @references """
  defmodule Foo do
    alias Mix.Project
    def a, do: Exqlite.Sqlite3.open("x")
    def b, do: File.read!("x")
  end
  """

  setup_all do
    {:ok, _apps} = Application.ensure_all_started(:credo)
    :ok
  end

  defp found(code, filename) do
    code
    |> to_source_file(filename)
    |> run_check(LayerRules)
    |> Enum.map(&{&1.line_no, &1.trigger, &1.message})
  end

  defp call_message(trigger) do
    "Modules in lib/gamio/domain/, lib/gamio/query/, lib/gamio/analysis/ and lib/gamio/render/ must not call #{trigger}."
  end

  test "allows ordinary pure modules in the four directories" do
    for path <- @pure do
      assert found("defmodule Foo do\n  def run(data), do: Enum.map(data, & &1)\nend\n", path) ==
               []
    end
  end

  test "reports Code.eval_string, System.cmd and Mix.Shell.cmd in the four pure directories" do
    expected = [
      {3, "Code.eval_string", call_message("Code.eval_string")},
      {4, "System.cmd", call_message("System.cmd")},
      {5, "Mix.Shell.cmd", call_message("Mix.Shell.cmd")}
    ]

    for path <- ["lib/gamio/query/foo.ex", "lib/gamio/analysis/foo.ex", "lib/gamio/render/foo.ex"] do
      assert found(@calls, path) == expected
    end

    mix_shell =
      {5, "Mix.Shell",
       "Modules in lib/gamio/domain/ must not reference Mix, Exqlite or File (found Mix)."}

    assert found(@calls, "lib/gamio/domain/foo.ex") == Enum.sort([mix_shell | expected])
  end

  test "does not report those calls outside the four directories or inside comments and strings" do
    assert found(@calls, "lib/gamio/commands/foo.ex") == []
    assert found(@calls, "lib/gamio/foo.ex") == []
    code = "defmodule Foo do\n  # Code.eval_string(\"x\")\n  def a, do: \"System.cmd\"\nend\n"
    assert found(code, "lib/gamio/render/foo.ex") == []
  end

  test "reports Mix, Exqlite and File references in lib/gamio/domain" do
    assert found(@references, "lib/gamio/domain/foo.ex") == [
             {2, "Mix.Project",
              "Modules in lib/gamio/domain/ must not reference Mix, Exqlite or File (found Mix)."},
             {3, "Exqlite.Sqlite3",
              "Modules in lib/gamio/domain/ must not reference Mix, Exqlite or File (found Exqlite)."},
             {4, "File",
              "Modules in lib/gamio/domain/ must not reference Mix, Exqlite or File (found File)."}
           ]

    assert found(@references, "lib/gamio/analysis/foo.ex") == []
  end
end
