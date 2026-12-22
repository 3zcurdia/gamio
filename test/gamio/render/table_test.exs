defmodule Gamio.Render.TableTest do
  use ExUnit.Case, async: true

  alias Gamio.Render.Table

  defp finding(overrides) do
    Map.merge(
      %{
        "id" => "coupling.cycles:A,B",
        "severity" => "low",
        "title" => "Dependency cycle",
        "subject" => "A, B",
        "metrics" => %{"size" => 2},
        "evidence" => [],
        "rationale" => "Then\nthis"
      },
      overrides
    )
  end

  test "render/1 renders findings as a pipe-separated plain-text table" do
    result = %{"analysis" => "coupling.cycles", "run_id" => 1, "findings" => [finding(%{})]}

    assert Table.render(result) ==
             Enum.join(
               [
                 "SEVERITY | ID | SUBJECT | TITLE | RATIONALE",
                 "--- | --- | --- | --- | ---",
                 "low | coupling.cycles:A,B | A, B | Dependency cycle | Then this"
               ],
               "\n"
             )
  end

  test "render/1 renders only the header and separator for empty findings" do
    result = %{"analysis" => "coupling.cycles", "run_id" => 1, "findings" => []}

    assert Table.render(result) ==
             "SEVERITY | ID | SUBJECT | TITLE | RATIONALE\n--- | --- | --- | --- | ---"
  end

  test "render/1 replaces carriage returns and newlines in cells with spaces" do
    result = %{
      "analysis" => "coupling.cycles",
      "run_id" => 1,
      "findings" => [finding(%{"rationale" => "a\r\nb"})]
    }

    assert Table.render(result) =~ "a  b"
  end

  test "implements the renderer behaviour" do
    Code.ensure_loaded!(Table)
    assert function_exported?(Table, :render, 1)
    assert Gamio.Renderer in (Table.module_info(:attributes)[:behaviour] || [])
  end
end
