defmodule FactsExtractor.Groups do
  @moduledoc false

  def collect(cwd, include_deps) do
    config = Mix.Project.config()
    own = root_group(config, cwd) ++ child_groups(cwd)
    deps = if include_deps, do: dep_groups(own, cwd), else: []
    groups = own ++ deps
    names = Enum.map(groups, & &1["name"])
    {edges, unresolved} = edges_and_unresolved(own, names)

    {%{"groups" => groups}, Enum.map(groups, &group_record/1), edges, unresolved}
  end

  defp root_group(config, cwd) do
    case config[:app] do
      nil -> []
      app -> [group(app, ".", cwd, false, config)]
    end
  end

  defp child_groups(cwd) do
    (Mix.Project.apps_paths() || %{})
    |> Enum.sort_by(fn {app, _path} -> Atom.to_string(app) end)
    |> Enum.map(fn {app, path} ->
      dir = Path.expand(path, cwd)
      config = Mix.Project.in_project(app, dir, fn _module -> Mix.Project.config() end)
      group(app, Path.relative_to(dir, cwd), dir, false, config)
    end)
  end

  defp dep_groups(own, cwd) do
    own_names = Enum.map(own, & &1["name"])
    paths = Mix.Project.deps_paths()

    own
    |> Enum.flat_map(& &1["dep_apps"])
    |> Enum.uniq()
    |> Enum.reject(&(Atom.to_string(&1) in own_names))
    |> Enum.map(fn app -> dep_group(app, Path.expand(paths[app] || "deps/#{app}", cwd), cwd) end)
  end

  defp dep_group(app, dir, cwd) do
    config =
      if File.exists?(Path.join(dir, "mix.exs")) do
        Mix.Project.in_project(app, dir, fn _module -> Mix.Project.config() end)
      else
        []
      end

    group(app, Path.relative_to(dir, cwd), dir, true, config)
  end

  defp group(app, path, dir, external, config) do
    %{
      "name" => Atom.to_string(app),
      "mix_app" => app,
      "path" => path,
      "dir" => dir,
      "external" => external,
      "dep_apps" => Enum.map(config[:deps] || [], &elem(&1, 0)),
      "elixirc_paths" => config[:elixirc_paths],
      "test_paths" => config[:test_paths] || ["test"]
    }
  end

  defp group_record(group) do
    %{
      "record" => "group",
      "name" => group["name"],
      "kind" => "otp_app",
      "path" => group["path"],
      "external" => group["external"]
    }
  end

  defp edges_and_unresolved(own, names) do
    root = Enum.find(own, &(&1["path"] == "."))

    umbrella =
      for child <- own,
          root != nil,
          child != root,
          do: edge(child["name"], root["name"], "in_umbrella")

    pairs = for group <- own, app <- group["dep_apps"], do: {group, Atom.to_string(app)}
    {found, missing} = Enum.split_with(pairs, fn {_group, dep} -> dep in names end)
    dependency = Enum.map(found, fn {group, dep} -> edge(group["name"], dep, "dependency") end)
    {umbrella ++ dependency, Enum.map(missing, &unresolved/1)}
  end

  defp mix_file("."), do: "mix.exs"
  defp mix_file(path), do: Path.join(path, "mix.exs")

  defp edge(from, to, kind) do
    %{"record" => "group_edge", "from" => from, "to" => to, "kind" => kind}
  end

  defp unresolved({group, dep}) do
    %{
      "record" => "unresolved",
      "phase" => "groups",
      "ref" => dep,
      "reason" =>
        "dependency group \"#{dep}\" is not recorded; run collect with --include-deps true to record it",
      "file" => mix_file(group["path"]),
      "line" => nil
    }
  end
end
