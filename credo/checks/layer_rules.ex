defmodule Gamio.Credo.LayerRules do
  @moduledoc false

  use Credo.Check,
    id: "GAM001",
    base_priority: :high,
    category: :warning,
    explanations: [
      check: """
      Modules in lib/gamio/domain/, lib/gamio/query/, lib/gamio/analysis/ and
      lib/gamio/render/ must not call Code.eval_string, System.cmd or
      Mix.Shell.cmd. Modules in lib/gamio/domain/ must not reference Mix,
      Exqlite or File.
      """
    ]

  @pure_dirs ["lib/gamio/domain/", "lib/gamio/query/", "lib/gamio/analysis/", "lib/gamio/render/"]
  @domain_dir "lib/gamio/domain/"
  @banned_calls [{"Code", :eval_string}, {"System", :cmd}, {"Mix.Shell", :cmd}]
  @banned_roots ["Mix", "Exqlite", "File"]
  @call_prefix "Modules in lib/gamio/domain/, lib/gamio/query/, lib/gamio/analysis/ and " <>
                 "lib/gamio/render/ must not call "
  @reference_prefix "Modules in lib/gamio/domain/ must not reference Mix, Exqlite or File (found "

  @impl true
  def run(%SourceFile{} = source_file, params) do
    filename = String.replace_prefix(source_file.filename, "./", "")
    issue_meta = IssueMeta.for(source_file, params)
    pure? = Enum.any?(@pure_dirs, &String.starts_with?(filename, &1))
    domain? = String.starts_with?(filename, @domain_dir)

    if pure? do
      source_file
      |> SourceFile.ast()
      |> Macro.prewalk([], fn node, acc -> {node, detect(node, domain?) ++ acc} end)
      |> elem(1)
      |> Enum.uniq()
      |> Enum.sort()
      |> Enum.map(fn {line, trigger, message} ->
        format_issue(issue_meta, line_no: line, trigger: trigger, message: message)
      end)
    else
      []
    end
  end

  defp detect({{:., meta, [{:__aliases__, _, parts}, fun]}, _, _}, _domain?) when is_atom(fun) do
    module = Enum.map_join(parts, ".", &to_string/1)

    if {module, fun} in @banned_calls do
      trigger = module <> "." <> Atom.to_string(fun)
      [{meta[:line] || 1, trigger, @call_prefix <> trigger <> "."}]
    else
      []
    end
  end

  defp detect({:__aliases__, meta, [root | _] = parts}, true) when is_atom(root) do
    root_name = Atom.to_string(root)

    if root_name in @banned_roots do
      trigger = Enum.map_join(parts, ".", &to_string/1)
      [{meta[:line] || 1, trigger, @reference_prefix <> root_name <> ")."}]
    else
      []
    end
  end

  defp detect(_node, _domain?), do: []
end
