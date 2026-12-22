defmodule Gamio.Commands.Module do
  @moduledoc """
  The `module` command: everything known about one unit in the selected run.
  """

  alias Gamio.Commands.{Options, Read}

  @doc """
  Returns the dossier of the unit named by the single argument.
  """
  @spec run([String.t()], map(), keyword()) :: {:ok, map()} | {:error, String.t()}
  def run(args, opts, adapters) do
    with {:ok, opts} <- Options.validate(opts, "module", ["depth", "language", "run", "db"]),
         {:ok, name} <- Read.one_arg(args, "module", "the unit name"),
         {:ok, depth} <- Read.bounded_positive(opts, "depth", 1, 3),
         ctx = Read.context(opts, adapters),
         {:ok, run} <- Read.resolve_run(opts, adapters, ctx),
         {:ok, dossier} <-
           adapters[:store].module_info(ctx, run["id"], name, %{
             depth: depth,
             language: opts["language"]
           }) do
      {:ok, %{data: Map.put(dossier, "run_id", run["id"]), warnings: []}}
    end
  end
end
