defmodule Gamio.API do
  @moduledoc """
  The only entry point that interfaces use.

  Every call returns `{:ok, result}` or `{:error, message}`, where the
  message is a plain string. All commands are registered: analyze, collect, describe, diff, find, graph, help, ingest, module, query, report and runs; commands/0 lists them
  for gamio help. The command line calls this module and nothing else.
  """

  alias Gamio.Commands.{
    Analyze,
    Collect,
    Describe,
    Diff,
    Find,
    Graph,
    Ingest,
    Query,
    Report,
    Runs
  }

  alias Gamio.Commands.Module, as: ModuleCommand

  @adapters [store: Gamio.Store.SQLite, git: Gamio.Git.CLI, image: Gamio.Image.Graphviz]

  @commands %{
    "analyze" => Analyze,
    "collect" => Collect,
    "describe" => Describe,
    "diff" => Diff,
    "find" => Find,
    "graph" => Graph,
    "ingest" => Ingest,
    "module" => ModuleCommand,
    "query" => Query,
    "report" => Report,
    "runs" => Runs
  }

  @doc """
  Runs one command with its positional `args` and its options.

  `opts` has string keys and must hold `"cwd"`, the caller's working
  directory. The command module receives the port adapters and decides the
  answer.
  """
  @spec run(String.t() | nil, [String.t()], map()) :: {:ok, map()} | {:error, String.t()}
  def run(nil, _args, _opts),
    do: {:error, "Missing command. Run gamio help to list the commands."}

  def run("help", _args, _opts), do: {:ok, %{data: %{"commands" => commands()}, warnings: []}}

  def run(command, args, opts) do
    with {:ok, module} <- command_module(command),
         :ok <- require_cwd(opts) do
      module.run(args, opts, @adapters)
    end
  end

  @doc """
  Lists every command with its summary, usage and options, sorted by name.
  `gamio help` prints this list; `test/golden/help.json` protects it.
  """
  @spec commands() :: [map()]
  def commands do
    [
      command(
        "analyze",
        "Run one analysis from the catalog and return its findings with file and line evidence.",
        "gamio analyze ID [--params JSON] [--format json|md|table] [--include-tests] [--run ID] [--db PATH]",
        [
          db_option(),
          option(
            "format",
            "json|md|table",
            "json",
            "json prints the JSON document; md and table print Markdown or a text table."
          ),
          include_tests_option(),
          option(
            "params",
            "JSON",
            "{}",
            "Analysis parameters as a JSON object; gamio describe lists each analysis's parameters."
          ),
          run_option()
        ]
      ),
      command(
        "collect",
        "Run the language extractors, read the git history and store one run; a dirty git repository is refused (the .gamio directory is ignored).",
        "gamio collect [--root PATH] [--language LANG] [--phases LIST] [--include-deps true|false] [--coverage PATH] [--credo-json PATH] [--db PATH]",
        [
          option(
            "coverage",
            "PATH",
            nil,
            "Erlang cover data file (mix test --cover --export-coverage NAME writes cover/NAME.coverdata, one per child of an umbrella); repeat the option to import several; adds the coverage phase (elixir only)."
          ),
          option(
            "credo-json",
            "PATH",
            nil,
            "File written by mix credo --format json; adds the credo phase (elixir only)."
          ),
          db_option(),
          option(
            "include-deps",
            "true|false",
            "false",
            "Also record the facts of direct dependencies, with the references inside them (elixir only)."
          ),
          option(
            "language",
            "LANG",
            nil,
            "Collect only this language; default: every language detected under the root."
          ),
          option(
            "phases",
            "LIST",
            "source,beam,groups,xref,tests",
            "Comma-separated subset of source, beam, groups, xref, tests, coverage, credo, ecto (elixir only). coverage and credo also need their path option; coverage and ecto also record source and groups."
          ),
          option("root", "PATH", "<cwd>", "The project root to collect.")
        ]
      ),
      command(
        "describe",
        "Describe the store tables and columns, the run's edge kinds and the analyses for its languages.",
        "gamio describe [--topic TOPIC] [--run ID] [--db PATH]",
        [
          db_option(),
          run_option(),
          option(
            "topic",
            "TOPIC",
            nil,
            "One of tables, edge_kinds, analyses or table:NAME; default: everything."
          )
        ]
      ),
      command(
        "diff",
        "Compare two runs: units added and removed, cycles that appeared or disappeared, and metric deltas.",
        "gamio diff --from ID --to ID [--include-tests] [--db PATH]",
        [
          db_option(),
          option("from", "ID", nil, "Required: the older run id; gamio runs lists them."),
          include_tests_option(),
          option("to", "ID", nil, "Required: the newer run id.")
        ]
      ),
      command(
        "find",
        "Find units, symbols, edges or groups of one run with a structured filter, without SQL.",
        "gamio find --entity NAME [--where JSON] [--fields JSON] [--order JSON] [--limit N] [--cursor N] [--run ID] [--db PATH]",
        [
          option(
            "cursor",
            "N",
            "0",
            "Offset of the first row; pass the next value of the previous answer."
          ),
          db_option(),
          option("entity", "NAME", nil, "Required: edges, groups, symbols or units."),
          option(
            "fields",
            "JSON",
            nil,
            "JSON array of field names; default: every field of the entity."
          ),
          option("limit", "N", "100", "Rows per page, 1 to 1000."),
          option(
            "order",
            "JSON",
            nil,
            "JSON array like [\"field\", \"field desc\"]; default: the entity's natural order."
          ),
          run_option(),
          option(
            "where",
            "JSON",
            nil,
            "JSON object mapping a field to a value, or to {\"op\": value} with op eq, ne, lt, lte, gt, gte, like or in."
          )
        ]
      ),
      command(
        "graph",
        "Part of the run's dependency graph as unit nodes and collapsed edges, or the graph between the run's groups (applications), optionally with a dependency matrix, Mermaid text or a picture file.",
        "gamio graph [--level unit|group] [--scope SCOPE] [--direction out|in|both] [--depth N] [--edge-kinds LIST] [--language LANG] [--limit N] [--include-tests] [--matrix] [--image FILE] [--mermaid] [--run ID] [--db PATH]",
        [
          db_option(),
          option(
            "depth",
            "N",
            "1",
            "Hops to follow from the scope, 0 to 5; the default is 0 for a namespace or units scope."
          ),
          option(
            "direction",
            "out|in|both",
            "both",
            "Which edges to follow from the scope."
          ),
          option(
            "edge-kinds",
            "LIST",
            nil,
            "Comma-separated edge kinds; default: every kind the run declares."
          ),
          option(
            "image",
            "FILE",
            nil,
            "Write the graph, or the matrix when --matrix is given, to a .svg, .png or .dot file. svg and png need Graphviz."
          ),
          include_tests_option(),
          option(
            "language",
            "LANG",
            nil,
            "Only units of this language; also chooses between units that share a name."
          ),
          option(
            "level",
            "unit|group",
            "unit",
            "group returns every group with its units and loc, and edges with the declared kinds and the number of code references; --scope, --direction, --depth and --edge-kinds do not apply."
          ),
          option(
            "limit",
            "N",
            "500",
            "Maximum collapsed edges, 1 to 5000; the answer gives total and truncated."
          ),
          option(
            "matrix",
            nil,
            nil,
            "Flag without a value: add the dependency matrix, at most 100 names, dependencies first; a mark above the diagonal closes a cycle. Uses only the kinds that are code dependencies unless --edge-kinds is given."
          ),
          option(
            "mermaid",
            nil,
            nil,
            "Flag without a value: add the graph as Mermaid text under the mermaid key."
          ),
          run_option(),
          option(
            "scope",
            "SCOPE",
            "all",
            "The part of the graph to return: all, unit:NAME, units:NAME,NAME, group:NAME or namespace:NAME."
          )
        ]
      ),
      command(
        "help",
        "List every command with its options. --help after any command prints the same list.",
        "gamio help",
        []
      ),
      command(
        "ingest",
        "Validate one facts file and store it as a new run. The root must be a clean git repository; no git history is collected, so use collect for history analyses.",
        "gamio ingest FILE [--root PATH] [--db PATH]",
        [
          db_option(),
          option(
            "root",
            "PATH",
            nil,
            "The project root; default: the root named in the facts file."
          )
        ]
      ),
      command(
        "module",
        "Everything known about one unit: facts, attributes, symbols, collapsed edges, unresolved references and neighbours.",
        "gamio module NAME [--depth N] [--language LANG] [--run ID] [--db PATH]",
        [
          db_option(),
          option("depth", "N", "1", "Neighbour hops, 1 to 3."),
          option(
            "language",
            "LANG",
            nil,
            "Choose units of this language when several languages share a name."
          ),
          run_option()
        ]
      ),
      command(
        "query",
        "Run one read-only SELECT or WITH statement with ? parameters against one run. Start the SQL with SELECT or WITH, not a -- comment; add ORDER BY for stable pages.",
        "gamio query SQL [--params JSON] [--limit N] [--cursor N] [--run ID] [--db PATH]",
        [
          option(
            "cursor",
            "N",
            "0",
            "Offset of the first row; pass the next value of the previous answer."
          ),
          db_option(),
          option("limit", "N", "100", "Rows per page, 1 to 1000."),
          option("params", "JSON", nil, "JSON array of values for the ? placeholders, in order."),
          run_option()
        ]
      ),
      command(
        "report",
        "Compose a profile of analyses and dependency diagrams into one Markdown document.",
        "gamio report --profile overview|boundaries|risk [--scope NAME] [--format json|md] [--images DIR] [--image-format svg|png|dot] [--include-tests] [--run ID] [--db PATH]",
        [
          db_option(),
          option(
            "format",
            "json|md",
            "json",
            "json prints the JSON document with the Markdown under data.markdown; md prints the raw Markdown."
          ),
          option(
            "image-format",
            "svg|png|dot",
            "svg",
            "Format of the files that --images writes; svg and png need Graphviz."
          ),
          option(
            "images",
            "DIR",
            nil,
            "Write the graphs and the dependency matrix as picture files to DIR and link them in the Markdown instead of the Mermaid text and the text matrix."
          ),
          include_tests_option(),
          option(
            "profile",
            "overview|boundaries|risk",
            nil,
            "Required: the set of analyses to include."
          ),
          run_option(),
          option(
            "scope",
            "NAME",
            nil,
            "Keep units equal to NAME or under NAME followed by a dot, or the units of one group with group:NAME."
          )
        ]
      ),
      command(
        "runs",
        "List runs newest first with a stale flag against the current git HEAD.",
        "gamio runs [--limit N] [--db PATH]",
        [db_option(), option("limit", "N", "20", "Maximum runs to list.")]
      )
    ]
  end

  defp command(name, summary, usage, options) do
    %{"name" => name, "summary" => summary, "usage" => usage, "options" => options}
  end

  defp option(name, value, default, description) do
    %{"name" => name, "value" => value, "default" => default, "description" => description}
  end

  defp include_tests_option do
    option(
      "include-tests",
      nil,
      nil,
      "Flag without a value: also use the test modules, which are left out by default."
    )
  end

  defp db_option, do: option("db", "PATH", "<cwd>/.gamio/facts.db", "The store file.")
  defp run_option, do: option("run", "ID", "newest", "The run to read; gamio runs lists them.")

  defp command_module(command) do
    case Map.fetch(@commands, command) do
      {:ok, module} ->
        {:ok, module}

      :error ->
        {:error, "Unknown command: #{inspect(command)}. Run gamio help to list the commands."}
    end
  end

  defp require_cwd(%{"cwd" => cwd}) when is_binary(cwd), do: :ok
  defp require_cwd(_opts), do: {:error, "The working directory is missing from the options."}
end
