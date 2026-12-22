defmodule Gamio.Commands.Describe do
  @moduledoc """
  The `describe` command: the store schema, the run's edge kinds and the
  analyses available for its languages.
  """

  alias Gamio.Analysis.Catalog
  alias Gamio.Commands.{Options, Read}
  alias Gamio.Query.Schema

  @doc """
  Describes one run, or only the section named by `--topic`.
  """
  @spec run([String.t()], map(), keyword()) :: {:ok, map()} | {:error, String.t()}
  def run(args, opts, adapters) do
    with {:ok, opts} <- Options.validate(opts, "describe", ["topic", "run", "db"]),
         :ok <- Read.no_args(args, "describe"),
         {:ok, topic} <- topic(opts["topic"]) do
      ctx = Read.context(opts, adapters)

      with {:ok, run} <- Read.resolve_run(opts, adapters, ctx),
           {:ok, %{"languages" => languages, "edge_kinds" => edge_kinds}} <-
             adapters[:store].describe_run(ctx, run["id"]) do
        {:ok, %{data: data(topic, run["id"], languages, edge_kinds), warnings: []}}
      end
    end
  end

  defp topic(nil), do: {:ok, nil}
  defp topic("tables"), do: {:ok, :tables}
  defp topic("edge_kinds"), do: {:ok, :edge_kinds}
  defp topic("analyses"), do: {:ok, :analyses}

  defp topic("table:" <> name) do
    case Schema.table(name) do
      nil -> {:error, sd1("table:#{name}")}
      _table -> {:ok, {:table, name}}
    end
  end

  defp topic(other), do: {:error, sd1(other)}

  defp data(nil, run_id, languages, edge_kinds) do
    %{
      "run_id" => run_id,
      "tables" => Schema.tables(),
      "edge_kinds" => edge_kinds,
      "analyses" => Catalog.list(languages)
    }
  end

  defp data(:tables, run_id, _languages, _edge_kinds) do
    %{"run_id" => run_id, "tables" => Schema.tables()}
  end

  defp data(:edge_kinds, run_id, _languages, edge_kinds) do
    %{"run_id" => run_id, "edge_kinds" => edge_kinds}
  end

  defp data(:analyses, run_id, languages, _edge_kinds) do
    %{"run_id" => run_id, "analyses" => Catalog.list(languages)}
  end

  defp data({:table, name}, run_id, _languages, _edge_kinds) do
    %{"run_id" => run_id, "table" => Schema.table(name)}
  end

  defp sd1(topic) do
    valid = Schema.table_names() |> Enum.join(", ")

    "Unknown topic \"#{topic}\". Valid topics: tables, edge_kinds, analyses, or table:<one of #{valid}>."
  end
end
