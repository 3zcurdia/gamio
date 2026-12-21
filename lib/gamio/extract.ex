defmodule Gamio.Extract do
  @moduledoc "Detects a project's languages from marker files and resolves their extractor executables."

  @markers [{"mix.exs", "elixir"}, {"go.mod", "go"}]

  @doc """
  Detects the project's languages from the marker files in `root`, in the
  order `mix.exs` (elixir) then `go.mod` (go).

  `language` overrides detection: when it is not `nil` it is returned as the
  single language if it is a lower-case id, and rejected otherwise.
  """
  @spec detect(String.t(), String.t() | nil) :: {:ok, [String.t()]} | {:error, String.t()}
  def detect(root, nil) do
    languages =
      for {file, language} <- @markers, File.exists?(Path.join(root, file)) do
        language
      end

    case languages do
      [] -> {:error, x1(root)}
      _found -> {:ok, languages}
    end
  end

  def detect(_root, language) do
    if Regex.match?(~r/^[a-z][a-z0-9_-]*$/, language) do
      {:ok, [language]}
    else
      {:error, x5(language)}
    end
  end

  @doc """
  Resolves the extractor executable `gamio-extract-<language>` on `PATH`.
  """
  @spec executable(String.t()) :: {:ok, String.t()} | {:error, String.t()}
  def executable(language) do
    name = "gamio-extract-" <> language

    case System.find_executable(name) do
      nil -> {:error, x2(language, name)}
      path -> {:ok, path}
    end
  end

  defp x1(root) do
    looked = Enum.map_join(@markers, " and ", fn {file, language} -> "#{file} (#{language})" end)
    "No supported language found in #{root}: looked for #{looked}."
  end

  defp x2(language, name), do: "No extractor for #{language}: #{name} was not found on PATH."

  defp x5(language),
    do: ~s(Option --language needs a lower-case language id, got "#{language}".)
end
