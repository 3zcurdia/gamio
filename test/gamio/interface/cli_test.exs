defmodule Gamio.Interface.CLITest do
  use ExUnit.Case, async: true

  alias Gamio.Interface.CLI

  @golden_path "test/golden/cli_unknown_command.json"

  test "run/1 returns the error map and status 1 for a command that is not registered" do
    {json, status} = CLI.run(["__no_such_command__"])

    assert status == 1

    assert Jason.decode!(json) ==
             %{
               "ok" => false,
               "error" =>
                 ~s(Unknown command: "__no_such_command__". Run gamio help to list the commands.)
             }
  end

  test "run/1 returns the error map and status 1 when no command is given" do
    {json, status} = CLI.run([])

    assert status == 1

    assert Jason.decode!(json) == %{
             "ok" => false,
             "error" => "Missing command. Run gamio help to list the commands."
           }
  end

  test "run/1 returns the error map when only flags are given" do
    {json, status} = CLI.run(["--verbose", "--no-color"])

    assert status == 1

    assert Jason.decode!(json) == %{
             "ok" => false,
             "error" => "Missing command. Run gamio help to list the commands."
           }
  end

  test "run/1 output for an unknown command matches the golden file" do
    {json, status} = CLI.run(["__no_such_command__"])
    golden = @golden_path |> File.read!() |> Jason.decode!()

    assert status == 1
    assert Jason.decode!(json) == golden
  end

  test "parse/2 splits flags, positional args and = values" do
    assert CLI.parse("ingest", ["--db", "/x.db", "facts.jsonl", "--root=/r"]) ==
             {:ok, ["facts.jsonl"], %{"db" => "/x.db", "root" => "/r"}}

    assert CLI.parse(nil, ["--verbose"]) == {:ok, [], %{}}
  end

  test "run/1 finds the command after an option and its value" do
    {json, status} = CLI.run(["--limit", "5", "__no_such_command__"])

    assert status == 1

    assert Jason.decode!(json) ==
             %{
               "ok" => false,
               "error" =>
                 ~s(Unknown command: "__no_such_command__". Run gamio help to list the commands.)
             }
  end

  test "run/1 does not take the command as the value of a value-less flag before it" do
    {json, status} = CLI.run(["--mermaid", "__no_such_command__"])

    assert status == 1

    assert Jason.decode!(json) ==
             %{
               "ok" => false,
               "error" =>
                 ~s(Unknown command: "__no_such_command__". Run gamio help to list the commands.)
             }

    assert {json, 1} = CLI.run(["--mermaid"])

    assert Jason.decode!(json) == %{
             "ok" => false,
             "error" => "Missing command. Run gamio help to list the commands."
           }
  end

  test "run/1 reports a missing command when the last option has no value" do
    {json, 1} = CLI.run(["--limit"])

    assert Jason.decode!(json) == %{
             "ok" => false,
             "error" => "Missing command. Run gamio help to list the commands."
           }
  end

  test "run/1 replaces invalid UTF-8 in an error message" do
    {json, 1} = CLI.run(["runs", "--bad" <> <<0xFF>>])

    assert %{"ok" => false, "error" => message} = Jason.decode!(json)
    assert String.valid?(message)
  end

  test "parse/2 errors on a flag without a value" do
    assert CLI.parse("runs", ["--limit"]) == {:error, "Option --limit needs a value."}
  end

  test "parse/2 rejects the reserved --cwd" do
    assert CLI.parse("runs", ["--cwd", "/x"]) == {:error, "Unknown option --cwd."}
  end

  test "parse/2 errors on a single-dash option" do
    assert CLI.parse("runs", ["-x"]) == {:error, "Unsupported option -x; use --name value."}
  end

  test "parse/2 takes the last value of a repeated option" do
    assert CLI.parse("runs", ["--limit", "1", "--limit=2"]) == {:ok, [], %{"limit" => "2"}}
  end

  test "parse/2 keeps every value of a repeated --coverage" do
    assert CLI.parse("collect", ["--coverage", "a"]) == {:ok, [], %{"coverage" => "a"}}

    assert CLI.parse("collect", ["--coverage", "a", "--coverage=b", "--coverage", "c"]) ==
             {:ok, [], %{"coverage" => ["a", "b", "c"]}}
  end

  test "encode/2 prints the ok map with warnings and status 0" do
    json = CLI.encode(%{"runs" => []}, [])

    assert Jason.decode!(json) == %{"ok" => true, "data" => %{"runs" => []}}

    assert Jason.decode!(CLI.encode(%{"runs" => []}, ["w"])) ==
             %{"ok" => true, "data" => %{"runs" => []}, "warnings" => ["w"]}
  end

  test "parse/2 reads a value-less flag as true without taking the next element" do
    assert CLI.parse("graph", ["--mermaid", "--depth", "2"]) ==
             {:ok, [], %{"mermaid" => "true", "depth" => "2"}}

    assert CLI.parse("module", ["--mermaid", "Shop.Accounts"]) ==
             {:ok, ["Shop.Accounts"], %{"mermaid" => "true"}}
  end

  test "parse/2 rejects a value given to a value-less flag" do
    assert CLI.parse("graph", ["--mermaid=x"]) == {:error, "Option --mermaid takes no value."}
  end

  test "report errors stay JSON with status 1" do
    {json, status} = CLI.run(["report", "--profile", "nope"])

    assert status == 1

    assert Jason.decode!(json) == %{
             "ok" => false,
             "error" => ~s{Option --profile must be overview, boundaries or risk, got "nope".}
           }
  end

  test "help, --help and a command with --help print the help golden with status 0" do
    golden = "test/golden/help.json" |> File.read!() |> Jason.decode!()

    for argv <- [["help"], ["--help"], ["runs", "--help"], ["query", "SELECT 1", "--help"]] do
      {json, status} = CLI.run(argv)
      assert status == 0
      assert Jason.decode!(json) == golden
    end
  end
end
