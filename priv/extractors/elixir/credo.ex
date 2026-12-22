defmodule FactsExtractor.Credo do
  @moduledoc false

  def collect(path) do
    with {:ok, content} <- read_file(path),
         {:ok, decoded} <- decode_content(content),
         {:ok, issues} <- issue_list(decoded) do
      map_issues(issues)
    end
  end

  defp read_file(path) do
    case File.read(path) do
      {:ok, content} -> {:ok, content}
      {:error, reason} -> {:error, "Cannot read Credo JSON file #{path}: #{inspect(reason)}."}
    end
  end

  defp decode_content(content) do
    case JSON.decode(content) do
      {:ok, decoded} ->
        {:ok, decoded}

      {:error, reason} ->
        {:error,
         "Invalid Credo JSON: #{inspect(reason)}. Export the file with mix credo --format json > FILE after mix compile, so no compiler output enters it."}
    end
  end

  defp issue_list(%{"issues" => issues}) when is_list(issues), do: {:ok, issues}

  defp issue_list(_decoded) do
    {:error, "Invalid Credo JSON: expected an object with an \"issues\" array."}
  end

  defp map_issues(issues) do
    issues
    |> Enum.with_index()
    |> Enum.reduce_while({:ok, []}, fn {issue, index}, {:ok, acc} ->
      case map_issue(issue, index) do
        {:ok, record} -> {:cont, {:ok, [record | acc]}}
        {:error, _message} = error -> {:halt, error}
      end
    end)
    |> finish()
  end

  defp finish({:ok, records}) do
    sorted = Enum.sort_by(records, &issue_key/1)
    {:ok, Enum.uniq_by(sorted, &issue_key/1)}
  end

  defp finish({:error, _message} = error), do: error

  defp issue_key(record) do
    {record["check"], record["severity"], record["module"] || "", record["file"], record["line"],
     record["message"]}
  end

  defp map_issue(issue, index) do
    with :ok <- require_field(issue, index, "check", "a string", &is_binary/1),
         :ok <- require_field(issue, index, "category", "a string", &is_binary/1),
         :ok <- require_field(issue, index, "filename", "a string", &is_binary/1),
         :ok <- require_field(issue, index, "line_no", "an integer", &is_integer/1),
         :ok <- require_field(issue, index, "message", "a string", &is_binary/1),
         :ok <- require_field(issue, index, "scope", "a string or null", &scope_valid?/1) do
      {:ok, record(issue)}
    end
  end

  defp scope_valid?(value), do: is_binary(value) or is_nil(value)

  defp require_field(issue, index, field, kind, valid?) do
    value = if is_map(issue), do: Map.get(issue, field), else: nil

    if valid?.(value) do
      :ok
    else
      {:error, "Invalid Credo JSON: issue #{index} field \"#{field}\" must be #{kind}."}
    end
  end

  defp record(issue) do
    %{
      "record" => "issue",
      "check" => String.replace_invalid(issue["check"]),
      "severity" => String.replace_invalid(issue["category"]),
      "module" => clean_module(module_from_scope(issue["scope"])),
      "file" => String.replace_invalid(issue["filename"]),
      "line" => issue["line_no"],
      "message" => String.replace_invalid(issue["message"])
    }
  end

  defp clean_module(nil), do: nil
  defp clean_module(module), do: String.replace_invalid(module)

  defp module_from_scope(nil), do: nil

  defp module_from_scope(scope) do
    parts = String.split(scope, ".")

    trimmed =
      case List.last(parts) do
        nil -> parts
        last -> if lowercase_start?(last), do: Enum.drop(parts, -1), else: parts
      end

    case Enum.join(trimmed, ".") do
      "" -> nil
      name -> name
    end
  end

  defp lowercase_start?(<<char, _rest::binary>>) when char in ?a..?z, do: true
  defp lowercase_start?(<<char, _rest::binary>>) when char == ?_, do: true
  defp lowercase_start?(_other), do: false
end
