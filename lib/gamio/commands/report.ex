defmodule Gamio.Commands.Report do
  @moduledoc """
  The `report` command: runs one fixed profile of analyses read-only
  against one run and composes their sections, the dependency graph
  and the optional Ecto graph into one Markdown document.

  JSON is the default answer, carrying the Markdown under
  `data.markdown`; `--format md` prints the raw Markdown. Errors stay
  the standard JSON error document. `--images` writes the drawings as
  picture files, whose links in the Markdown keep the directory as the
  caller wrote it.
  """

  alias Gamio.Analysis.{
    BoundariesCrossApp,
    BoundariesNamespaceLeaks,
    ComplexityHotspots,
    CouplingCompileTimeChains,
    CouplingCycles,
    CouplingHubs,
    DataEctoGraph,
    HygieneDeadCandidates,
    HygieneUndocumentedPublic,
    RiskUntestedComplexity,
    SizeLargestModules
  }

  alias Gamio.Commands.{Images, Options, Read}
  alias Gamio.Render.Markdown
  alias Gamio.Report
  alias Gamio.Selection

  @profiles %{
    "overview" => [
      SizeLargestModules,
      ComplexityHotspots,
      CouplingHubs,
      CouplingCycles,
      CouplingCompileTimeChains,
      DataEctoGraph
    ],
    "boundaries" => [BoundariesCrossApp, BoundariesNamespaceLeaks, CouplingCycles],
    "risk" => [
      RiskUntestedComplexity,
      ComplexityHotspots,
      CouplingHubs,
      HygieneUndocumentedPublic,
      HygieneDeadCandidates
    ]
  }

  @doc """
  Runs the analyses of `profile` over `snapshot` in fixed order, each
  capped at its default limit, and returns their sections. An analysis
  whose data the run lacks becomes a `missing` section.
  """
  @spec sections(String.t(), Selection.scope(), map()) :: [map()]
  def sections(profile, scope, snapshot) do
    params = if scope == nil, do: %{}, else: %{"scope" => scope}
    Enum.map(@profiles[profile], &section(&1, snapshot, params))
  end

  @doc """
  Composes the profile's Markdown document for the selected run.
  """
  @spec run([String.t()], map(), keyword()) :: {:ok, map()} | {:error, String.t()}
  def run(args, opts, adapters) do
    with {:ok, opts} <-
           Options.validate(opts, "report", [
             "profile",
             "scope",
             "format",
             "image-format",
             "images",
             "include-tests",
             "run",
             "db"
           ]),
         :ok <- Read.no_args(args, "report"),
         {:ok, profile} <- parse_profile(opts),
         {:ok, format} <- parse_format(opts),
         {:ok, scope} <- parse_scope(opts),
         {:ok, image_format} <- parse_images(opts) do
      ctx = Read.context(opts, adapters)

      with {:ok, run} <- Read.resolve_run(opts, adapters, ctx),
           {:ok, snapshot} <- adapters[:store].analysis_data(ctx, run["id"]),
           snapshot = Selection.tests(snapshot, Map.has_key?(opts, "include-tests")),
           {:ok, names} <- Selection.resolve_scope(snapshot, scope),
           sections = sections(profile, names, snapshot),
           document = Report.build(profile, names, run, snapshot, sections),
           {:ok, images} <- write_images(document, image_format, opts, adapters) do
        document = Map.merge(document, %{"scope" => scope, "images" => images})
        result(format, run, profile, Markdown.render(document))
      end
    end
  end

  defp write_images(_document, _format, opts, _adapters) when not is_map_key(opts, "images"),
    do: {:ok, %{}}

  defp write_images(document, format, opts, adapters) do
    document
    |> Markdown.pictures()
    |> Enum.reduce_while({:ok, %{}}, fn {key, name, source}, {:ok, images} ->
      file = Path.join(opts["images"], "#{document["profile"]}-#{name}.#{format}")

      case Images.write(adapters, opts, file, format, source) do
        {:ok, _path} -> {:cont, {:ok, Map.put(images, key, file)}}
        {:error, _message} = error -> {:halt, error}
      end
    end)
  end

  defp result("md", _run, _profile, markdown), do: {:ok, %{text: markdown, warnings: []}}

  defp result("json", run, profile, markdown) do
    {:ok,
     %{
       data: %{"run_id" => run["id"], "profile" => profile, "markdown" => markdown},
       warnings: []
     }}
  end

  defp section(module, snapshot, params) do
    case module.run(snapshot, params) do
      {:ok, findings} -> ok_section(module, findings)
      {:error, message} -> missing_section(module, message)
    end
  end

  defp ok_section(module, findings) do
    %{
      "id" => module.id(),
      "question" => module.describe()["question"],
      "status" => "ok",
      "message" => nil,
      "total" => length(findings),
      "findings" => Enum.take(findings, default_limit(module))
    }
  end

  defp missing_section(module, message) do
    %{
      "id" => module.id(),
      "question" => module.describe()["question"],
      "status" => "missing",
      "message" => message,
      "total" => 0,
      "findings" => []
    }
  end

  defp default_limit(module) do
    case Enum.find(module.describe()["parameters"], &(&1["name"] == "limit")) do
      %{"default" => default} -> default
      nil -> 100
    end
  end

  defp parse_profile(opts) do
    case Map.fetch(opts, "profile") do
      :error ->
        {:error, "Option --profile is required; choose overview, boundaries or risk."}

      {:ok, value} when value in ["overview", "boundaries", "risk"] ->
        {:ok, value}

      {:ok, value} ->
        {:error, "Option --profile must be overview, boundaries or risk, got \"#{value}\"."}
    end
  end

  defp parse_format(opts) do
    case Map.fetch(opts, "format") do
      :error -> {:ok, "json"}
      {:ok, value} when value in ["json", "md"] -> {:ok, value}
      {:ok, _value} -> {:error, "Option --format expects json or md."}
    end
  end

  defp parse_images(%{"images" => ""}),
    do: {:error, "Option --images needs the name of a directory."}

  defp parse_images(%{"image-format" => _format} = opts) when not is_map_key(opts, "images"),
    do: {:error, "Option --image-format needs --images DIR."}

  defp parse_images(opts), do: Images.format(opts["image-format"])

  defp parse_scope(opts) do
    case Map.fetch(opts, "scope") do
      :error -> {:ok, nil}
      {:ok, ""} -> {:error, "Option --scope needs a non-empty string."}
      {:ok, value} -> {:ok, value}
    end
  end
end
