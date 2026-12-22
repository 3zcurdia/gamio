defmodule Gamio.Query.Params do
  @moduledoc """
  Decodes the `--params` option of `query`: a JSON array of strings, numbers,
  booleans or null, with booleans converted to 1 and 0 for binding.
  """

  @error "Option --params needs a JSON array of strings, numbers, booleans or null."

  @doc """
  Parses `raw` into bound parameter values, or returns the `--params` error.
  `nil` means no parameters.
  """
  @spec parse(String.t() | nil) :: {:ok, [term()]} | {:error, String.t()}
  def parse(nil), do: {:ok, []}

  def parse(raw) do
    case Jason.decode(raw) do
      {:ok, values} when is_list(values) -> check(values, [])
      _other -> {:error, @error}
    end
  end

  defp check([], acc), do: {:ok, Enum.reverse(acc)}

  defp check([value | rest], acc) when is_binary(value) or is_number(value) or is_nil(value) do
    check(rest, [value | acc])
  end

  defp check([true | rest], acc), do: check(rest, [1 | acc])
  defp check([false | rest], acc), do: check(rest, [0 | acc])
  defp check(_values, _acc), do: {:error, @error}
end
