defmodule Gamio.API do
  @moduledoc """
  The only entry point that interfaces use.

  Every call returns `{:ok, result}` or `{:error, message}`, where the
  message is a plain string. Today no command is registered, so every call
  answers with an error through the fallback clause: the command line calls
  this module and nothing else.
  """

  @spec run(String.t() | nil, [String.t()], keyword()) ::
          {:ok, term()} | {:error, String.t()}
  def run(nil, _args, _opts) do
    {:error, "Missing command."}
  end

  def run(command, _args, _opts) do
    {:error, "Unknown command: #{inspect(command)}."}
  end
end
