defmodule Gamio.Interface.CLI do
  @moduledoc """
  The `gamio` escript entry point.

  It parses arguments, calls `Gamio.API` and prints one compact JSON document
  on stdout: `%{"ok" => true, "data" => ...}` with exit status 0, or
  `%{"ok" => false, "error" => message}` with exit status 1. It contains no
  business logic and no output wrapper: it encodes the result map with
  `Jason.encode!/1` itself.
  """

  alias Gamio.API
  alias Gamio.Interface.NativeLibs

  # Options that never take a value: present means "true".
  @flags ["help", "include-tests", "matrix", "mermaid"]

  # Options that keep every value when repeated; any other option keeps the last.
  @repeatable ["coverage"]

  @doc """
  Runs the command line and exits the VM.

  Writes the JSON document to stdout with `IO.puts/1`, then halts with the
  status that `run/1` returned. This is the only `System.halt/1` call in
  Gamio: it runs only as the escript's `main/1`.
  """
  @spec main([String.t()]) :: no_return()
  def main(argv) do
    {json, status} =
      case NativeLibs.ensure() do
        :ok -> run(argv)
        {:error, message} -> {encode_error(message), 1}
      end

    IO.puts(json)
    System.halt(status)
  end

  @doc """
  Handles one command line without any input or output.

  The command is the first element of `argv` that is neither an option nor
  the value of an option (`--name value` takes the next element as its
  value), or `nil` when there is none; the args are all the other elements in
  their original order. The remaining elements are parsed into options, the
  working directory is added, and `Gamio.API.run/3` decides the answer:
  `{json, status}` is the success document with status 0, or one error
  document with status 1. Any element equal to "--help" turns the whole
  line into the help command. A text result (`%{text: ...}`, produced
  only by an explicit text `--format`) is returned verbatim without
  JSON encoding.
  """
  @spec run([String.t()]) :: {String.t(), 0 | 1}
  def run(argv) do
    argv = if "--help" in argv, do: ["help"], else: argv
    {command, rest} = split(argv)

    case parse(command, rest) do
      {:error, message} ->
        {encode_error(message), 1}

      {:ok, args, opts} ->
        opts = Map.put(opts, "cwd", File.cwd!())

        case API.run(command, args, opts) do
          {:ok, %{text: text, warnings: _warnings}} ->
            {text, 0}

          {:ok, %{data: data, warnings: warnings}} ->
            {encode(data, warnings), 0}

          {:error, message} ->
            {encode_error(message), 1}
        end
    end
  end

  @doc """
  Splits a command line into its positional args and its options.

  `command` is `nil` when the line holds no command, in which case the rest
  is ignored. Option keys are strings: nothing here turns an option name
  into an atom. A repeated option keeps its last value, except `coverage`,
  whose values become a list in the order given. `cwd` is reserved for the working directory the caller adds
  and may not come from the command line.
  """
  @spec parse(String.t() | nil, [String.t()]) ::
          {:ok, [String.t()], map()} | {:error, String.t()}
  def parse(nil, _rest), do: {:ok, [], %{}}

  def parse(_command, rest) do
    case walk(rest, [], %{}) do
      {:ok, args, opts} ->
        if Map.has_key?(opts, "cwd") do
          {:error, o5()}
        else
          {:ok, args, opts}
        end

      {:error, _message} = error ->
        error
    end
  end

  @doc """
  Encodes the success document: `ok` with `data`, plus `warnings` as a
  top-level key when the list is not empty.
  """
  @spec encode(term(), [String.t()]) :: String.t()
  def encode(data, warnings) do
    base = %{"ok" => true, "data" => data}
    map = if warnings == [], do: base, else: Map.put(base, "warnings", warnings)

    Jason.encode!(map)
  end

  # Error messages may quote paths and output from outside Gamio, so they are
  # made valid UTF-8 before encoding; the document must always encode.
  defp encode_error(message) do
    Jason.encode!(%{"ok" => false, "error" => String.replace_invalid(message)})
  end

  defp split(argv), do: split(argv, [])

  defp split([], flags), do: {nil, Enum.reverse(flags)}

  defp split([element | rest], flags) do
    cond do
      String.starts_with?(element, "--") and not String.contains?(element, "=") ->
        split_value(element, rest, flags)

      String.starts_with?(element, "-") ->
        split(rest, [element | flags])

      true ->
        {element, Enum.reverse(flags) ++ rest}
    end
  end

  defp split_value(element, [], flags), do: {nil, Enum.reverse([element | flags])}

  defp split_value(element, [value | rest], flags) do
    name = String.replace_prefix(element, "--", "")

    if name in @flags do
      split([value | rest], [element | flags])
    else
      split(rest, [value, element | flags])
    end
  end

  defp walk([], args, opts), do: {:ok, Enum.reverse(args), opts}

  defp walk([element | rest], args, opts) do
    cond do
      String.starts_with?(element, "--") and String.contains?(element, "=") ->
        assign(element, rest, args, opts)

      String.starts_with?(element, "--") ->
        take_value(element, rest, args, opts)

      String.starts_with?(element, "-") ->
        {:error, o6(element)}

      true ->
        walk(rest, [element | args], opts)
    end
  end

  defp assign(element, rest, args, opts) do
    [head, value] = String.split(element, "=", parts: 2)
    name = String.replace_prefix(head, "--", "")

    cond do
      not valid_name?(name) -> {:error, o7(element)}
      name in @flags -> {:error, o8(name)}
      true -> walk(rest, args, put_value(opts, name, value))
    end
  end

  defp take_value(element, rest, args, opts) do
    name = String.replace_prefix(element, "--", "")

    cond do
      not valid_name?(name) -> {:error, o7(element)}
      name in @flags -> walk(rest, args, Map.put(opts, name, "true"))
      true -> next_value(name, rest, args, opts)
    end
  end

  defp next_value(name, [], _args, _opts), do: {:error, o2(name)}

  defp next_value(name, [value | tail], args, opts) do
    walk(tail, args, put_value(opts, name, value))
  end

  defp put_value(opts, name, value) when name in @repeatable,
    do: Map.update(opts, name, value, &(List.wrap(&1) ++ [value]))

  defp put_value(opts, name, value), do: Map.put(opts, name, value)

  defp valid_name?(name), do: Regex.match?(~r/^[a-z][a-z0-9-]*$/, name)

  defp o2(name), do: "Option --#{name} needs a value."
  defp o5, do: "Unknown option --cwd."
  defp o6(element), do: "Unsupported option #{element}; use --name value."
  defp o7(element), do: "Unknown option #{element}."
  defp o8(name), do: "Option --#{name} takes no value."
end
