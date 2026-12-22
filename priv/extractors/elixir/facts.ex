defmodule FactsExtractor.Facts do
  @moduledoc false

  def header(root, version) do
    %{
      "record" => "header",
      "schema_version" => 1,
      "language" => "elixir",
      "extractor" => "gamio-extract-elixir",
      "extractor_version" => version,
      "toolchain" => %{
        "elixir" => System.version(),
        "otp" => List.to_string(:erlang.system_info(:otp_release))
      },
      "root" => root,
      "created_at" => DateTime.to_iso8601(DateTime.utc_now())
    }
  end

  def phase(name, status, message, counts) do
    %{
      "record" => "phase",
      "name" => name,
      "status" => status,
      "message" => message,
      "counts" => counts
    }
  end

  def counts(pairs) do
    for {key, number} <- pairs, number > 0, into: %{}, do: {key, number}
  end

  def write(path, header, facts) do
    records =
      [header] ++
        unique(Map.get(facts, "phases", []), &name_key/1) ++
        unique(Map.get(facts, "edge_kinds", []), &name_key/1) ++
        unique(Map.get(facts, "groups", []), &name_key/1) ++
        unique(Map.get(facts, "group_edges", []), &group_edge_key/1) ++
        unique(Map.get(facts, "units", []), &name_key/1) ++
        unique(Map.get(facts, "symbols", []), &symbol_key/1) ++
        references(Map.get(facts, "edges", [])) ++
        unique(Map.get(facts, "unresolved", []), &unresolved_key/1) ++
        unique(Map.get(facts, "coverage", []), &coverage_key/1) ++
        unique(Map.get(facts, "issues", []), &issue_key/1)

    File.write!(path, Enum.map_join(records, "\n", &JSON.encode!(clean(&1))) <> "\n")
  end

  def references(edges) do
    edges
    |> Enum.sort_by(&{reference_key(&1), line_sort(&1["line"])})
    |> Enum.uniq_by(&reference_key/1)
  end

  defp clean(value) when is_binary(value), do: String.replace_invalid(value)
  defp clean(value) when is_list(value), do: Enum.map(value, &clean/1)
  defp clean(value) when is_map(value), do: Map.new(value, fn {k, v} -> {k, clean(v)} end)
  defp clean(value), do: value

  defp unique(records, key_fun) do
    records
    |> Enum.sort_by(key_fun)
    |> Enum.uniq_by(key_fun)
  end

  defp name_key(record), do: record["name"]
  defp group_edge_key(record), do: {record["from"], record["to"], record["kind"]}

  defp symbol_key(record) do
    {record["unit"], record["name"], record["arity"] || -1, record["kind"]}
  end

  defp reference_key(record) do
    {record["kind"], record["from_unit"], symbol_part(record["from_symbol"]), record["to_unit"],
     symbol_part(record["to_symbol"]), record["file"]}
  end

  defp symbol_part(nil), do: {"", -1}
  defp symbol_part(symbol), do: {symbol["name"], symbol["arity"] || -1}

  defp line_sort(line) when is_integer(line), do: {0, line}
  defp line_sort(_line), do: {1, 0}

  defp unresolved_key(record) do
    {record["phase"], record["file"] || "", record["line"] || 0, record["ref"]}
  end

  defp coverage_key(%{"symbol" => nil} = record), do: {record["unit"], "", -1, ""}

  defp coverage_key(record) do
    symbol = record["symbol"]
    {record["unit"], symbol["name"], symbol["arity"] || -1, symbol["kind"]}
  end

  defp issue_key(record) do
    {record["check"], record["severity"], record["module"] || "", record["file"], record["line"],
     record["message"]}
  end
end
