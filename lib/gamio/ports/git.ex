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
end
