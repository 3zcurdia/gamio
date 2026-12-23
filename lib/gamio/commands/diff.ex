defmodule Gamio.Commands.Diff do
  @moduledoc """
  The `diff` command: compares two runs read-only — units added and
  removed, dependency cycles that appeared or disappeared, and metric
  deltas — and returns the comparison as the standard JSON document.
  """

  alias Gamio.Analysis.CouplingCycles
  alias Gamio.Commands.{Options, Read}
  alias Gamio.{Diff, Selection}

  @doc """
  Compares the runs named by `--from` and `--to`.
  """
  @spec run([String.t()], map(), keyword()) :: {:ok, map()} | {:error, String.t()}
  def run(args, opts, adapters) do
    with {:ok, opts} <- Options.validate(opts, "diff", ["from", "to", "include-tests", "db"]),
         :ok <- Read.no_args(args, "diff"),
         {:ok, from_id} <- required_id(opts, "from"),
         {:ok, to_id} <- required_id(opts, "to") do
      ctx = Read.context(opts, adapters)

      with {:ok, from_run} <- adapters[:store].resolve_run(ctx, from_id),
           {:ok, to_run} <- adapters[:store].resolve_run(ctx, to_id),
           {:ok, from_data} <- adapters[:store].analysis_data(ctx, from_run["id"]),
           {:ok, to_data} <- adapters[:store].analysis_data(ctx, to_run["id"]),
           tests? = Map.has_key?(opts, "include-tests"),
           from_data = Selection.tests(from_data, tests?),
           to_data = Selection.tests(to_data, tests?),
           {:ok, from_cycles} <- cycles_for(from_data),
           {:ok, to_cycles} <- cycles_for(to_data) do
        result = Diff.compare(from_data, to_data, from_cycles, to_cycles)
        data = result |> Map.put("from", from_id) |> Map.put("to", to_id)
        {:ok, %{data: data, warnings: []}}
      end
    end
  end

  defp cycles_for(snapshot) do
    case CouplingCycles.run(snapshot, %{}) do
      {:ok, findings} ->
        {:ok,
         Enum.map(findings, fn finding ->
           %{
             "members" => finding["metrics"]["members"],
             "layering" => finding["metrics"]["layering"]
           }
         end)}

      {:error, _message} = error ->
        error
    end
  end

  defp required_id(opts, name) do
    case Map.fetch(opts, name) do
      :error ->
        {:error, "Option --#{name} is required."}

      {:ok, value} ->
        case Integer.parse(value) do
          {id, ""} when id > 0 -> {:ok, id}
          _other -> {:error, "Option --#{name} needs a positive integer."}
        end
    end
  end
end
