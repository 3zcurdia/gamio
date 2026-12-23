# Writes Livebook notebooks about one gamio run: `index.livemd` for an umbrella
# and one notebook per application, with the sections of `mix arch.report
# --format livemd` from archeometer.
#
#     elixir gamio_report.exs [--root DIR] [--db FILE] [--run ID] [--app NAME]...
#                             [--out DIR] [--limit N] [--gamio FILE] [--force]
#
# Every table is a live cell with its result saved below it, and every picture
# is a file in `files/`, so the notebooks can be read without running them.
# Needs Elixir 1.18 or newer and gamio. Graphviz is optional: without it the
# graphs are Mermaid blocks and the matrix is text.

defmodule GamioReport.Treemap do
  @moduledoc false

  @width 1000
  @height 600

  # A squarified treemap of `{module, lines}` pairs, nested by namespace.
  def svg(sizes) do
    tree =
      Enum.reduce(sizes, %{}, fn {name, loc}, tree ->
        put(tree, String.split(name, "."), name, loc)
      end)

    boxes = tree |> place({0.0, 0.0, @width * 1.0, @height * 1.0}) |> Enum.map_join("\n", &box/1)

    """
    <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 #{@width} #{@height}" font-family="Helvetica, Arial, sans-serif" font-size="11">
    <rect width="#{@width}" height="#{@height}" fill="#ffffff"/>
    #{boxes}
    </svg>
    """
  end

  defp put(tree, [part], name, loc),
    do:
      Map.update(tree, part, {loc, {name, loc}, %{}}, fn {sum, _own, kids} ->
        {sum + loc, {name, loc}, kids}
      end)

  defp put(tree, [part | rest], name, loc) do
    {sum, own, kids} = Map.get(tree, part, {0, nil, %{}})
    Map.put(tree, part, {sum + loc, own, put(kids, rest, name, loc)})
  end

  defp place(tree, area) do
    tree
    |> Enum.map(fn {_part, {sum, own, kids}} -> {sum, own, kids} end)
    |> Enum.sort_by(fn {sum, own, kids} -> {-sum, inspect(own), map_size(kids)} end)
    |> squarify(area)
    |> Enum.flat_map(fn
      {{_sum, own, kids}, rect} when kids == %{} ->
        [{own, rect}]

      {{_sum, nil, kids}, rect} ->
        place(kids, inset(rect))

      {{_sum, {_name, loc} = own, kids}, rect} ->
        place(Map.put(kids, "", {loc, own, %{}}), inset(rect))
    end)
  end

  defp inset({x, y, w, h}) when w > 8 and h > 8, do: {x + 1, y + 1, w - 2, h - 2}
  defp inset(rect), do: rect

  defp squarify([], _area), do: []

  defp squarify(items, {_x, _y, w, h} = area) do
    total = items |> Enum.map(&elem(&1, 0)) |> Enum.sum()
    scale = w * h / max(total, 1)
    {row, rest} = row(items, min(w, h), scale)
    {placed, left} = lay(row, area, scale)
    placed ++ squarify(rest, left)
  end

  # Adds items to the row while the worst aspect ratio in it improves.
  defp row([first | rest], side, scale),
    do: row(rest, [first], worst([first], side, scale), side, scale)

  defp row([], row, _worst, _side, _scale), do: {Enum.reverse(row), []}

  defp row([next | rest] = items, row, worst, side, scale) do
    candidate = worst([next | row], side, scale)

    if candidate <= worst,
      do: row(rest, [next | row], candidate, side, scale),
      else: {Enum.reverse(row), items}
  end

  defp worst(row, side, scale) do
    areas = Enum.map(row, &(elem(&1, 0) * scale))
    sum = max(Enum.sum(areas), 1.0e-9)

    max(
      side * side * Enum.max(areas) / (sum * sum),
      sum * sum / (side * side * max(Enum.min(areas), 1.0e-9))
    )
  end

  defp lay(row, {x, y, w, h}, scale) do
    sum = Enum.sum(Enum.map(row, &elem(&1, 0))) * scale

    if w >= h do
      depth = sum / max(h, 1.0e-9)

      {placed, _end} =
        Enum.map_reduce(row, y, fn item, at ->
          cut(item, at, scale / max(depth, 1.0e-9), &{x, &1, depth, &2})
        end)

      {placed, {x + depth, y, max(w - depth, 0.0), h}}
    else
      depth = sum / max(w, 1.0e-9)

      {placed, _end} =
        Enum.map_reduce(row, x, fn item, at ->
          cut(item, at, scale / max(depth, 1.0e-9), &{&1, y, &2, depth})
        end)

      {placed, {x, y + depth, w, max(h - depth, 0.0)}}
    end
  end

  defp cut(item, at, factor, rect) do
    length = elem(item, 0) * factor
    {{item, rect.(at, length)}, at + length}
  end

  defp box({{name, loc}, {x, y, w, h}}) do
    label = label(name, w, h)

    "<g><title>#{escape(name)}: #{loc} lines</title>" <>
      ~s(<rect x="#{n(x + 1)}" y="#{n(y + 1)}" width="#{n(max(w - 2, 0.5))}" height="#{n(max(h - 2, 0.5))}" rx="2" fill="#84b9f3"/>) <>
      if(label,
        do: ~s(<text x="#{n(x + 6)}" y="#{n(y + 15)}" fill="#191919">#{escape(label)}</text>),
        else: ""
      ) <>
      if(label && h > 34 && w > 60,
        do: ~s(<text x="#{n(x + 6)}" y="#{n(y + 29)}" fill="#191919">#{loc} lines</text>),
        else: ""
      ) <> "</g>"
  end

  defp label(_name, _w, h) when h < 20, do: nil

  # The full name, else its last part, else that part cut to the width.
  defp label(name, w, _h) do
    room = trunc((w - 12) / 6.4)
    last = name |> String.split(".") |> List.last()

    cond do
      String.length(name) <= room -> name
      String.length(last) <= room -> last
      room >= 5 -> String.slice(last, 0, room - 1) <> "…"
      true -> nil
    end
  end

  defp n(number), do: :erlang.float_to_binary(number * 1.0, decimals: 1)

  defp escape(text),
    do:
      text
      |> String.replace("&", "&amp;")
      |> String.replace("<", "&lt;")
      |> String.replace(">", "&gt;")
end

defmodule GamioReport do
  @moduledoc false

  @switches [
    root: :string,
    db: :string,
    run: :integer,
    app: :keep,
    out: :string,
    limit: :integer,
    gamio: :string,
    force: :boolean
  ]
  @no_tests "NOT IN (SELECT unit_name FROM unit_attributes WHERE key = 'test' AND value = 'true')"
  @otp ["Agent", "Application", "DynamicSupervisor", "GenEvent", "GenServer", "Supervisor"]
  @phases "source,beam,groups,xref,tests,ecto"

  def main(argv) do
    ctx = argv |> options() |> context()
    apps = apps(ctx)
    File.mkdir_p!(Path.join(ctx.out, "files"))
    index = if match?([_, _ | _], apps), do: [{"index", index(ctx, apps)}], else: []

    files =
      for {name, {title, sections, pictures}} <-
            index ++ Enum.map(apps, &{file(&1), page(ctx, &1)}) do
        path = Path.join(ctx.out, name <> ".livemd")
        File.write!(path, notebook(ctx, title, sections, pictures))
        path
      end

    IO.puts(
      JSON.encode!(%{
        "run_id" => ctx.run,
        "stale" => ctx.stale,
        "graphviz" => ctx.graphviz,
        "notebooks" => files
      })
    )
  end

  # -- Options and gamio ------------------------------------------------------

  defp options(argv) do
    case OptionParser.parse(argv, strict: @switches) do
      {opts, [], []} ->
        opts

      {_opts, rest, bad} ->
        fail("Unknown arguments: #{Enum.join(rest ++ Enum.map(bad, &elem(&1, 0)), " ")}")
    end
  end

  defp context(opts) do
    root = Path.expand(opts[:root] || ".")
    gamio = gamio(opts[:gamio])
    db = Path.expand(opts[:db] || Path.join(root, ".gamio/facts.db"))
    base = %{gamio: gamio, store: ["--db", db], root: root, limit: opts[:limit] || 10}
    if base.limit not in 1..1000, do: fail("--limit needs an integer from 1 to 1000.")
    unless File.regular?(db), do: fail("There is no store at #{db}. Run gamio collect first.")

    run = pick_run(call(base, ["runs", "--limit", "1000"])["runs"], opts[:run])

    ctx =
      Map.merge(base, %{
        run: run["id"],
        stale: run["stale"],
        db: db,
        store: ["--db", db, "--run", "#{run["id"]}"]
      })

    out = Path.expand(opts[:out] || Path.join(Path.dirname(db), "report"))

    if Path.wildcard(Path.join(out, "*.livemd")) != [] and !opts[:force],
      do: fail("#{out} already holds notebooks. Pass --force to replace them, or --out DIR.")

    phases =
      for row <- rows(ctx, "SELECT name FROM phase_results WHERE status = 'ok'"), do: row["name"]

    kinds =
      for row <-
            rows(ctx, "SELECT DISTINCT name FROM edge_kinds WHERE dependency = 1 ORDER BY name"),
          do: row["name"]

    ecto =
      for row <-
            rows(
              ctx,
              "SELECT DISTINCT name FROM edge_kinds WHERE name LIKE 'ecto_%' ORDER BY name"
            ),
          do: row["name"]

    Map.merge(ctx, %{
      out: out,
      phases: phases,
      kinds: kinds,
      ecto: ecto,
      only: Keyword.get_values(opts, :app),
      graphviz: System.find_executable("dot") != nil
    })
  end

  defp gamio(nil),
    do: System.find_executable("gamio") || fail("gamio was not found on PATH. Pass --gamio FILE.")

  defp gamio(path),
    do: if(File.regular?(path), do: Path.expand(path), else: fail("There is no file #{path}."))

  defp pick_run([], _id), do: fail("The store holds no run. Run gamio collect first.")
  defp pick_run([newest | _], nil), do: newest

  defp pick_run(runs, id),
    do: Enum.find(runs, &(&1["id"] == id)) || fail("The store has no run #{id}.")

  defp call(ctx, args) do
    {output, _status} = System.cmd(ctx.gamio, args ++ ctx.store, cd: ctx.root)

    case JSON.decode(output) do
      {:ok, %{"ok" => true, "data" => data}} ->
        data

      {:ok, %{"error" => "Unknown option" <> _ = message}} ->
        fail("#{message} The installed gamio is older than this skill; update it.")

      {:ok, %{"error" => message}} ->
        fail("gamio #{hd(args)}: #{message}")

      _other ->
        fail("gamio #{hd(args)} did not answer with JSON: #{output}")
    end
  end

  defp query(ctx, sql, params),
    do: call(ctx, ["query", sql, "--params", JSON.encode!(params), "--limit", "1000"])

  defp rows(ctx, sql, params \\ []), do: query(ctx, sql, params)["rows"]

  defp fail(message) do
    IO.puts(:stderr, "error: " <> message)
    System.halt(1)
  end

  defp apps(ctx) do
    names =
      for row <- rows(ctx, "SELECT DISTINCT name FROM groups WHERE external = 0 ORDER BY name"),
          do: row["name"]

    case ctx.only -- names do
      _none when names == [] ->
        fail("Run #{ctx.run} holds no application.")

      [] ->
        if ctx.only == [], do: names, else: Enum.uniq(ctx.only)

      unknown ->
        fail(
          "Unknown application #{Enum.join(unknown, ", ")}. The run holds: #{Enum.join(names, ", ")}."
        )
    end
  end

  # -- Pages ------------------------------------------------------------------

  defp index(ctx, apps) do
    sql = """
    SELECT g.name, COUNT(u.name) AS num_mods, COALESCE(SUM(u.loc), 0) AS num_lines,
           COUNT(s.unit_name) AS num_ecto_schemas
    FROM groups g
    LEFT JOIN units u ON u.language = g.language AND u.group_name = g.name AND u.name #{@no_tests}
    LEFT JOIN unit_attributes s
      ON s.language = u.language AND s.unit_name = u.name AND s.key = 'ecto_schema' AND s.value = 'true'
    WHERE g.external = 0
    GROUP BY g.name
    ORDER BY num_mods DESC, g.name
    """

    total = "SELECT COALESCE(SUM(loc), 0) AS num_lines FROM units WHERE name #{@no_tests}"
    links = Enum.map_join(apps, "\n", &"* [#{&1}](#{file(&1)}.livemd)")

    build("Project Index", [
      {"Project structure",
       [
         "List of applications, their size (measured in lines of code) and their module count.",
         table(ctx, sql, []),
         if("ecto" in ctx.phases,
           do: nil,
           else: "The Ecto phase did not run, so the schemas are not counted."
         ),
         "The total number of lines of code is",
         table(ctx, total, []),
         "Dependency graph between applications (open the image in another tab if it is too small). " <>
           "The arrows carry the number of references in the code.",
         picture(ctx, "index-applications", ["--level", "group"])
       ]},
      {"Applications", [links]}
    ])
  end

  defp page(ctx, app) do
    build(app, [
      {"Size", size(ctx, app)},
      {"Complexity", complexity(ctx, app)},
      {"Core Modules", core(ctx, app)},
      {"Dependency Cycles", cycles(ctx, app)},
      {"Building Blocks", building_blocks(ctx, app)},
      {"Public API", public_api(ctx, app)},
      {"Ecto", ecto(ctx, app)},
      {"OTP", otp(ctx, app)},
      {"Test Coverage", coverage(ctx, app)}
    ])
  end

  defp size(ctx, app) do
    sql =
      "SELECT name, loc AS num_lines\nFROM units\nWHERE group_name = ? AND name #{@no_tests}\nORDER BY num_lines DESC, name\nLIMIT "

    sizes =
      for row <- rows(ctx, sql <> "1000", [app]),
          row["num_lines"] > 0,
          do: {row["name"], row["num_lines"]}

    [
      "Top #{ctx.limit} largest modules, measured by LoC (Lines of Code).",
      table(ctx, sql <> "#{ctx.limit}", [app]),
      if(sizes != [],
        do:
          "This treemap represents a hierarchical decomposition of modules. The area of each module represents its relative size."
      ),
      if(sizes != [],
        do:
          attach(ctx, "#{file(app)}-treemap.svg", "Module sizes", GamioReport.Treemap.svg(sizes))
      )
    ]
  end

  defp complexity(ctx, app) do
    modules = """
    SELECT s.unit_name AS name, SUM(s.complexity) AS aggregated_cc,
           ROUND(SUM(s.complexity) * 1.0 / COUNT(*), 2) AS average_cc
    FROM symbols s
    JOIN units u ON u.language = s.language AND u.name = s.unit_name
    WHERE u.group_name = ? AND u.name #{@no_tests} AND s.complexity IS NOT NULL
    GROUP BY s.unit_name
    ORDER BY average_cc DESC, name
    LIMIT #{ctx.limit}
    """

    functions = """
    SELECT s.unit_name AS module_name, s.name AS fun_name, s.arity AS fun_arity, s.complexity AS fun_cc,
           s.file, s.line_start AS line
    FROM symbols s
    JOIN units u ON u.language = s.language AND u.name = s.unit_name
    WHERE u.group_name = ? AND u.name #{@no_tests} AND s.complexity IS NOT NULL
    ORDER BY fun_cc DESC, module_name, fun_name, fun_arity
    LIMIT #{ctx.limit}
    """

    [
      "Top #{ctx.limit} modules with the most complexity.",
      table(ctx, modules, [app]),
      "Top #{ctx.limit} functions with the most complexity.",
      table(ctx, functions, [app])
    ]
  end

  defp core(ctx, app) do
    most = """
    SELECT e.from_unit AS name, COUNT(DISTINCT e.to_unit) AS num_callees
    FROM edges e
    JOIN edge_kinds k ON k.language = e.language AND k.name = e.kind AND k.dependency = 1
    JOIN units u ON u.language = e.language AND u.name = e.from_unit
    WHERE u.group_name = ? AND u.name #{@no_tests} AND e.from_unit <> e.to_unit
    GROUP BY e.from_unit
    ORDER BY num_callees DESC, name
    LIMIT #{ctx.limit}
    """

    both = """
    WITH biggest AS (
      SELECT name FROM units
      WHERE group_name = ? AND name #{@no_tests}
      ORDER BY loc DESC, name
      LIMIT #{ctx.limit}
    ),
    most_dependencies AS (
    #{most |> String.trim() |> String.replace(~r/^/m, "  ")}
    )
    SELECT name FROM biggest INTERSECT SELECT name FROM most_dependencies
    """

    [
      "Modules with the most dependencies.",
      table(ctx, most, [app]),
      "Possibly the intersection between the biggest modules and those with the most dependencies gives us a hint about the core modules.",
      table(ctx, both, [app, app])
      | units_graph(
          ctx,
          "#{file(app)}-core",
          names(ctx, both, [app, app]),
          ctx.kinds,
          "This is the dependency graph between the (hypothetically) core modules."
        )
    ]
  end

  defp cycles(ctx, app) do
    scope = JSON.encode!(%{"scope" => "group:" <> app, "limit" => 1000})
    findings = call(ctx, ["analyze", "coupling.cycles", "--params", scope])["findings"]
    groups = Enum.map(findings, &cycle_members/1)

    matrix = [
      "A row depends on the column. An orange cell, above the diagonal, closes a cyclic dependency between modules (open the image in another tab if it is too small).",
      picture(ctx, "#{file(app)}-matrix", ["--scope", "group:" <> app, "--depth", "0", "--matrix"])
    ]

    case Enum.sort_by(groups, &{-length(&1), &1}) do
      [] ->
        matrix ++ ["There are no cyclic dependencies."]

      [largest | _] = all ->
        matrix ++
          [
            "Groups of cyclic dependencies: #{length(all)}. The largest has #{length(largest)} modules.",
            text(["name"], Enum.map(largest, &%{"name" => &1}))
          ] ++
          units_graph(
            ctx,
            "#{file(app)}-largest-cycle",
            largest,
            ctx.kinds,
            "This is the dependency graph of the largest group."
          )
    end
  end

  defp cycle_members(finding), do: finding["metrics"]["members"]

  defp building_blocks(ctx, app) do
    sql = """
    SELECT e.to_unit AS name, COUNT(DISTINCT e.from_unit) AS num_callers
    FROM edges e
    JOIN edge_kinds k ON k.language = e.language AND k.name = e.kind AND k.dependency = 1
    JOIN units u ON u.language = e.language AND u.name = e.to_unit
    WHERE u.group_name = ? AND u.name #{@no_tests} AND e.from_unit <> e.to_unit
    GROUP BY e.to_unit
    ORDER BY num_callers DESC, name
    LIMIT #{ctx.limit}
    """

    ["Modules most used within the project.", table(ctx, sql, [app])]
  end

  defp public_api(ctx, app) do
    sql = """
    SELECT s.unit_name AS name, COUNT(*) AS num_funs
    FROM symbols s
    JOIN units u ON u.language = s.language AND u.name = s.unit_name
    WHERE u.group_name = ? AND u.name #{@no_tests} AND s.public = 1
    GROUP BY s.unit_name
    ORDER BY num_funs DESC, name
    LIMIT #{ctx.limit}
    """

    ["Modules with the most public functions and macros.", table(ctx, sql, [app])]
  end

  defp ecto(ctx, app) do
    sql = """
    SELECT u.name, u.file, u.line
    FROM units u
    JOIN unit_attributes a ON a.language = u.language AND a.unit_name = u.name AND a.key = 'ecto_schema' AND a.value = 'true'
    WHERE u.group_name = ? AND u.name #{@no_tests}
    ORDER BY u.name
    """

    if "ecto" in ctx.phases do
      ["These are the Ecto schemas defined in the application.", table(ctx, sql, [app])] ++
        units_graph(
          ctx,
          "#{file(app)}-ecto",
          names(ctx, sql, [app]),
          ctx.ecto,
          "These are the associations between the Ecto schemas (open the image in another tab if it is too small)."
        )
    else
      [not_collected("gamio collect --phases #{@phases}")]
    end
  end

  defp otp(ctx, app) do
    sql = """
    SELECT b.value AS otp_behaviour, u.name AS module, u.file, u.line
    FROM unit_attributes a
    JOIN units u ON u.language = a.language AND u.name = a.unit_name
    JOIN json_each(a.value) b
    WHERE a.key = 'behaviours' AND a.value_type = 'json' AND b.value IN (#{Enum.map_join(@otp, ", ", &"'#{&1}'")})
      AND u.group_name = ? AND u.name #{@no_tests}
    ORDER BY otp_behaviour, module
    """

    ["These are the modules implementing OTP behaviours.", table(ctx, sql, [app])]
  end

  defp coverage(ctx, app) do
    sql = """
    SELECT u.name, u.loc AS num_lines, ROUND(c.covered_lines * 1.0 / c.relevant_lines, 2) AS coverage,
           c.relevant_lines - c.covered_lines AS uncovered_lines
    FROM coverage c
    JOIN units u ON u.language = c.language AND u.name = c.unit_name
    WHERE c.symbol_name = '' AND c.relevant_lines > 0 AND u.group_name = ? AND u.name #{@no_tests}
      AND c.covered_lines * 1.0 / c.relevant_lines < 0.5
    ORDER BY uncovered_lines DESC, u.name
    LIMIT #{ctx.limit}
    """

    if "coverage" in ctx.phases,
      do: [
        "Modules with less than half of their lines covered, by uncovered lines.",
        table(ctx, sql, [app])
      ],
      else: [
        not_collected(
          "mix test --cover --export-coverage gamio` and `gamio collect --phases #{@phases},coverage --coverage cover/gamio.coverdata"
        )
      ]
  end

  defp not_collected(command),
    do: "Not collected in this run. Run `#{command}`, then create the report again."

  # -- Notebook parts ---------------------------------------------------------

  defp names(ctx, sql, params), do: Enum.map(rows(ctx, sql, params), & &1["name"])

  defp units_graph(_ctx, _name, units, kinds, _text) when units == [] or kinds == [], do: []

  defp units_graph(ctx, name, units, kinds, text) do
    scope = "units:" <> Enum.join(units, ",")
    [text, picture(ctx, name, ["--scope", scope, "--edge-kinds", Enum.join(kinds, ",")])]
  end

  # A live cell with the result of the query saved as its output.
  defp table(ctx, sql, params) do
    sql = String.trim(sql)
    %{"columns" => columns, "rows" => rows} = query(ctx, sql, params)

    arguments =
      if params == [], do: "", else: ", [#{Enum.map_join(params, ", ", fn _app -> "app" end)}]"

    code = "GamioNotebook.table(\"\"\"\n#{sql}\n\"\"\"#{arguments})"
    "```elixir\n#{code}\n```\n\n<!-- livebook:{\"output\":true} -->\n\n" <> text(columns, rows)
  end

  defp text(_columns, []), do: "```\nNone.\n```"

  defp text(columns, rows) do
    lines = [columns | Enum.map(rows, fn row -> Enum.map(columns, &to_string(row[&1])) end)]

    widths =
      lines
      |> Enum.zip_with(& &1)
      |> Enum.map(fn column -> column |> Enum.map(&String.length/1) |> Enum.max() end)

    body =
      Enum.map_join(lines, "\n", fn line ->
        line
        |> Enum.zip_with(widths, &String.pad_trailing/2)
        |> Enum.join("  ")
        |> String.trim_trailing()
      end)

    "```\n#{body}\n```"
  end

  defp picture(%{graphviz: true} = ctx, name, args) do
    file = name <> ".svg"
    data = call(ctx, ["graph", "--image", Path.join([ctx.out, "files", file])] ++ args)
    {:picture, file, "![#{name}](files/#{file})" <> cut(data["matrix"])}
  end

  defp picture(ctx, _name, args) do
    data = call(ctx, ["graph", "--mermaid"] ++ args)

    if data["matrix"],
      do: "```text\n#{data["matrix"]["text"]}\n```" <> cut(data["matrix"]),
      else: "```mermaid\n#{data["mermaid"]}\n```"
  end

  defp cut(%{"truncated" => true, "total" => total, "units" => units}),
    do:
      "\n\nThe matrix shows the #{length(units)} modules with the most dependencies, of #{total}."

  defp cut(_matrix), do: ""

  defp attach(ctx, file, title, content) do
    File.write!(Path.join([ctx.out, "files", file]), content)
    {:picture, file, "![#{title}](files/#{file})"}
  end

  defp build(title, sections) do
    pictures = for {_name, parts} <- sections, {:picture, file, _markdown} <- parts, do: file

    sections =
      for {name, parts} <- sections do
        body =
          parts
          |> Enum.reject(&is_nil/1)
          |> Enum.map_join("\n\n", fn part -> if is_tuple(part), do: elem(part, 2), else: part end)

        "## #{name}\n\n#{body}"
      end

    {title, sections, pictures}
  end

  defp notebook(ctx, title, sections, pictures) do
    entries = Enum.map(pictures, &%{"name" => &1, "type" => "attachment"})
    metadata = JSON.encode!(%{"file_entries" => entries, "persist_outputs" => true})

    explore =
      "## Explore\n\nChange the scope or the query and run the cell. `gamio describe` lists the tables.\n\n" <>
        explore(title)

    Enum.join(
      [
        "<!-- livebook:#{metadata} -->",
        "# Gamio - #{title}",
        setup(ctx, title) | sections ++ [explore]
      ],
      "\n\n"
    ) <> "\n"
  end

  defp explore("Project Index"),
    do: "```elixir\nGamioNotebook.graph([\"--level\", \"group\"])\n```"

  defp explore(_app),
    do:
      "```elixir\nGamioNotebook.graph([\"--scope\", \"group:\" <> app, \"--depth\", \"0\"])\n```\n\n```elixir\nGamioNotebook.table(\"SELECT name, kind, loc FROM units WHERE group_name = ? LIMIT 20\", [app])\n```"

  defp setup(ctx, title) do
    """
    ```elixir
    Mix.install([
      {:kino, "~> 0.14"},
      {:jason, "~> 1.4"}
    ])

    # Every cell below reads run #{ctx.run} of the gamio store.

    defmodule GamioNotebook do
      @gamio #{inspect(ctx.gamio)}
      @store ["--db", #{inspect(ctx.db)}, "--run", "#{ctx.run}"]

      def table(sql, params \\\\ []) do
        data = run(["query", sql, "--params", Jason.encode!(params), "--limit", "1000"])
        Kino.DataTable.new(data["rows"], keys: data["columns"])
      end

      def graph(options) do
        file = Path.join(System.tmp_dir!(), "gamio-#\{System.unique_integer([:positive])}.svg")
        run(["graph", "--image", file | options])
        svg = File.read!(file)
        File.rm!(file)
        Kino.Image.new(svg, :svg)
      end

      def run(arguments) do
        {output, _status} = System.cmd(@gamio, arguments ++ @store)

        case Jason.decode!(output) do
          %{"ok" => true, "data" => data} -> data
          %{"error" => message} -> raise message
        end
      end
    end

    app = #{inspect(title)}
    ```\
    """
  end

  defp file(app), do: String.replace(app, ~r/[^A-Za-z0-9_.-]/, "-")
end

GamioReport.main(System.argv())
