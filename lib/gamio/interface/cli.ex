defmodule Gamio.Interface.CLI do
  @moduledoc """
  The `gamio` escript entry point.

  It parses arguments, calls `Gamio.API` and prints one compact JSON document
  on stdout: `%{"ok" => false, "error" => message}` with exit status 1. No
  command is registered yet, so every call fails; the success document
  (`%{"ok" => true, "data" => ...}`, status 0) lands with the first
  registered command in feature 001. It contains no business logic and no
  output wrapper: it encodes the result map with `Jason.encode!/1` itself.
  """

  alias Gamio.API

  @doc """
  Runs the command line and exits the VM.

  Writes the JSON document to stdout with `IO.puts/1`, then halts with the
  status that `run/1` returned. This is the only `System.halt/1` call in
  Gamio: it runs only as the escript's `main/1`.
  """
  @spec main([String.t()]) :: no_return()
  def main(argv) do
    {json, status} = run(argv)
    IO.puts(json)
    System.halt(status)
  end

  @doc """
  Handles one command line without any input or output.

  The command is the first element of `argv` that does not start with `"-"`,
  or `nil` when there is none; the args are all the other elements in their
  original order; opts is `[]`. It calls `Gamio.API.run/3`, encodes the
  result as one JSON document and returns `{json, status}`.

  Today every call returns an error, so only the failure branch exists; the
  `{:ok, data}` branch is added with the first registered command (feature
  001), which is also when the status can be 0.
  """
  @spec run([String.t()]) :: {String.t(), 0 | 1}
  def run(argv) do
    {command, args} = split(argv)

    case API.run(command, args, []) do
      {:error, message} -> {Jason.encode!(%{"ok" => false, "error" => message}), 1}
    end
  end

  defp split(argv) do
    case Enum.split_while(argv, &String.starts_with?(&1, "-")) do
      {flags, []} -> {nil, flags}
      {flags, [command | rest]} -> {command, flags ++ rest}
    end
  end
end
