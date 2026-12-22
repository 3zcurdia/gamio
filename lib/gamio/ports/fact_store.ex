defmodule Gamio.Ports.FactStore do
  @moduledoc "The behaviour every fact store implements; the SQLite store implements it today."

  @type run_attrs :: %{
          root: String.t(),
          git_sha: String.t(),
          started_at: String.t(),
          finished_at: String.t()
        }

  @callback write_run(Gamio.Context.t(), run_attrs(), [Gamio.Facts.file()]) ::
              {:ok, %{run_id: pos_integer()}} | {:error, String.t()}

  @callback list_runs(Gamio.Context.t(), pos_integer()) ::
              {:ok, %{runs: [map()], total: non_neg_integer()}} | {:error, String.t()}
end
