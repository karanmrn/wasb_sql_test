# Trino Interview Notes

These notes are written so you can explain the assignment flow to reviewers without just reading SQL line by line.

## High-level flow

The assignment rebuilds a small expenses and invoices system in stages:

1. `create_employees.sql` creates the HR table from `hr/employee_index.csv`.
2. `create_expenses.sql` creates expense rows from receipt files and maps employee names to `employee_id`.
3. `create_invoices.sql` creates suppliers and invoices from invoice files.
4. `find_manager_cycles.sql` checks whether the manager approval graph contains loops.
5. `calculate_largest_expensors.sql` aggregates employee spending and joins managers back in.
6. `generate_supplier_payment_plans.sql` expands invoices into monthly payments and calculates running balances.

The first three files are data-loading tasks. The last three are analytical SQL tasks.

## What Trino is

Trino is a distributed SQL query engine. It is not mainly a storage database. It usually queries data that lives in other systems, such as Hive, Iceberg, S3, PostgreSQL, MySQL, Kafka, or object storage.

In this assignment, Trino uses the `memory` connector. That means tables live in memory inside the Trino container and disappear when the container restarts.

The README tells you to run:

```sql
USE memory.default;
```

That selects:

- `memory`: the catalog, meaning the connector.
- `default`: the schema inside that catalog.

After that, unqualified table names like `employee` mean `memory.default.employee`.

## Why the table types were chosen

The assignment asks for `TINYINT` for IDs because there are only a few employees and suppliers. `TINYINT` is enough for small integer values.

Money-like fields use `DECIMAL(8, 2)` instead of `DOUBLE`. This is important because `DOUBLE` is approximate floating point, while `DECIMAL` keeps exact base-10 values. For expenses and invoices, exact cents matter.

Dates use `DATE`, not `VARCHAR`, because date functions like `date_add`, `date_diff`, `date_trunc`, and `last_day_of_month` need true date values.

## File-by-file explanation

### `create_employees.sql`

This file creates `employee` and inserts the CSV rows manually.

The important relationship is `employee.manager_id -> employee.employee_id`. That is a self-reference inside the same table. Later queries use this relationship to find each employee's manager and to detect approval cycles.

Interesting point to mention: the data intentionally contains a manager cycle:

```text
1 -> 4 -> 2 -> 1
```

That means Ian reports to Darren, Darren reports to Umberto, and Umberto reports back to Ian.

### `create_expenses.sql`

This file creates one row per receipt. Each expense row has:

- `employee_id`
- `unit_price`
- `quantity`

The total for a row is not stored. It is calculated later as:

```sql
unit_price * quantity
```

This is a normal database design choice. Store the raw facts, then calculate totals in reporting queries.

### `create_invoices.sql`

This file creates two tables:

- `supplier`: supplier ID and name.
- `invoice`: supplier ID, amount, and due date.

The invoice files only contain supplier names, so the solution assigns IDs alphabetically:

| supplier_id | supplier_name |
|---:|---|
| 1 | Catering Plus |
| 2 | Dave's Discos |
| 3 | Entertainment tonight |
| 4 | Ice Ice Baby |
| 5 | Party Animals |

The invoice table uses `invoice_ammount` because the README spells it that way. In production code, you would normally fix the spelling to `invoice_amount`, but for an assignment it is safer to match the spec.

Due dates are calculated dynamically:

```sql
last_day_of_month(date_add('month', 3, current_date))
```

That means "three months from the run date, then move to the last day of that month."

### `find_manager_cycles.sql`

This is a graph traversal problem expressed in SQL.

The query uses a recursive common table expression:

```sql
WITH RECURSIVE manager_walk (...) AS (...)
```

The base part starts with every employee. The recursive part repeatedly joins from the current employee to their manager.

The query keeps an array called `path`, such as:

```text
[1]
[1, 4]
[1, 4, 2]
[1, 4, 2, 1]
```

When the next employee is already in the path, the query has found a cycle. The final filter returns only employees who are part of the cycle.

Expected answer:

| employee_id | approval_cycle |
|---:|---|
| 1 | 1,4,2,1 |
| 2 | 2,1,4,2 |
| 4 | 4,2,1,4 |

Good interview explanation: this is similar to keeping a "visited nodes" set in application code, but the visited nodes are stored in a SQL array.

### `calculate_largest_expensors.sql`

This query has three steps:

1. Aggregate expenses by employee.
2. Join the totals to the employee table.
3. Self-join the employee table again to get manager names.

The self-join is the key pattern:

```sql
LEFT JOIN employee manager
    ON manager.employee_id = employee.manager_id
```

The same table appears twice with different aliases:

- `employee` means the person who submitted the expenses.
- `manager` means the person who approves them.

Expected answer:

| employee_id | employee_name | manager_id | manager_name | total_expensed_amount |
|---:|---|---:|---|---:|
| 3 | Alex Jacobson | 2 | Umberto Torrielli | 1682.00 |

### `generate_supplier_payment_plans.sql`

This query expands each invoice into monthly payment rows.

For example, a `6000.00` invoice due in three months becomes:

```text
2000.00 this month
2000.00 next month
2000.00 the month after
```

The query uses:

```sql
CROSS JOIN UNNEST(sequence(0, months_to_pay - 1))
```

`sequence` creates an array of month offsets, and `UNNEST` turns that array into rows.

For a three-month invoice, the offsets are:

```text
0, 1, 2
```

Those become payment dates:

```sql
last_day_of_month(date_add('month', month_offset, current_date))
```

The final balance uses a window function:

```sql
SUM(payment_amount) OVER (
    PARTITION BY supplier_id
    ORDER BY payment_date
)
```

That calculates a running total of payments per supplier. The outstanding balance is:

```text
total invoice amount - running payments so far
```

Good interview explanation: the hard part is converting invoice-level data into schedule-level data. Once each monthly payment exists as a row, grouping and running balances are straightforward.

## Trino concepts worth mentioning

### Catalogs and schemas

Trino queries data through catalogs. A catalog is backed by a connector. In this assignment, the catalog is `memory`.

Fully qualified names have three parts:

```text
catalog.schema.table
```

Example:

```sql
memory.default.employee
```

### Connectors

Trino can query many storage systems through connectors. The same SQL engine can read from different systems, which is why Trino is often used for analytics across data lakes and operational databases.

### Trino is not Snowflake

Snowflake is a cloud data warehouse with its own storage and compute model. Trino is mainly a query engine that can sit on top of many data sources.

For this assignment, the SQL looks similar, but there are differences:

- Trino uses `last_day_of_month(...)`; Snowflake uses `LAST_DAY(...)`.
- Trino uses `date_add('month', 3, current_date)`; Snowflake uses `DATEADD(month, 3, CURRENT_DATE())`.
- Trino has array functions like `ARRAY[...]`, `contains`, `sequence`, and `UNNEST`.
- Snowflake often uses recursive CTEs or generator functions instead of Trino's `sequence` plus `UNNEST`.

### Recursive CTEs

Recursive CTEs are useful when each row points to another row and you need to follow that chain.

Common examples:

- Employee-manager hierarchies.
- Folder trees.
- Bill-of-materials explosions.
- Graph-like parent-child relationships.

In this assignment, recursion follows:

```text
employee -> manager -> manager's manager -> ...
```

### Window functions

Window functions calculate values across related rows while still returning individual rows.

In the payment plan query, the running sum is a window function. It does not collapse rows like `GROUP BY`; it adds a calculated balance to each payment row.

### `DECIMAL` for money

Use `DECIMAL` for currency-like values because it is exact. Avoid `DOUBLE` for money because binary floating-point arithmetic can produce rounding surprises.

### Generated rows

The payment plan needs rows that do not exist in the source data. Trino can generate those rows with:

```sql
sequence(0, n)
```

and then flatten them with:

```sql
UNNEST(...)
```

That pattern is useful for building date schedules, filling gaps, and expanding ranges.

## Questions reviewers may ask

### Why not store `total_expensed_amount` in the table?

Because it is derived from raw data. If unit price or quantity changes, a stored total can become inconsistent. Calculating it in the query keeps the report based on source facts.

### Why use a left join for manager name?

A `LEFT JOIN` keeps the employee row even if the manager row is missing. For this dataset, all managers exist, but a left join is more defensive for reporting.

### Why does the cycle query store a path?

Without a path, recursive traversal can loop forever. The path acts like a visited list and lets the query stop when it sees the same employee again.

### Why does the payment query adjust the final payment?

Some invoices do not divide evenly into cents. For example:

```text
4000.00 / 6 = 666.666...
```

The query rounds regular payments to two decimal places and adjusts the last payment so the supplier is paid exactly the invoice amount.

### What would you improve in production?

In production, I would:

- Use correctly spelled column names like `invoice_amount`.
- Add primary keys and foreign keys if the storage system supports them.
- Load files through staging or external tables instead of manual `INSERT` statements.
- Add tests for expected totals, cycle detection, and payment balances.
- Store invoice issue dates explicitly instead of relying only on `CURRENT_DATE`.
