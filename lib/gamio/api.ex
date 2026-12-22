defmodule Gamio.API do
  @moduledoc """
  The only entry point that interfaces use.

  Every call returns `{:ok, result}` or `{:error, message}`, where the
  message is a plain string. `collect`, `ingest` and `runs` are registered;
  the read-only commands land with their own features. The command line
  calls this module and nothing else.
  """

  alias Gamio.Commands.{Collect, Ingest, Runs}

  @adapters [store: Gamio.Store.SQLite, git: Gamio.Git.CLI]

  @commands %{"collect" => Collect, "ingest" => Ingest, "runs" => Runs}

  @doc """
  Runs one command with its positional `args` and its options.

  `opts` has string keys and must hold `"cwd"`, the caller's working
  directory. The command module receives the port adapters and decides the
  answer.
  """
  @spec run(String.t() | nil, [String.t()], map()) :: {:ok, map()} | {:error, String.t()}
  def run(nil, _args, _opts), do: {:error, "Missing command."}

  def run(command, args, opts) do
    with {:ok, module} <- command_module(command),
         :ok <- require_cwd(opts) do
      module.run(args, opts, @adapters)
    end
  end

  defp command_module(command) do
    case Map.fetch(@commands, command) do
      {:ok, module} -> {:ok, module}
      :error -> {:error, "Unknown command: #{inspect(command)}."}
    end
  end

  defp require_cwd(%{"cwd" => cwd}) when is_binary(cwd), do: :ok
  defp require_cwd(_opts), do: {:error, "The working directory is missing from the options."}
end
