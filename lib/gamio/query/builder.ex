defmodule Gamio.Query.Builder do
  @moduledoc """
  Turns the structured `find` options (`--where`, `--fields`, `--order`)
  into one parameterized SQL statement over one entity.

  Field names come only from `Gamio.Query.Schema`; every value is a bound
  parameter, so no input is ever pasted into the SQL text.
  """

  alias Gamio.Query.Schema

  @comparisons %{
    "eq" => "=",
    "ne" => "!=",
    "lt" => "<",
    "lte" => "<=",
    "gt" => ">",
    "gte" => ">="
  }

  @sb2 "Option --fields needs a JSON array of field names."
  @sb5 "Option --where needs a JSON object of field conditions."
  @sb8 ~s{Operator "like" in --where needs a string value.}
  @sb9 ~s{Operator "in" in --where needs a non-empty array of values.}
  @sb10 ~s{Option --order needs a JSON array like ["field", "field desc"].}

  @doc """
  Builds the SQL, the bound parameters and the selected fields for one
  entity from the string options `"where"`, `"fields"` and `"order"`.
  """
  @spec find(String.t(), map()) ::
          {:ok, %{sql: String.t(), params: [term()], fields: [String.t()]}}
          | {:error, String.t()}
  def find(entity, opts) do
    case Schema.entity(entity) do
      nil -> {:error, sb1(entity)}
      spec -> build(entity, spec, opts)
    end
  end

  defp build(entity, spec, opts) do
    with {:ok, fields} <- fields(entity, spec, opts["fields"]),
         {:ok, clauses, params} <- where(entity, spec, opts["where"]),
         {:ok, order} <- order(entity, spec, opts["order"]) do
      {:ok, %{sql: sql(entity, fields, clauses, order), params: params, fields: fields}}
    end
  end

  defp fields(_entity, spec, nil), do: {:ok, spec.fields}

  defp fields(entity, spec, raw) do
    case Jason.decode(raw) do
      {:ok, [_ | _] = names} -> check_fields(entity, spec, names)
      _other -> {:error, @sb2}
    end
  end

  defp check_fields(entity, spec, names) do
    cond do
      not Enum.all?(names, &is_binary/1) -> {:error, @sb2}
      duplicate = first_duplicate(names) -> {:error, sb3(duplicate)}
      unknown = Enum.find(names, &(&1 not in spec.fields)) -> {:error, sb4(unknown, entity)}
      true -> {:ok, names}
    end
  end

  defp first_duplicate(names) do
    names
    |> Enum.with_index()
    |> Enum.find_value(fn {name, index} -> if name in Enum.take(names, index), do: name end)
  end

  defp where(_entity, _spec, nil), do: {:ok, [], []}

  defp where(entity, spec, raw) do
    case Jason.decode(raw) do
      {:ok, conditions} when is_map(conditions) ->
        conditions |> Enum.sort() |> conditions(entity, spec, [], [])

      _other ->
        {:error, @sb5}
    end
  end

  defp conditions([], _entity, _spec, clauses, params), do: {:ok, clauses, params}

  defp conditions([{field, value} | rest], entity, spec, clauses, params) do
    if field in spec.fields do
      with {:ok, new_clauses, new_params} <- condition(field, value) do
        conditions(rest, entity, spec, clauses ++ new_clauses, params ++ new_params)
      end
    else
      {:error, sb4(field, entity)}
    end
  end

  defp condition(field, nil), do: {:ok, [quoted(field) <> " IS NULL"], []}

  defp condition(field, value) when is_map(value) and map_size(value) == 0,
    do: {:error, sb6(field)}

  defp condition(field, value) when is_map(value),
    do: value |> Enum.sort() |> operators(field, [], [])

  defp condition(field, value) when is_list(value), do: {:error, sb6(field)}
  defp condition(field, value), do: {:ok, [quoted(field) <> " = ?"], [bound(value)]}

  defp operators([], _field, clauses, params), do: {:ok, clauses, params}

  defp operators([{op, value} | rest], field, clauses, params) do
    with {:ok, clause, new_params} <- operator(op, field, value) do
      operators(rest, field, clauses ++ [clause], params ++ new_params)
    end
  end

  defp operator("eq", field, nil), do: {:ok, quoted(field) <> " IS NULL", []}
  defp operator("ne", field, nil), do: {:ok, quoted(field) <> " IS NOT NULL", []}

  defp operator("like", field, value) when is_binary(value),
    do: {:ok, quoted(field) <> " LIKE ?", [value]}

  defp operator("like", _field, _value), do: {:error, @sb8}
  defp operator("in", field, [_ | _] = values), do: in_clause(field, values)
  defp operator("in", _field, _value), do: {:error, @sb9}

  defp operator(op, field, value) do
    cond do
      not Map.has_key?(@comparisons, op) -> {:error, sb7(op)}
      scalar?(value) -> {:ok, quoted(field) <> " " <> @comparisons[op] <> " ?", [bound(value)]}
      true -> {:error, sb6(field)}
    end
  end

  defp in_clause(field, values) do
    if Enum.all?(values, &scalar?/1) do
      marks = Enum.map_join(values, ", ", fn _value -> "?" end)
      {:ok, quoted(field) <> " IN (" <> marks <> ")", Enum.map(values, &bound/1)}
    else
      {:error, sb6(field)}
    end
  end

  defp scalar?(value), do: is_binary(value) or is_number(value) or is_boolean(value)

  defp bound(true), do: 1
  defp bound(false), do: 0
  defp bound(value), do: value

  defp order(_entity, spec, nil), do: {:ok, spec.default_order}

  defp order(entity, spec, raw) do
    case Jason.decode(raw) do
      {:ok, [_ | _] = entries} -> order_entries(entries, entity, spec, [])
      _other -> {:error, @sb10}
    end
  end

  defp order_entries([], _entity, _spec, acc), do: {:ok, Enum.reverse(acc)}

  defp order_entries([entry | rest], entity, spec, acc) do
    with {:ok, pair} <- order_entry(entry, entity, spec) do
      order_entries(rest, entity, spec, [pair | acc])
    end
  end

  defp order_entry(entry, entity, spec) when is_binary(entry) do
    case String.split(entry) do
      [field] -> order_field(field, "asc", entity, spec)
      [field, direction] -> order_direction(field, direction, entity, spec)
      _other -> {:error, @sb10}
    end
  end

  defp order_entry(_entry, _entity, _spec), do: {:error, @sb10}

  defp order_direction(field, direction, entity, spec) do
    case String.downcase(direction) do
      dir when dir in ["asc", "desc"] -> order_field(field, dir, entity, spec)
      _other -> {:error, sb11(direction, field)}
    end
  end

  defp order_field(field, dir, entity, spec) do
    if field in spec.fields, do: {:ok, {field, dir}}, else: {:error, sb4(field, entity)}
  end

  defp sql(entity, fields, clauses, order) do
    select = "SELECT " <> Enum.map_join(fields, ", ", &quoted/1) <> " FROM " <> quoted(entity)
    filter = if clauses == [], do: "", else: " WHERE " <> Enum.join(clauses, " AND ")

    sort =
      " ORDER BY " <>
        Enum.map_join(order, ", ", fn {field, dir} ->
          quoted(field) <> " " <> String.upcase(dir)
        end)

    select <> filter <> sort
  end

  defp quoted(name), do: ~s{"#{name}"}

  defp sb1(entity),
    do: ~s{Unknown entity "#{entity}". Valid entities: edges, groups, symbols, units.}

  defp sb3(field), do: ~s{Option --fields lists field "#{field}" more than once.}
  defp sb4(field, entity), do: ~s{Unknown field "#{field}" for entity "#{entity}".}
  defp sb6(field), do: ~s{Invalid value for field "#{field}" in --where.}

  defp sb7(op),
    do: ~s{Unknown operator "#{op}" in --where; allowed: eq, ne, lt, lte, gt, gte, like, in.}

  defp sb11(direction, field),
    do: ~s{Invalid order direction "#{direction}" for field "#{field}"; use asc or desc.}
end
