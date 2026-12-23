defmodule Gamio.Analysis.Params do
  @moduledoc """
  Decodes and validates the parameters of one analysis call, and matches
  a namespace scope on dot boundaries.

  Every failure is a plain message naming the offending parameter and,
  for an unknown parameter, the valid ones.
  """

  @doc """
  Decodes the `--params` value: `nil` gives an empty object, a JSON
  object gives its map, and anything else is refused.
  """
  @spec decode(String.t() | nil) :: {:ok, map()} | {:error, String.t()}
  def decode(nil), do: {:ok, %{}}

  def decode(value) when is_binary(value) do
    case Jason.decode(value) do
      {:ok, params} when is_map(params) -> {:ok, params}
      _other -> {:error, "Option --params needs a JSON object."}
    end
  end

  @doc """
  Refuses the first unknown parameter key in sorted order, naming the
  valid parameters.
  """
  @spec validate_keys(map(), String.t(), [String.t()]) :: :ok | {:error, String.t()}
  def validate_keys(params, analysis_id, allowed) do
    unknown =
      params
      |> Map.keys()
      |> Enum.sort()
      |> Enum.find(&(&1 not in allowed))

    case unknown do
      nil -> :ok
      key -> {:error, pa11(key, analysis_id, allowed)}
    end
  end

  @doc """
  Returns the optional scope: `nil` when absent, otherwise a namespace (a
  non-empty string) or the set of names that `resolve_scope/2` put there.
  """
  @spec scope(map(), String.t()) :: {:ok, Gamio.Selection.scope()} | {:error, String.t()}
  def scope(params, analysis_id) do
    case Map.fetch(params, "scope") do
      :error -> {:ok, nil}
      {:ok, value} when is_binary(value) and value != "" -> {:ok, value}
      {:ok, %MapSet{} = names} -> {:ok, names}
      {:ok, _value} -> {:error, pa2(analysis_id)}
    end
  end

  @doc """
  Replaces a `group:NAME` scope by the set of names it selects in `data`.
  """
  @spec resolve_scope(map(), map()) :: {:ok, map()} | {:error, String.t()}
  def resolve_scope(%{"scope" => "group:" <> _name = scope} = params, data) do
    with {:ok, names} <- Gamio.Selection.resolve_scope(data, scope) do
      {:ok, %{params | "scope" => names}}
    end
  end

  def resolve_scope(params, _data), do: {:ok, params}

  @doc """
  Returns the `limit` parameter: `default` when absent, otherwise an
  integer from 1 to 1000 inclusive.
  """
  @spec limit(map(), String.t(), pos_integer()) ::
          {:ok, pos_integer()} | {:error, String.t()}
  def limit(params, analysis_id, default) do
    case Map.fetch(params, "limit") do
      :error -> {:ok, default}
      {:ok, value} when is_integer(value) and value >= 1 and value <= 1000 -> {:ok, value}
      {:ok, _value} -> {:error, pa3(analysis_id)}
    end
  end

  @doc """
  Returns the `internal_segment` parameter: `"Internal"` when absent,
  otherwise a non-empty string.
  """
  @spec internal_segment(map(), String.t()) :: {:ok, String.t()} | {:error, String.t()}
  def internal_segment(params, analysis_id) do
    case Map.fetch(params, "internal_segment") do
      :error -> {:ok, "Internal"}
      {:ok, value} when is_binary(value) and value != "" -> {:ok, value}
      {:ok, _value} -> {:error, pa4(analysis_id)}
    end
  end

  @doc """
  Returns the edge kinds to include: every declared kind when absent,
  otherwise the given non-empty list of declared kind names.
  """
  @spec edge_kinds(map(), String.t(), [String.t()]) ::
          {:ok, [String.t()]} | {:error, String.t()}
  def edge_kinds(params, analysis_id, declared_names) do
    declared = declared_names |> Enum.uniq() |> Enum.sort()

    case Map.fetch(params, "edge_kinds") do
      :error -> {:ok, declared}
      {:ok, value} -> validate_edge_kinds(value, analysis_id, declared)
    end
  end

  @doc """
  Parses `edge_kinds` like `edge_kinds/3`, but when the key is absent it
  selects only the kinds whose `"dependency"` is not `false`.
  """
  @spec dependency_kinds(map(), String.t(), [map()]) ::
          {:ok, [String.t()]} | {:error, String.t()}
  def dependency_kinds(params, analysis_id, edge_kind_records) do
    if Map.has_key?(params, "edge_kinds") do
      edge_kinds(params, analysis_id, Enum.map(edge_kind_records, & &1["name"]))
    else
      {:ok,
       edge_kind_records
       |> Enum.reject(&(&1["dependency"] == false))
       |> Enum.map(& &1["name"])
       |> Enum.uniq()
       |> Enum.sort()}
    end
  end

  @doc """
  Returns the `allowed` group layering: an empty object when absent,
  otherwise an object mapping group names to arrays of known group
  names.
  """
  @spec allowed(map(), String.t(), [String.t()]) ::
          {:ok, map()} | {:error, String.t()}
  def allowed(params, analysis_id, group_names) do
    known = group_names |> Enum.uniq() |> Enum.sort()

    case Map.fetch(params, "allowed") do
      :error -> {:ok, %{}}
      {:ok, value} -> validate_allowed(value, analysis_id, known)
    end
  end

  @doc """
  Returns whether `name` is inside `scope`; see `Gamio.Selection.in_scope?/2`.
  """
  @spec in_scope?(String.t(), Gamio.Selection.scope()) :: boolean()
  defdelegate in_scope?(name, scope), to: Gamio.Selection

  @doc """
  Returns the descriptor of the `scope` parameter.
  """
  @spec scope_meta() :: map()
  def scope_meta do
    %{
      "name" => "scope",
      "type" => "string",
      "required" => false,
      "default" => nil,
      "description" =>
        "Restrict the analysis to names equal to this value or starting with it followed by a dot, or to one group with group:NAME."
    }
  end

  @doc """
  Returns the descriptor of the `limit` parameter with the given default.
  """
  @spec limit_meta(pos_integer()) :: map()
  def limit_meta(default) do
    %{
      "name" => "limit",
      "type" => "integer",
      "required" => false,
      "default" => default,
      "description" => "Maximum number of findings to return (1 to 1000)."
    }
  end

  @doc """
  Returns the descriptor of the `edge_kinds` parameter with the given
  description.
  """
  @spec edge_kinds_meta(String.t()) :: map()
  def edge_kinds_meta(description) do
    %{
      "name" => "edge_kinds",
      "type" => "array of strings",
      "required" => false,
      "default" => nil,
      "description" => description
    }
  end

  @doc """
  Returns the descriptor of the `allowed` parameter.
  """
  @spec allowed_meta() :: map()
  def allowed_meta do
    %{
      "name" => "allowed",
      "type" => "object of arrays of strings",
      "required" => false,
      "default" => %{},
      "description" =>
        "Allowed group-to-group edges as {from: [to, ...]}; edges into external groups are always allowed."
    }
  end

  @doc """
  Returns the descriptor of the `internal_segment` parameter.
  """
  @spec internal_segment_meta() :: map()
  def internal_segment_meta do
    %{
      "name" => "internal_segment",
      "type" => "string",
      "required" => false,
      "default" => "Internal",
      "description" => "Namespace segment that marks internal units."
    }
  end

  defp validate_edge_kinds(value, analysis_id, declared) do
    if valid_edge_kinds?(value) do
      case Enum.find(value, &(&1 not in declared)) do
        nil -> {:ok, value}
        name -> {:error, pa_unknown_kind(name, analysis_id, declared)}
      end
    else
      {:error, pa5(analysis_id)}
    end
  end

  defp valid_edge_kinds?(value) when is_list(value) and value != [] do
    Enum.all?(value, &is_binary/1)
  end

  defp valid_edge_kinds?(_value), do: false

  defp validate_allowed(value, analysis_id, known) do
    if valid_allowed?(value) do
      case unknown_group(value, known) do
        nil -> {:ok, value}
        name -> {:error, pa_unknown_group(name, analysis_id, known)}
      end
    else
      {:error, pa8(analysis_id)}
    end
  end

  defp valid_allowed?(value) when is_map(value) do
    Enum.all?(value, fn {key, targets} ->
      is_binary(key) and is_list(targets) and Enum.all?(targets, &is_binary/1)
    end)
  end

  defp valid_allowed?(_value), do: false

  defp unknown_group(allowed, known) do
    Enum.find_value(Enum.sort(Map.keys(allowed)), fn key ->
      case Enum.find([key | allowed[key]], &(&1 not in known)) do
        nil -> nil
        name -> name
      end
    end)
  end

  defp pa2(id), do: "Analysis \"#{id}\" parameter \"scope\" needs a non-empty string."

  defp pa3(id),
    do: ~s{Analysis "#{id}" parameter "limit" needs a positive integer no larger than 1000.}

  defp pa4(id), do: "Analysis \"#{id}\" parameter \"internal_segment\" needs a non-empty string."

  defp pa5(id),
    do: "Analysis \"#{id}\" parameter \"edge_kinds\" needs a non-empty array of edge kind names."

  defp pa8(id),
    do:
      "Analysis \"#{id}\" parameter \"allowed\" needs an object mapping group names to arrays of group names."

  defp pa11(key, id, allowed) do
    "Unknown parameter \"#{key}\" for analysis \"#{id}\". Valid parameters: #{Enum.join(allowed, ", ")}."
  end

  defp pa_unknown_kind(name, id, []),
    do: "Unknown edge kind \"#{name}\" for analysis \"#{id}\". The run declares no edge kinds."

  defp pa_unknown_kind(name, id, declared) do
    "Unknown edge kind \"#{name}\" for analysis \"#{id}\". Declared edge kinds: #{Enum.join(declared, ", ")}."
  end

  defp pa_unknown_group(name, id, []),
    do:
      "Analysis \"#{id}\" parameter \"allowed\" names unknown group \"#{name}\". The run records no groups."

  defp pa_unknown_group(name, id, known) do
    "Analysis \"#{id}\" parameter \"allowed\" names unknown group \"#{name}\". Known groups: #{Enum.join(known, ", ")}."
  end
end
