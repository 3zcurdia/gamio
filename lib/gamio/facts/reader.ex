defmodule Gamio.Facts.Reader do
  @moduledoc """
  Reads a facts file from disk and hands its lines to `Gamio.Facts`.

  This is the only module that reads facts files, so `Gamio.Facts` stays
  pure. Lines are split on `"\\n"` without trimming, so the line numbers in
  the reader's messages always match the original file.
  """

  @doc """
  Reads the file at `path` and returns its lines, or an error naming it.

  Blank lines are kept, because `Gamio.Facts.parse/1` numbers the lines it
  validates against the original file.
  """
  @spec read(String.t()) :: {:ok, [String.t()]} | {:error, String.t()}
  def read(path) do
    case File.read(path) do
      {:ok, content} -> {:ok, String.split(content, "\n")}
      {:error, reason} -> {:error, error(path, reason)}
    end
  end

  defp error(path, reason) do
    "Cannot read #{path}: #{:file.format_error(reason)}."
  end
end
