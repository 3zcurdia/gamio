defmodule Gamio.Commands.Shared do
  @moduledoc """
  Helpers that more than one command uses: the store context, the check for
  failed phases, the summary of one facts file and the run timestamp.
  """

  @doc """
  Builds the context of a command: the store is `opts["db"]` when given,
  otherwise `.gamio/facts.db` under `default_dir`.
  """
  @spec context(map(), String.t(), keyword()) :: Gamio.Context.t()
  def context(opts, default_dir, adapters) do
    db_path = Map.get(opts, "db") || Path.join(default_dir, ".gamio/facts.db")
    Gamio.Context.new(db_path, adapters[:store], adapters[:git])
  end

  @doc """
  Returns `:ok` when no phase of any file failed, or one message that starts
  with `prefix` and names every failed phase with its message.
  """
  @spec reject_failed_phases([Gamio.Facts.file()], String.t()) :: :ok | {:error, String.t()}
  def reject_failed_phases(files, prefix) do
    failed =
      Enum.flat_map(files, fn file ->
        Enum.filter(file.phases, &(&1.status == "failed"))
      end)

    case failed do
      [] -> :ok
      phases -> {:error, prefix <> ": " <> Enum.map_join(phases, "; ", &failed_phase/1)}
    end
  end

  @doc """
  The summary of one parsed facts file in a command's answer: its language,
  extractor, toolchain, counts and phases.
  """
  @spec source(Gamio.Facts.file()) :: map()
  def source(file) do
    %{
      "language" => file.header.language,
      "extractor" => file.header.extractor,
      "extractor_version" => file.header.extractor_version,
      "toolchain" => file.header.toolchain,
      "counts" => file.counts,
      "phases" => Enum.map(file.phases, &phase/1)
    }
  end

  @doc """
  The current UTC time in ISO 8601, as the store records a run's start and
  finish.
  """
  @spec timestamp() :: String.t()
  def timestamp, do: DateTime.utc_now() |> DateTime.to_iso8601()

  defp phase(phase) do
    %{
      "name" => phase.name,
      "status" => phase.status,
      "message" => phase.message,
      "counts" => phase.counts
    }
  end

  defp failed_phase(%{name: name, message: nil}), do: "phase \"#{name}\" failed"
  defp failed_phase(%{name: name, message: message}), do: "phase \"#{name}\" failed: #{message}"
end
