defmodule Gamio.Commands.Query do
  @moduledoc """
  The `query` command: runs one read-only `SELECT` or `WITH` statement with
  `?` parameters against one run and returns one page of rows.
  """

  alias Gamio.Commands.{Options, Read}
  alias Gamio.Query.{Guard, Params}

  @doc """
  Runs the SQL statement read-only against the selected run.
  """
  @spec run([String.t()], map(), keyword()) :: {:ok, map()} | {:error, String.t()}
  def run(args, opts, adapters) do
    with {:ok, opts} <-
           Options.validate(opts, "query", ["params", "limit", "run", "cursor", "db"]),
         {:ok, sql} <- Read.one_arg(args, "query", "the SQL statement"),
         {:ok, params} <- Params.parse(opts["params"]),
         {:ok, limit} <- Read.limit(opts),
         {:ok, offset} <- Read.cursor(opts),
         {:ok, normalized_sql} <- Guard.check(sql),
         ctx = Read.context(opts, adapters),
         {:ok, run} <- Read.resolve_run(opts, adapters, ctx),
         {:ok, %{columns: columns, rows: rows, total: total, truncated: truncated}} <-
           adapters[:store].query(ctx, run["id"], normalized_sql, params, limit, offset) do
      next = if truncated, do: offset + limit, else: nil

      data = %{
        "run_id" => run["id"],
        "columns" => columns,
        "rows" => rows,
        "total" => total,
        "truncated" => truncated,
        "next" => next
      }

      {:ok, %{data: data, warnings: []}}
    end
  end
end
