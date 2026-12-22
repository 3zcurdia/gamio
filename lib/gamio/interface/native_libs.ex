defmodule Gamio.Interface.NativeLibs do
  @moduledoc """
  Extracts exqlite from the escript to a versioned directory under the user
  cache and points the code path at it, before the store is first opened
  (decision D-12). A no-op when exqlite is already on disk.
  """

  @version Mix.Project.config()[:version]

  @doc """
  Makes exqlite's native library loadable.

  A no-op when exqlite is already on disk (under `mix test` it always is);
  otherwise it reads the escript's archive, extracts `exqlite/` to
  `target_dir/0` and points the code path at the extracted `ebin`.
  """
  @spec ensure() :: :ok | {:error, String.t()}
  def ensure do
    if exqlite_on_disk?() do
      :ok
    else
      with {:ok, script} <- script_path(),
           {:ok, archive} <- read_archive(script),
           :ok <- extract(archive, target_dir()) do
        replace_code_path(target_dir())
      end
    end
  end

  @doc """
  The versioned directory under the user cache that holds the extracted
  exqlite library for this Gamio version.
  """
  @spec target_dir() :: String.t()
  def target_dir do
    base = to_string(:filename.basedir(:user_cache, "gamio"))
    Path.join(base, "exqlite-" <> to_string(@version))
  end

  @doc """
  Returns the zip section of an escript's extracted sections, or the error
  that says there is none.
  """
  @spec archive_section([{term(), binary()}]) :: {:ok, binary()} | {:error, String.t()}
  def archive_section(sections) do
    case Enum.find(sections, fn {_name, bin} -> zip?(bin) end) do
      {_name, bin} -> {:ok, bin}
      nil -> {:error, n2()}
    end
  end

  @doc """
  Extracts the `exqlite/` entries of an escript archive into `target` and
  makes the files under `priv` executable; anything else in the archive is
  ignored. Already extracted is `:ok`.
  """
  @spec extract(binary(), String.t()) :: :ok | {:error, String.t()}
  def extract(archive, target) do
    if File.dir?(Path.join(target, "exqlite/priv")) do
      :ok
    else
      extract_now(archive, target)
    end
  end

  defp exqlite_on_disk? do
    case :code.which(Exqlite.Sqlite3) do
      path when is_list(path) -> File.exists?(path)
      _other -> false
    end
  end

  defp script_path do
    case :escript.script_name() do
      path when is_binary(path) or is_list(path) -> {:ok, to_string(path)}
      _other -> {:error, n1()}
    end
  end

  defp read_archive(script) do
    case :escript.extract(String.to_charlist(script), []) do
      {:ok, sections} -> archive_section(sections)
      {:error, _reason} -> {:error, n2()}
    end
  end

  defp zip?(<<0x50, 0x4B, 0x03, 0x04, _rest::binary>>), do: true
  defp zip?(_other), do: false

  defp extract_now(archive, target) do
    case :zip.list_dir(archive) do
      {:ok, entries} -> unpack_exqlite(archive, entries, target)
      {:error, reason} -> {:error, n4(reason)}
    end
  end

  defp unpack_exqlite(archive, entries, target) do
    names =
      for {:zip_file, name, _info, _extra, _cs, _us} <- entries,
          List.starts_with?(name, ~c"exqlite/") do
        name
      end

    if names == [] do
      {:error, n3()}
    else
      unpack(archive, names, target)
    end
  end

  defp unpack(archive, names, target) do
    tmp = target <> ".tmp-" <> Integer.to_string(System.unique_integer([:positive, :monotonic]))

    case File.mkdir_p(tmp) do
      :ok -> unpack_into(archive, names, tmp, target)
      {:error, reason} -> {:error, n4(reason)}
    end
  end

  defp unpack_into(archive, names, tmp, target) do
    result =
      case :zip.extract(archive, [{:file_list, names}, {:cwd, String.to_charlist(tmp)}]) do
        {:ok, _files} -> finish(tmp, target)
        {:error, :eexist} -> :ok
        {:error, reason} -> {:error, n4(reason)}
      end

    File.rm_rf(tmp)
    result
  end

  # Another gamio process may have renamed its own copy into place first;
  # the library is then already there and this copy is dropped.
  defp finish(tmp, target) do
    priv = Path.join(tmp, "exqlite/priv")

    case File.ls(priv) do
      {:ok, entries} ->
        Enum.each(entries, fn entry -> File.chmod(Path.join(priv, entry), 0o755) end)
        File.rename(tmp, target)
        :ok

      {:error, reason} ->
        {:error, n4(reason)}
    end
  end

  defp replace_code_path(target) do
    ebin = Path.join(target, "exqlite/ebin")

    case :code.replace_path(:exqlite, String.to_charlist(ebin)) do
      true ->
        priv = Path.join(target, "exqlite/priv")

        if File.dir?(priv) do
          :ok
        else
          {:error, n6(priv)}
        end

      _other ->
        {:error, n5(ebin)}
    end
  end

  defp n1, do: "Cannot load exqlite: the running program is not an escript."
  defp n2, do: "Cannot load exqlite: the escript has no archive section."
  defp n3, do: "Cannot load exqlite: the escript archive holds no exqlite/ entries."
  defp n4(reason), do: "Cannot load exqlite: extraction failed: #{inspect(reason)}."
  defp n5(ebin), do: "Cannot load exqlite: cannot point the code path at #{ebin}."
  defp n6(priv), do: "Cannot load exqlite: the extracted library is missing at #{priv}."
end
