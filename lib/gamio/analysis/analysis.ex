defmodule Gamio.Analysis do
  @moduledoc """
  The behaviour every catalog analysis implements.

  An analysis is a pure function over the run snapshot: it returns its
  findings in a deterministic order, or a plain error message.
  """

  @type finding :: %{String.t() => term()}
  @type run_data :: %{String.t() => term()}

  @callback id() :: String.t()

  @doc """
  Returns the catalog entry for this analysis: a map with string keys
  `"question"` and `"parameters"` (a list of parameter metadata maps as
  produced by `Gamio.Analysis.Params`).
  """
  @callback describe() :: %{String.t() => term()}

  @doc """
  Returns the languages this analysis applies to: a list of language ids,
  or `["*"]` for every language.
  """
  @callback languages() :: [String.t()]

  @doc """
  Runs the analysis over the run snapshot `data` with the decoded
  `params` and returns every finding in the analysis's deterministic
  order.

  An analysis accepts the `"limit"` key in its parameters but never
  applies it: `gamio analyze` applies the limit and reports `total`
  and `truncated`.
  """
  @callback run(run_data(), map()) :: {:ok, [finding()]} | {:error, String.t()}
end
