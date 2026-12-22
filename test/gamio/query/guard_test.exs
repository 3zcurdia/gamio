defmodule Gamio.Query.GuardTest do
  use ExUnit.Case, async: true

  alias Gamio.Query.Guard

  @not_read_only "The SQL statement is not read-only; only SELECT and WITH queries are allowed."

  test "accepts SELECT and WITH queries and returns the SQL without a trailing semicolon" do
    assert Guard.check("SELECT 1") == {:ok, "SELECT 1"}
    assert Guard.check("  select ? as x  ") == {:ok, "select ? as x"}
    assert Guard.check("SELECT ';' AS x") == {:ok, "SELECT ';' AS x"}
    assert Guard.check("-- lead\nSELECT 1") == {:ok, "SELECT 1"}
    assert Guard.check("/* c */ SELECT 1;") == {:ok, "SELECT 1"}

    assert Guard.check("WITH x AS (SELECT 1) SELECT * FROM x") ==
             {:ok, "WITH x AS (SELECT 1) SELECT * FROM x"}

    assert Guard.check("WITH RECURSIVE x(n) AS (SELECT 1) SELECT * FROM x") ==
             {:ok, "WITH RECURSIVE x(n) AS (SELECT 1) SELECT * FROM x"}

    assert Guard.check(~s{WITH x AS MATERIALIZED (SELECT 1), y AS (SELECT 2) SELECT * FROM y}) ==
             {:ok, "WITH x AS MATERIALIZED (SELECT 1), y AS (SELECT 2) SELECT * FROM y"}
  end

  test "keeps numbers, operators and placeholders at the end of the SQL" do
    assert Guard.check("SELECT * FROM units WHERE loc > 10;") ==
             {:ok, "SELECT * FROM units WHERE loc > 10"}

    assert Guard.check("SELECT name FROM units WHERE name = ?") ==
             {:ok, "SELECT name FROM units WHERE name = ?"}

    assert Guard.check("SELECT 1 -- ; DROP TABLE units") == {:ok, "SELECT 1"}
    assert Guard.check("/* DELETE */ SELECT 2 /* tail */") == {:ok, "SELECT 2"}
  end

  test "rejects statements that are not read-only naming read-only in the message" do
    for sql <- [
          "DELETE FROM units",
          "UPDATE units SET loc = 0",
          "INSERT INTO units (name) VALUES ('x')",
          "PRAGMA table_info(units)",
          "ATTACH DATABASE 'x.db' AS x",
          "WITH x AS (SELECT 1) DELETE FROM units",
          "WITH x AS (SELECT 1) INSERT INTO units SELECT * FROM x"
        ] do
      assert Guard.check(sql) == {:error, @not_read_only}
    end
  end

  test "rejects unterminated quotes and comments as not read-only" do
    for sql <- ["SELECT 'x", ~s{SELECT "x}, "SELECT [x", "SELECT 1 /* open"] do
      assert Guard.check(sql) == {:error, @not_read_only}
    end
  end

  test "rejects more than one statement" do
    for sql <- [
          "SELECT 1; SELECT 2",
          "SELECT 1; DROP TABLE units",
          "SELECT 1;;",
          "WITH x AS (SELECT 1) SELECT 1; DELETE FROM units"
        ] do
      assert Guard.check(sql) == {:error, "Only one SQL statement is allowed."}
    end
  end

  test "rejects empty and comment-only SQL" do
    for sql <- ["", "   ", "-- just a comment", ";"] do
      assert Guard.check(sql) == {:error, "The SQL statement is empty."}
    end
  end
end
