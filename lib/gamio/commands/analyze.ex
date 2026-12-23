defmodule Gamio.Commands.Analyze do
  @moduledoc """
  The `analyze` command: runs one catalog analysis read-only against one
  run and returns its findings with file and line evidence.

  JSON is the default output format; `md` and `table` print text only
  when explicitly requested. The command, not the analysis, applies
  the `limit` parameter and reports `total` and `truncated`.
  """

  alias Gamio.Analysis.{Catalog, Params}
  alias Gamio.Commands.{Options, Read}
  alias Gamio.Render.{Markdown, Table}
  alias Gamio.Selection

  @doc """
  Runs the analysis named by the single argument over the selected run.
  """
  @spec run([String.t()], map(), keyword()) :: {:ok, map()} | {:error, String.t()}
  def run(args, opts, adapters) do
    with {:ok, opts} <-
           Options.validate(opts, "analyze", ["params", "format", "include-tests", "run", "db"]),
         {:ok, id} <- Read.one_arg(args, "analyze", "the analysis id"),
         :ok <- check_format(opts["format"]),
         {:ok, params} <- Params.decode(opts["params"]),
         ctx = Read.context(opts, adapters),
         {:ok, run} <- Read.resolve_run(opts, adapters, ctx),
         {:ok, module} <- fetch(id, run),
         :ok <- check_languages(module, id, run),
         {:ok, data} <- adapters[:store].analysis_data(ctx, run["id"]),
         data = Selection.tests(data, Map.has_key?(opts, "include-tests")),
         {:ok, params} <- Params.resolve_scope(params, data),
         {:ok, findings} <- module.run(data, params),
         {:ok, limit} <- Params.limit(params, id, default_limit(module)) do
      result(opts["format"], run, id, findings, limit)
    end
  end

  defp result(format, run, id, findings, limit) when format in [nil, "json"] do
    {:ok,
     %{
       data: %{
         "run_id" => run["id"],
         "analysis" => id,
         "findings" => Enum.take(findings, limit),
         "total" => length(findings),
         "truncated" => length(findings) > limit
       },
       warnings: []
     }}
  end

  defp result("md", run, id, findings, limit) do
    kept = Enum.take(findings, limit)

    {:ok,
     %{
       text:
         Markdown.findings(%{
           "run_id" => run["id"],
           "analysis" => id,
           "findings" => kept
         }),
       warnings: []
     }}
  end

  defp result("table", run, id, findings, limit) do
    kept = Enum.take(findings, limit)

    {:ok,
     %{
       text:
         Table.render(%{
           "run_id" => run["id"],
           "analysis" => id,
           "findings" => kept
         }),
       warnings: []
     }}
  end

  defp check_format(format) when format in [nil, "json", "md", "table"], do: :ok
  defp check_format(_format), do: {:error, "Option --format expects json, md or table."}

  defp fetch(id, run) do
    case Catalog.fetch(id) do
      {:ok, module} -> {:ok, module}
      :error -> {:error, unknown_analysis(id, run)}
    end
  end

  defp unknown_analysis(id, run) do
    valid = run["languages"] |> Catalog.list() |> Enum.map(& &1["id"])
    ids = if valid == [], do: "none", else: Enum.join(valid, ", ")
    "Unknown analysis \"#{id}\". Valid analyses: #{ids}."
  end

  defp check_languages(module, id, run) do
    supported = module.languages()

    if applicable?(supported, run["languages"]) do
      :ok
    else
      {:error, language_message(id, supported, run["languages"])}
    end
  end

  defp applicable?(supported, run_languages) do
    "*" in supported or Enum.any?(supported, &(&1 in run_languages))
  end

  defp language_message(id, supported, []) do
    "Analysis \"#{id}\" supports languages: #{Enum.join(supported, ", ")}; the run has languages: none."
  end

  defp language_message(id, supported, run_languages) do
    "Analysis \"#{id}\" supports languages: #{Enum.join(supported, ", ")}; the run has languages: #{Enum.join(run_languages, ", ")}."
  end

  defp default_limit(module) do
    case Enum.find(module.describe()["parameters"], &(&1["name"] == "limit")) do
      %{"default" => default} -> default
      nil -> 100
    end
  end
end
