defmodule Gamio.Analysis.History do
  @moduledoc """
  Shared pure rules of the five history analyses: parameters and the time
  window anchored at the newest commit, path matching, the noise rule, the
  still-exists rule, churn and bug-fix counts, firefighting commits, author
  slices, the squash-merge hint and the shared read-first finding.
  """

  alias Gamio.Analysis.{Finding, Params}

  @noise_names [
    "package-lock.json",
    "yarn.lock",
    "pnpm-lock.yaml",
    "Gemfile.lock",
    "mix.lock",
    "poetry.lock",
    "Cargo.lock",
    "go.sum",
    "composer.lock",
    "erl_crash.dump"
  ]
  @noise_suffixes [".min.js", ".min.css", ".snap", ".beam"]
  @noise_dirs ["node_modules", "vendor", "dist", "build", "_build", "deps", "cover", "doc"]
  @bugfix ~r/fix|bug|broken|hotfix|regression/i
  @firefighting ~r/revert|hotfix|emergency|rollback/i
  @pr_suffix ~r/\(#\d+\)\z/
  @author_cap 20

  @doc "Metadata of the `since` parameter."
  @spec since_meta() :: map()
  def since_meta do
    %{
      "name" => "since",
      "type" => "string",
      "required" => false,
      "default" => nil,
      "description" =>
        "Start date of the window as YYYY-MM-DD; default: 365 days before the newest commit."
    }
  end

  @doc "Metadata of the `until` parameter."
  @spec until_meta() :: map()
  def until_meta do
    %{
      "name" => "until",
      "type" => "string",
      "required" => false,
      "default" => nil,
      "description" => "End date of the window as YYYY-MM-DD; default: the newest commit date."
    }
  end

  @doc "Metadata of the `path` parameter."
  @spec path_meta() :: map()
  def path_meta do
    %{
      "name" => "path",
      "type" => "string",
      "required" => false,
      "default" => nil,
      "description" => "Relative path prefix limiting commits and files to that subtree."
    }
  end

  @doc """
  Validates the parameters and the run's history and resolves the window.
  `ranked` is true for an analysis that accepts the `limit` key; the
  analysis never reads it, because `gamio analyze` applies the limit.
  """
  @spec prepare(map(), map(), String.t(), boolean()) :: {:ok, map()} | {:error, String.t()}
  def prepare(run_data, params, analysis_id, ranked) do
    allowed = if ranked, do: ["since", "until", "path", "limit"], else: ["since", "until", "path"]

    with :ok <- Params.validate_keys(params, analysis_id, allowed),
         {:ok, since} <- date_param(params, "since", analysis_id),
         {:ok, until} <- date_param(params, "until", analysis_id),
         {:ok, path} <- path_param(params, analysis_id),
         {:ok, history} <- fetch_history(run_data, analysis_id) do
      window(history, since, until, path, analysis_id)
    end
  end

  @doc "Returns true for lockfiles, vendored, generated and build files."
  @spec noise?(String.t()) :: boolean()
  def noise?(path) do
    segments = String.split(path, "/")
    base = List.last(segments)
    dirs = Enum.drop(segments, -1)

    base in @noise_names or String.ends_with?(base, @noise_suffixes) or
      String.contains?(path, "CHANGELOG") or Enum.any?(dirs, &(&1 in @noise_dirs))
  end

  @doc "Returns true when `file` is `path` or lies under it; `nil` matches every file."
  @spec path_match?(String.t(), String.t() | nil) :: boolean()
  def path_match?(_file, nil), do: true
  def path_match?(file, path), do: file == path or String.starts_with?(file, path <> "/")

  @doc "Returns true when the commit's date lies inside the window, both ends included."
  @spec in_window?(map(), map()) :: boolean()
  def in_window?(commit, opts),
    do: commit["date"] >= opts["since"] and commit["date"] <= opts["until"]

  @doc "Returns the commits that touch `path`; every commit when `path` is `nil`."
  @spec in_path_commits(map(), String.t() | nil) :: [map()]
  def in_path_commits(history, nil), do: history["commits"]

  def in_path_commits(history, path) do
    Enum.filter(history["commits"], fn commit ->
      Enum.any?(commit["files"], &path_match?(&1, path))
    end)
  end

  @doc "Counts, per live file, the commits in the window and path that touched it."
  @spec churn_counts(map(), map()) :: %{String.t() => pos_integer()}
  def churn_counts(history, opts), do: count_files(history, opts, nil)

  @doc "Counts, per live file, the bug-fix commits in the window and path that touched it."
  @spec bugfix_counts(map(), map()) :: %{String.t() => pos_integer()}
  def bugfix_counts(history, opts), do: count_files(history, opts, @bugfix)

  @doc "Returns the firefighting commits in the window and path, newest first."
  @spec firefighting_commits(map(), map()) :: [map()]
  def firefighting_commits(history, opts) do
    history
    |> in_path_commits(opts["path"])
    |> Enum.filter(&(in_window?(&1, opts) and Regex.match?(@firefighting, &1["subject"])))
    |> Enum.sort_by(&{&1["date"], &1["hash"]}, :desc)
  end

  @doc "Returns up to five files to read first, each with the sorted signals that named it."
  @spec read_first(map(), map()) :: [map()]
  def read_first(history, opts) do
    churn = churn_counts(history, opts)
    bugs = bugfix_counts(history, opts)

    fires =
      for commit <- firefighting_commits(history, opts),
          file <- commit["files"],
          live?(file, history, opts),
          into: MapSet.new(),
          do: file

    (Map.keys(churn) ++ Map.keys(bugs) ++ MapSet.to_list(fires))
    |> Enum.uniq()
    |> Enum.map(&read_first_entry(&1, churn, bugs, fires))
    |> Enum.sort_by(fn {key, _entry} -> key end)
    |> Enum.take(5)
    |> Enum.map(fn {_key, entry} -> entry end)
  end

  @doc "Builds the shared read-first finding of an analysis."
  @spec read_first_finding(String.t(), map(), map()) :: Gamio.Analysis.finding()
  def read_first_finding(analysis_id, history, opts) do
    files = read_first(history, opts)
    evidence = Enum.map(files, &%{"file" => &1["file"], "line" => nil})

    rationale =
      case files do
        [] ->
          "No files carry history signals in the window."

        _files ->
          "Read these #{length(files)} files first; each entry lists the history signals that named it."
      end

    Finding.new(
      analysis_id <> ":read_first",
      "low",
      "Files to read first",
      "Read first",
      %{"files" => files},
      evidence,
      rationale
    )
  end

  @doc "Returns every author of the commits, sorted by name, with commit count and share."
  @spec shares([map()]) :: [map()]
  def shares([]), do: []

  def shares(commits) do
    total = length(commits)

    commits
    |> Enum.frequencies_by(& &1["author"])
    |> Enum.sort()
    |> Enum.map(fn {author, count} ->
      %{"author" => author, "commits" => count, "share" => Float.round(count / total, 3)}
    end)
  end

  @doc """
  Summarises the authors of the commits: the commit count, the number of
  authors, how many authors make at least half of the commits, and at most
  20 authors (those with the most commits, ties by name) listed by name.
  """
  @spec author_slice([map()]) :: map()
  def author_slice(commits) do
    all = shares(commits)

    listed =
      all
      |> Enum.sort_by(&{-&1["commits"], &1["author"]})
      |> Enum.take(@author_cap)
      |> Enum.sort_by(& &1["author"])

    %{
      "commits" => length(commits),
      "authors_total" => length(all),
      "authors_for_50pct" => authors_for_half(all, length(commits)),
      "authors" => listed
    }
  end

  @doc "Returns every month from the month of `since` to the month of `until`, as YYYY-MM."
  @spec months(String.t(), String.t()) :: [String.t()]
  def months(since, until) do
    last = year_month(until)

    since
    |> year_month()
    |> Stream.iterate(&next_month/1)
    |> Enum.take_while(&(&1 <= last))
    |> Enum.map(fn {year, month} ->
      "#{year}-#{month |> Integer.to_string() |> String.pad_leading(2, "0")}"
    end)
  end

  @doc "Counts the newest 200 commit subjects that end with a pull-request number."
  @spec squash_hint(map()) :: non_neg_integer()
  def squash_hint(history) do
    history["commits"]
    |> Enum.sort_by(&{&1["date"], &1["hash"]}, :desc)
    |> Enum.take(200)
    |> Enum.count(&Regex.match?(@pr_suffix, &1["subject"]))
  end

  defp date_param(params, key, analysis_id) do
    with {:ok, value} when is_binary(value) <- Map.fetch(params, key),
         {:ok, date} <- Date.from_iso8601(value) do
      {:ok, date}
    else
      :error ->
        {:ok, nil}

      _invalid ->
        {:error, ~s{Analysis "#{analysis_id}" parameter "#{key}" needs a YYYY-MM-DD date.}}
    end
  end

  defp path_param(params, analysis_id) do
    case Map.fetch(params, "path") do
      :error ->
        {:ok, nil}

      {:ok, value} when is_binary(value) ->
        relative_path(String.trim_trailing(value, "/"), analysis_id)

      {:ok, _other} ->
        {:error, hp4(analysis_id)}
    end
  end

  defp relative_path(path, analysis_id) do
    segments = String.split(path, "/")

    if path == "" or String.starts_with?(path, "/") or
         Enum.any?(segments, &(&1 in ["", ".", ".."])) do
      {:error, hp4(analysis_id)}
    else
      {:ok, path}
    end
  end

  defp fetch_history(%{"history" => %{"status" => "ok", "commits" => [_ | _]} = history}, _id),
    do: {:ok, history}

  defp fetch_history(%{"history" => %{"status" => status, "message" => message}}, analysis_id)
       when status in ["skipped", "failed"] do
    {:error,
     ~s{Analysis "#{analysis_id}" needs git history, but the run's history phase was #{status} (#{message}). Run gamio collect in a git repository.}}
  end

  defp fetch_history(_run_data, analysis_id) do
    {:error,
     ~s{Analysis "#{analysis_id}" needs git history, but the run has none. Run gamio collect in a git repository.}}
  end

  defp window(history, since, until, path, analysis_id) do
    newest = history["commits"] |> Enum.map(& &1["date"]) |> Enum.max()
    until_date = until || Date.from_iso8601!(newest)
    since_date = since || Date.add(until_date, -365)

    if Date.compare(since_date, until_date) == :gt do
      {:error, ~s{Analysis "#{analysis_id}" parameter "since" must not be after "until".}}
    else
      {:ok,
       %{
         "history" => history,
         "since" => Date.to_iso8601(since_date),
         "until" => Date.to_iso8601(until_date),
         "path" => path
       }}
    end
  end

  defp count_files(history, opts, pattern) do
    for commit <- in_path_commits(history, opts["path"]),
        in_window?(commit, opts),
        pattern == nil or Regex.match?(pattern, commit["subject"]),
        file <- commit["files"],
        live?(file, history, opts),
        reduce: %{} do
      counts -> Map.update(counts, file, 1, &(&1 + 1))
    end
  end

  defp live?(file, history, opts) do
    path_match?(file, opts["path"]) and not noise?(file) and file in history["files"]
  end

  defp read_first_entry(file, churn, bugs, fires) do
    churn_count = Map.get(churn, file, 0)
    bug_count = Map.get(bugs, file, 0)

    signals =
      [
        {"bugfixes", bug_count > 0},
        {"churn", churn_count > 0},
        {"firefighting", MapSet.member?(fires, file)},
        {"risk_overlap", churn_count > 0 and bug_count > 0}
      ]
      |> Enum.filter(fn {_name, on} -> on end)
      |> Enum.map(fn {name, _on} -> name end)

    key = {-length(signals), -(churn_count * bug_count), -churn_count, -bug_count, file}
    {key, %{"file" => file, "signals" => signals}}
  end

  defp authors_for_half(shares, total) do
    shares
    |> Enum.map(& &1["commits"])
    |> Enum.sort(:desc)
    |> Enum.reduce_while({0, 0}, fn count, {sum, authors} ->
      if sum * 2 >= total, do: {:halt, {sum, authors}}, else: {:cont, {sum + count, authors + 1}}
    end)
    |> elem(1)
  end

  defp year_month(date) do
    {:ok, parsed} = Date.from_iso8601(date)
    {parsed.year, parsed.month}
  end

  defp next_month({year, 12}), do: {year + 1, 1}
  defp next_month({year, month}), do: {year, month + 1}

  defp hp4(analysis_id),
    do: ~s{Analysis "#{analysis_id}" parameter "path" needs a non-empty relative path.}
end
