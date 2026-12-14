import duckdb

con = duckdb.connect("database/ecommerce.duckdb")

con.execute("CALL start_ui();")

input("Press Enter to close DuckDB...")

con.close()