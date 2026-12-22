defmodule Gamio.Ports.FactStore do
  @moduledoc "The behaviour every fact store implements; the SQLite store implements it today."

  @type history :: %{String.t() => term()}

  @type run_attrs :: %{
          required(:root) => String.t(),
          required(:git_sha) => String.t(),
          required(:started_at) => String.t(),
          required(:finished_at) => String.t(),
          optional(:history) => history()
        }

  @callback write_run(Gamio.Context.t(), run_attrs(), [Gamio.Facts.file()]) ::
              {:ok, %{run_id: pos_integer()}} | {:error, String.t()}

  @callback list_runs(Gamio.Context.t(), pos_integer()) ::
              {:ok, %{runs: [map()], total: non_neg_integer()}} | {:error, String.t()}

  @callback resolve_run(Gamio.Context.t(), pos_integer() | nil) ::
              {:ok, map()} | {:error, String.t()}

  @callback describe_run(Gamio.Context.t(), pos_integer()) ::
              {:ok, %{String.t() => list()}} | {:error, String.t()}

  @callback query(
              Gamio.Context.t(),
              pos_integer(),
              String.t(),
              [term()],
              pos_integer(),
              non_neg_integer()
            ) ::
              {:ok,
               %{
                 columns: [String.t()],
                 rows: [map()],
                 total: non_neg_integer(),
                 truncated: boolean()
               }}
              | {:error, String.t()}

  @callback module_info(
              Gamio.Context.t(),
              pos_integer(),
              String.t(),
              %{depth: pos_integer(), language: String.t() | nil}
            ) :: {:ok, map()} | {:error, String.t()}

  @callback graph(Gamio.Context.t(), pos_integer(), map()) ::
              {:ok, map()} | {:error, String.t()}

  @callback analysis_data(Gamio.Context.t(), pos_integer()) ::
              {:ok, %{String.t() => term()}} | {:error, String.t()}
end
