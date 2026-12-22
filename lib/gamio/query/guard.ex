defmodule Gamio.Query.Guard do
  @moduledoc """
  The read-only check for `query`: a pure tokenizer that accepts exactly one
  `SELECT` statement, or one `WITH` statement whose main verb is `SELECT`.

  Comments and quoted text are skipped, so a keyword inside them never
  counts. The store connection is opened read-only as a second defense.
  """

  @empty "The SQL statement is empty."
  @several "Only one SQL statement is allowed."
  @not_read_only "The SQL statement is not read-only; only SELECT and WITH queries are allowed."
  @space [?\s, ?\t, ?\n, ?\r, ?\f]

  @doc """
  Checks one SQL statement and returns it without the comments and
  whitespace around it and without its optional trailing semicolon.
  """
  @spec check(String.t()) :: {:ok, String.t()} | {:error, String.t()}
  def check(sql) when is_binary(sql) do
    with {:ok, tokens} <- tokenize(sql, 0, []),
         {:ok, body} <- single_statement(tokens),
         :ok <- read_only(body) do
      {:ok, slice(sql, body)}
    end
  end

  defp tokenize(sql, pos, acc) when pos >= byte_size(sql), do: {:ok, Enum.reverse(acc)}
  defp tokenize(sql, pos, acc), do: token(sql, pos, rest_of(sql, pos), acc)

  defp rest_of(sql, pos), do: binary_part(sql, pos, byte_size(sql) - pos)

  defp token(sql, pos, <<c, _::binary>>, acc) when c in @space, do: tokenize(sql, pos + 1, acc)

  defp token(sql, pos, <<"--", rest::binary>>, acc) do
    case :binary.match(rest, "\n") do
      {at, 1} -> tokenize(sql, pos + 2 + at + 1, acc)
      :nomatch -> {:ok, Enum.reverse(acc)}
    end
  end

  defp token(sql, pos, <<"/*", rest::binary>>, acc) do
    case :binary.match(rest, "*/") do
      {at, 2} -> tokenize(sql, pos + 2 + at + 2, acc)
      :nomatch -> {:error, @not_read_only}
    end
  end

  defp token(sql, pos, <<q, _::binary>>, acc) when q in [?', ?", ?`] do
    quoted(sql, pos, pos + 1, q, acc)
  end

  defp token(sql, pos, <<?[, rest::binary>>, acc) do
    case :binary.match(rest, "]") do
      {at, 1} -> tokenize(sql, pos + at + 2, [{:literal, nil, pos, pos + at + 2} | acc])
      :nomatch -> {:error, @not_read_only}
    end
  end

  defp token(sql, pos, <<c, _::binary>>, acc) when c in [?(, ?), ?,, ?;] do
    tokenize(sql, pos + 1, [{:symbol, <<c>>, pos, pos + 1} | acc])
  end

  defp token(sql, pos, <<c, _::binary>> = rest, acc)
       when c in ?a..?z or c in ?A..?Z or c == ?_ do
    size = word_size(rest, 0)
    word = sql |> binary_part(pos, size) |> String.upcase()
    tokenize(sql, pos + size, [{:word, word, pos, pos + size} | acc])
  end

  defp token(sql, pos, _rest, acc) do
    tokenize(sql, pos + 1, [{:other, nil, pos, pos + 1} | acc])
  end

  defp quoted(sql, start, pos, q, acc) do
    case rest_of(sql, pos) do
      <<^q, ^q, _::binary>> -> quoted(sql, start, pos + 2, q, acc)
      <<^q, _::binary>> -> tokenize(sql, pos + 1, [{:literal, nil, start, pos + 1} | acc])
      <<_, _::binary>> -> quoted(sql, start, pos + 1, q, acc)
      <<>> -> {:error, @not_read_only}
    end
  end

  defp word_size(<<c, rest::binary>>, size)
       when c in ?a..?z or c in ?A..?Z or c in ?0..?9 or c == ?_ or c == ?$,
       do: word_size(rest, size + 1)

  defp word_size(_rest, size), do: size

  defp single_statement(tokens) do
    body = drop_final_semicolon(tokens)

    cond do
      body == [] -> {:error, @empty}
      Enum.any?(body, &semicolon?/1) -> {:error, @several}
      true -> {:ok, body}
    end
  end

  defp drop_final_semicolon(tokens) do
    case List.last(tokens) do
      {:symbol, ";", _, _} -> Enum.drop(tokens, -1)
      _other -> tokens
    end
  end

  defp semicolon?({:symbol, ";", _, _}), do: true
  defp semicolon?(_token), do: false

  defp read_only([{:word, "SELECT", _, _} | _rest]), do: :ok
  defp read_only([{:word, "WITH", _, _} | rest]), do: rest |> skip_word("RECURSIVE") |> ctes()
  defp read_only(_tokens), do: {:error, @not_read_only}

  defp ctes([{type, _, _, _} | rest]) when type in [:word, :literal] do
    with {:ok, rest} <- optional_group(rest),
         [{:word, "AS", _, _} | rest] <- rest,
         rest = rest |> skip_word("NOT") |> skip_word("MATERIALIZED"),
         [{:symbol, "(", _, _} | rest] <- rest,
         {:ok, rest} <- close(rest, 1) do
      after_cte(rest)
    else
      _other -> {:error, @not_read_only}
    end
  end

  defp ctes(_tokens), do: {:error, @not_read_only}

  defp after_cte([{:symbol, ",", _, _} | rest]), do: ctes(rest)
  defp after_cte([{:word, "SELECT", _, _} | _rest]), do: :ok
  defp after_cte(_tokens), do: {:error, @not_read_only}

  defp optional_group([{:symbol, "(", _, _} | rest]), do: close(rest, 1)
  defp optional_group(tokens), do: {:ok, tokens}

  defp close(tokens, 0), do: {:ok, tokens}
  defp close([], _depth), do: :error
  defp close([{:symbol, "(", _, _} | rest], depth), do: close(rest, depth + 1)
  defp close([{:symbol, ")", _, _} | rest], depth), do: close(rest, depth - 1)
  defp close([_token | rest], depth), do: close(rest, depth)

  defp skip_word([{:word, word, _, _} | rest], word), do: rest
  defp skip_word(tokens, _word), do: tokens

  defp slice(sql, body) do
    {_, _, first, _} = hd(body)
    {_, _, _, last} = List.last(body)
    binary_part(sql, first, last - first)
  end
end
