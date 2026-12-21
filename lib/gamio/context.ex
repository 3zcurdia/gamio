defmodule Gamio.Context do
  @moduledoc """
  The explicit context threaded through every call: the database path and the
  port implementations, resolved once at the API edge. It is never read from
  the application environment.
  """

  defstruct [:db_path, :store, :git]

  @type t :: %__MODULE__{db_path: String.t(), store: module(), git: module()}

  @doc """
  Builds a context from the database path and the port implementations.
  """
  @spec new(String.t(), module(), module()) :: t()
  def new(db_path, store, git), do: %__MODULE__{db_path: db_path, store: store, git: git}
end
