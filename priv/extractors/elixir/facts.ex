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

  def write(path, header, phases, groups, group_edges, units, symbols, unresolved) do
    records =
      [header] ++
        unique(phases, &phase_key/1) ++
        unique(groups, &group_key/1) ++
        unique(group_edges, &edge_key/1) ++
        unique(units, &unit_key/1) ++
        unique(symbols, &symbol_key/1) ++
        unique(unresolved, &unresolved_key/1)

    File.write!(path, Enum.map_join(records, "\n", &JSON.encode!(clean(&1))) <> "\n")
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

  defp phase_key(record), do: record["name"]
  defp group_key(record), do: record["name"]
  defp edge_key(record), do: {record["from"], record["to"], record["kind"]}
  defp unit_key(record), do: record["name"]

  defp symbol_key(record) do
    {record["unit"], record["name"], record["arity"] || -1, record["kind"]}
  end

  defp unresolved_key(record) do
    {record["phase"], record["file"] || "", record["line"] || 0, record["ref"]}
  end
end
