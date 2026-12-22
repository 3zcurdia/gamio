defmodule Gamio.Commands.Find do
  @moduledoc """
  The `find` command: a structured query over one entity (`units`, `symbols`,
  `edges` or `groups`) without SQL.
  """

  alias Gamio.Commands.{Options, Read}
  alias Gamio.Query.{Builder, Schema}

  @doc """
  Finds rows of one entity in the selected run, filtered, ordered and paged
  as asked, with boolean fields shown as true or false.
  """
  @spec run([String.t()], map(), keyword()) :: {:ok, map()} | {:error, String.t()}
  def run(args, opts, adapters) do
    with {:ok, opts} <-
           Options.validate(
             opts,
             "find",
             ["entity", "where", "fields", "order", "limit", "run", "cursor", "db"]
           ),
         :ok <- Read.no_args(args, "find"),
         {:ok, entity} <- entity(opts["entity"]),
         {:ok, limit} <- Read.limit(opts),
         {:ok, offset} <- Read.cursor(opts),
         {:ok, %{sql: sql, params: params, fields: fields}} <- Builder.find(entity, opts),
         ctx = Read.context(opts, adapters),
         {:ok, run} <- Read.resolve_run(opts, adapters, ctx),
         {:ok, %{rows: rows, total: total, truncated: truncated}} <-
           adapters[:store].query(ctx, run["id"], sql, params, limit, offset) do
      next = if truncated, do: offset + limit, else: nil

      data = %{
        "run_id" => run["id"],
        "columns" => fields,
        "rows" => convert_rows(entity, fields, rows),
        "total" => total,
        "truncated" => truncated,
        "next" => next
      }

      {:ok, %{data: data, warnings: []}}
    end
  end

  defp entity(nil), do: {:error, "Option --entity is required: edges, groups, symbols, units."}

  defp entity(name) do
    case Schema.entity(name) do
      nil -> {:error, sb1(name)}
      _spec -> {:ok, name}
    end
  end

  defp sb1(name),
    do: ~s(Unknown entity "#{name}". Valid entities: edges, groups, symbols, units.)

  defp convert_rows(entity, fields, rows) do
    Enum.map(rows, fn row ->
      Map.new(fields, fn field -> {field, convert_value(entity, field, row[field])} end)
    end)
  end

  defp convert_value(entity, field, value) do
    if Schema.boolean_field?(entity, field) do
      case value do
        1 -> true
        0 -> false
        other -> other
      end
    else
      value
    end
  end
end
