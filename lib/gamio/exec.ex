defmodule Gamio.Exec do
  @moduledoc """
  Runs an external program with an argument list, an explicit working
  directory, captured output and a timeout.

  Used by the adapters that run programs (`Gamio.Extract.Runner` and
  `Gamio.Git.CLI`). On a timeout it kills the program's whole process group,
  so a wrapper script and the programs it started stop with it. The program
  is the leader of its own process group, so the group never contains Gamio
  itself. The captured output is made valid UTF-8 with
  `String.replace_invalid/1`, so it can always be encoded as JSON.
  """

  @doc """
  Runs `executable` with `args` in the directory `cd` and waits at most
  `timeout_ms` milliseconds.

  Returns `{:ok, {output, exit_status}}` with stdout and stderr combined, or
  `{:error, :timeout}` after the program's process group has been killed.
  `executable` must be an absolute path or a name found on `PATH`; a name
  that is not found returns `{:error, :not_found}`.
  """
  @spec run(String.t(), [String.t()], String.t(), pos_integer()) ::
          {:ok, {String.t(), non_neg_integer()}} | {:error, :timeout | :not_found}
  def run(executable, args, cd, timeout_ms) do
    case System.find_executable(executable) do
      nil -> {:error, :not_found}
      path -> open(path, args, cd, timeout_ms)
    end
  end

  defp open(path, args, cd, timeout_ms) do
    port =
      Port.open({:spawn_executable, path}, [
        :binary,
        :exit_status,
        :stderr_to_stdout,
        :hide,
        args: args,
        cd: cd
      ])

    deadline = System.monotonic_time(:millisecond) + timeout_ms
    collect(port, [], deadline)
  end

  defp collect(port, acc, deadline) do
    remaining = max(deadline - System.monotonic_time(:millisecond), 0)

    receive do
      {^port, {:data, data}} ->
        collect(port, [acc | data], deadline)

      {^port, {:exit_status, status}} ->
        {:ok, {String.replace_invalid(IO.iodata_to_binary(acc)), status}}
    after
      remaining -> kill(port)
    end
  end

  # The port is closed before the group is killed: once the program dies the
  # port closes by itself, and closing a closed port raises.
  defp kill(port) do
    case Port.info(port, :os_pid) do
      {:os_pid, os_pid} ->
        Port.close(port)
        kill_group(os_pid)

      nil ->
        :ok
    end

    flush(port)
    {:error, :timeout}
  end

  # Without a kill executable (minimal containers have none) the port is
  # already closed, so the leader is gone; only its children may survive.
  # The "--" matters: procps kill before 4.0.5 misparses a multi-digit
  # negative pid given as an option (a pid starting with 1 becomes -1,
  # which signals every process); after "--" it parses the operand as-is.
  defp kill_group(os_pid) do
    case System.find_executable("kill") do
      nil -> :ok
      kill -> System.cmd(kill, ["-s", "KILL", "--", "-#{os_pid}"], stderr_to_stdout: true)
    end
  end

  defp flush(port) do
    receive do
      {^port, _message} -> flush(port)
    after
      0 -> :ok
    end
  end
end
