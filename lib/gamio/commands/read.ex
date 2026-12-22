defmodule Gamio.Commands.Read do
  @moduledoc """
  Shared plumbing for the read-only exploration commands: building the
  context, resolving the run to read and parsing the numeric options.
  """

  @doc """
  Builds the context: the store is `opts["db"]` when given, otherwise
  `.gamio/facts.db` under `opts["cwd"]`.
  """
  @spec context(map(), keyword()) :: Gamio.Context.t()
  def context(opts, adapters) do
    cwd = opts["cwd"]
    db_path = Map.get(opts, "db") || Path.join(cwd, ".gamio/facts.db")
    Gamio.Context.new(db_path, adapters[:store], adapters[:git])
  end

  @doc """
  Resolves the run to read: the `--run` id when given, otherwise the newest
  run (`nil` is passed to the store).
  """
  @spec resolve_run(map(), keyword(), Gamio.Context.t()) :: {:ok, map()} | {:error, String.t()}
  def resolve_run(opts, adapters, ctx) do
    case requested_run(opts) do
      {:ok, requested} -> adapters[:store].resolve_run(ctx, requested)
      {:error, _message} = error -> error
    end
  end

  @doc """
  Parses `--limit`: default 100, at most 1000.
  """
  @spec limit(map()) :: {:ok, pos_integer()} | {:error, String.t()}
  def limit(opts), do: bounded_positive(opts, "limit", 100, 1000)

  @doc """
  Parses `--cursor`: a non-negative offset, default 0.
  """
  @spec cursor(map()) :: {:ok, non_neg_integer()} | {:error, String.t()}
  def cursor(opts) do
    case Map.fetch(opts, "cursor") do
      :error ->
        {:ok, 0}

      {:ok, value} ->
        case Integer.parse(value) do
          {n, ""} when n >= 0 -> {:ok, n}
          _other -> {:error, "Option --cursor needs a non-negative integer."}
        end
    end
  end

  @doc """
  Parses a bounded positive integer option: `default` when absent, otherwise
  a value from 1 to `max` inclusive.
  """
  @spec bounded_positive(map(), String.t(), pos_integer(), pos_integer()) ::
          {:ok, pos_integer()} | {:error, String.t()}
  def bounded_positive(opts, name, default, max) do
    case Map.fetch(opts, name) do
      :error ->
        {:ok, default}

      {:ok, value} ->
        case Integer.parse(value) do
          {n, ""} when n >= 1 and n <= max -> {:ok, n}
          _other -> {:error, sr6(name, max)}
        end
    end
  end

  @doc """
  Returns `:ok` when `args` is empty, or the no-arguments error for `command`.
  """
  @spec no_args([String.t()], String.t()) :: :ok | {:error, String.t()}
  def no_args([], _command), do: :ok
  def no_args(_args, command), do: {:error, ~s(Command "#{command}" takes no arguments.)}

  @doc """
  Returns the single argument, or the one-argument error describing it.
  """
  @spec one_arg([String.t()], String.t(), String.t()) ::
          {:ok, String.t()} | {:error, String.t()}
  def one_arg([value], _command, _description), do: {:ok, value}

  def one_arg(_args, command, description) do
    {:error, ~s(Command "#{command}" takes one argument: #{description}.)}
  end

  defp requested_run(opts) do
    case Map.fetch(opts, "run") do
      :error ->
        {:ok, nil}

      {:ok, value} ->
        case Integer.parse(value) do
          {n, ""} when n > 0 -> {:ok, n}
          _other -> {:error, "Option --run needs a positive integer."}
        end
    end
  end

  defp sr6(name, max), do: "Option --#{name} needs a positive integer no larger than #{max}."
end
