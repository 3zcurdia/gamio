defmodule Gamio.Analysis.FindingTest do
  use ExUnit.Case, async: true

  alias Gamio.Analysis.Finding

  test "new/7 builds the seven required fields and sorts unique evidence" do
    finding =
      Finding.new(
        "analysis.subject",
        "medium",
        "A title",
        "A subject",
        %{"count" => 2},
        [
          %{"file" => "b.ex", "line" => 2},
          %{"file" => "a.ex", "line" => nil},
          %{"file" => "a.ex", "line" => 5},
          %{"file" => "a.ex", "line" => 5},
          %{"file" => nil, "line" => 1}
        ],
        "A rationale."
      )

    assert Enum.sort(Map.keys(finding)) ==
             ["evidence", "id", "metrics", "rationale", "severity", "subject", "title"]

    assert finding["id"] == "analysis.subject"
    assert finding["severity"] == "medium"
    assert finding["title"] == "A title"
    assert finding["subject"] == "A subject"
    assert finding["metrics"] == %{"count" => 2, "evidence_total" => 3}
    assert finding["rationale"] == "A rationale."

    assert finding["evidence"] == [
             %{"file" => "a.ex", "line" => 5},
             %{"file" => "a.ex", "line" => nil},
             %{"file" => "b.ex", "line" => 2}
           ]
  end

  test "new/7 keeps the first 20 evidence entries and counts them all" do
    evidence = for line <- 25..1//-1, do: %{"file" => "a.ex", "line" => line}
    finding = Finding.new("id", "low", "Title", "Subject", %{}, evidence, "Reason")

    assert length(finding["evidence"]) == 20
    assert hd(finding["evidence"]) == %{"file" => "a.ex", "line" => 1}
    assert List.last(finding["evidence"]) == %{"file" => "a.ex", "line" => 20}
    assert finding["metrics"] == %{"evidence_total" => 25}
  end

  test "new/7 rejects an unknown severity naming the value" do
    assert_raise ArgumentError, ~s{Unknown finding severity: "severe".}, fn ->
      Finding.new("id", "severe", "Title", "Subject", %{}, [], "Reason")
    end
  end
end
