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

  @spec run(String.t() | nil, [String.t()], map()) :: {:ok, map()} | {:error, String.t()}
  def run(nil, _args, _opts) do
    {:error, "Missing command."}
  end

  def run(command, args, opts) when command in ["runs"] do
    case Map.fetch(opts, "cwd") do
      {:ok, cwd} when is_binary(cwd) -> Runs.run(args, opts, @adapters)
      _ -> {:error, "The working directory is missing from the options."}
    end
  end

  def run("ingest", args, opts) do
    case Map.fetch(opts, "cwd") do
      {:ok, cwd} when is_binary(cwd) -> Ingest.run(args, opts, @adapters)
      _ -> {:error, "The working directory is missing from the options."}
    end
  end

  def run("collect", args, opts) do
    case Map.fetch(opts, "cwd") do
      {:ok, cwd} when is_binary(cwd) -> Collect.run(args, opts, @adapters)
      _ -> {:error, "The working directory is missing from the options."}
    end
  end

  def run(command, _args, _opts), do: {:error, "Unknown command: #{inspect(command)}."}
end
