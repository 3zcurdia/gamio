defmodule Gamio.Commands.Images do
  @moduledoc """
  The picture files that `graph` and `report` write on request. Paths are
  relative to the caller's working directory.
  """

  @formats ["svg", "png", "dot"]

  @doc """
  Reads the format of a picture from the extension of its file name.
  """
  @spec format_of(String.t()) :: {:ok, String.t()} | {:error, String.t()}
  def format_of(file) do
    case file |> Path.extname() |> String.downcase() do
      "." <> format when format in @formats -> {:ok, format}
      _other -> {:error, "Option --image needs a file name that ends in .svg, .png or .dot."}
    end
  end

  @doc """
  Checks the value of `--image-format`; `nil` means svg.
  """
  @spec format(String.t() | nil) :: {:ok, String.t()} | {:error, String.t()}
  def format(nil), do: {:ok, "svg"}
  def format(value) when value in @formats, do: {:ok, value}
  def format(_value), do: {:error, "Option --image-format expects svg, png or dot."}

  @doc """
  Writes one picture and returns its absolute path.
  """
  @spec write(keyword(), map(), String.t(), String.t(), String.t()) ::
          {:ok, String.t()} | {:error, String.t()}
  def write(adapters, opts, file, format, source) do
    path = Path.expand(file, opts["cwd"])
    with :ok <- adapters[:image].write(source, path, format), do: {:ok, path}
  end
end
