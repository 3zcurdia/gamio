defmodule Gamio.TempDir do
  @moduledoc """
  Creates temporary directories that no other process shares, including other
  `gamio` programs running at the same time.

  `System.unique_integer/1` is unique only inside one VM, so two programs can
  pick the same name. `File.mkdir/1` fails when the directory already exists,
  so exactly one of them owns a name and the other one tries the next.
  """

  @attempts 100

  @doc """
  Creates a new, empty directory whose path starts with `prefix` and returns
  its path. Missing parent directories are created.
  """
  @spec create(String.t()) :: {:ok, String.t()} | {:error, File.posix()}
  def create(prefix) do
    with :ok <- File.mkdir_p(Path.dirname(prefix)) do
      create(prefix, @attempts)
    end
  end

  defp create(prefix, attempts) do
    path = "#{prefix}#{System.pid()}-#{System.unique_integer([:positive, :monotonic])}"

    case File.mkdir(path) do
      :ok -> {:ok, path}
      {:error, :eexist} when attempts > 1 -> create(prefix, attempts - 1)
      {:error, reason} -> {:error, reason}
    end
  end
end
