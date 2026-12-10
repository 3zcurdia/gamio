defmodule Gamio.Interface.CLITest do
  use ExUnit.Case, async: true

  alias Gamio.Interface.CLI

  @golden_path "test/golden/cli_unknown_command.json"

  test "run/1 returns the error map and status 1 for a command that is not registered" do
    {json, status} = CLI.run(["collect"])

    assert status == 1
    assert Jason.decode!(json) == %{"ok" => false, "error" => ~s(Unknown command: "collect".)}
  end

  test "run/1 returns the error map and status 1 when no command is given" do
    {json, status} = CLI.run([])

    assert status == 1
    assert Jason.decode!(json) == %{"ok" => false, "error" => "Missing command."}
  end

  test "run/1 returns the error map when only flags are given" do
    {json, status} = CLI.run(["--verbose", "--no-color"])

    assert status == 1
    assert Jason.decode!(json) == %{"ok" => false, "error" => "Missing command."}
  end

  test "run/1 output for an unknown command matches the golden file" do
    {json, status} = CLI.run(["collect"])
    golden = @golden_path |> File.read!() |> Jason.decode!()

    assert status == 1
    assert Jason.decode!(json) == golden
  end
end
