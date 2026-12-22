defmodule Gamio.Analysis.Catalog do
  @moduledoc """
  The list of analyses available for a run's languages.

  Feature 004 populates the catalog; until then every run has no analyses,
  so `list/1` returns an empty list for any input.
  """

  @doc """
  Returns the analyses matching `languages`. Empty until feature 004.
  """
  @spec list([String.t()]) :: [map()]
  def list(_languages), do: []
end
