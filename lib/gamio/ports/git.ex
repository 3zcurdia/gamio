defmodule Gamio.Ports.Git do
  @moduledoc "The behaviour for reading a repository's state with git; implemented by `Gamio.Git.CLI`."

  @doc """
  Returns the HEAD sha when the working tree is clean, or the sentence that
  says why not.
  """
  @callback ensure_clean(String.t()) :: {:ok, String.t()} | {:error, String.t()}

  @doc """
  Returns the HEAD sha of the root, or a short reason why it cannot be read.
  """
  @callback head(String.t()) :: {:ok, String.t()} | {:error, String.t()}

  @doc """
  Reads the commits, their touched files, the tracked files and the shallow
  flag of the repository at the root, with paths relative to the root, or
  returns a status and a whole plain message when history cannot be read.
  """
  @callback history(String.t()) ::
              {:ok, %{shallow: boolean(), commits: [map()], files: [String.t()]}}
              | {:error, %{status: String.t(), message: String.t()}}
end
