defmodule Gamio.Commands.Options do
  @moduledoc "Validates a command's parsed options; keys are strings, `cwd` is always allowed."

  @doc """
  Returns the options unchanged when every key is `cwd` or one of `allowed`,
  or the first unknown option named with its command and the valid options.

  Keys are strings: nothing here turns an option name into an atom.
  """
  @spec validate(map(), String.t(), [String.t()]) :: {:ok, map()} | {:error, String.t()}
  def validate(opts, command, allowed) do
    case Enum.sort(Map.keys(opts) -- ["cwd" | allowed]) do
      [] -> {:ok, opts}
      [name | _] -> {:error, o1(name, command, allowed)}
    end
  end

  defp o1(name, command, allowed) do
    valid = allowed |> Enum.sort() |> Enum.join(", ")
    "Unknown option --#{name} for command \"#{command}\". Valid options: #{valid}."
  end
end
