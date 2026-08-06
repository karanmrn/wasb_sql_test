# SExI SQL Interview Revision Q&A

Use this as your interview script. For each query, explain: **what problem it solves, what each CTE does, why the joins/aggregations are needed, and what result you expect**.

## 1. Overall Assignment

### What was the assignment asking you to do?

The assignment asked me to rebuild a small expenses and invoices system in Trino. I created tables for employees, expenses, suppliers, and invoices, then wrote analytical queries to find manager approval cycles, calculate large expense claimants, and generate monthly supplier payment plans.

The flow is:

1. Load employees.
2. Load expenses.
3. Load suppliers and invoices.
4. Detect cyclic manager approvals.
5. Report employees who expensed more than 1000.
6. Build monthly supplier payment plans.

### What is Trino in this assignment?

Trino is a distributed SQL query engine. In this test, it is running inside Docker and using the `memory.default` catalog and schema:

```sql
USE memory.default;
```

`memory` means the tables live in memory inside the container. If the container restarts, the data is gone and the setup scripts need to be rerun.

## 2. `create_employees.sql`

### What does this file do?

It creates the `employee` table and inserts the HR data. The important design point is that `manager_id` points back to `employee.employee_id`, so this is a self-referencing table.

```sql
USE memory.default;

DROP TABLE IF EXISTS employee;

CREATE TABLE employee (
    employee_id TINYINT,
    first_name VARCHAR,
    last_name VARCHAR,
    job_title VARCHAR,
    manager_id TINYINT
);

INSERT INTO employee (
    employee_id,
    first_name,
    last_name,
    job_title,
    manager_id
)
VALUES
    (1, 'Ian', 'James', 'CEO', 4),
    (2, 'Umberto', 'Torrielli', 'CSO', 1),
    (3, 'Alex', 'Jacobson', 'MD EMEA', 2),
    (4, 'Darren', 'Poynton', 'CFO', 2),
    (5, 'Tim', 'Beard', 'MD APAC', 2),
    (6, 'Gemma', 'Dodd', 'COS', 1),
    (7, 'Lisa', 'Platten', 'CHR', 6),
    (8, 'Stefano', 'Camisaca', 'GM Activation', 2),
    (9, 'Andrea', 'Ghibaudi', 'MD NAM', 2);
```

### What should you say about the manager relationship?

`manager_id` is not just a random number. It points to another row in the same `employee` table. For example, Alex has `manager_id = 2`, and employee `2` is Umberto. This lets us self-join the table later to get manager names.

There is also a bad cycle:

```text
1 -> 4 -> 2 -> 1
```

Ian reports to Darren, Darren reports to Umberto, and Umberto reports back to Ian.

## 3. `create_expenses.sql`

### What does this file do?

It creates one expense row per receipt. It stores only the raw facts: employee, unit price, and quantity.

```sql
USE memory.default;

DROP TABLE IF EXISTS expense;

CREATE TABLE expense (
    employee_id TINYINT,
    unit_price DECIMAL(8, 2),
    quantity TINYINT
);

INSERT INTO expense (employee_id, unit_price, quantity)
VALUES
    (3, DECIMAL '13.00', 75),
    (3, DECIMAL '22.00', 18),
    (4, DECIMAL '40.00', 9),
    (9, DECIMAL '300.00', 1),
    (2, DECIMAL '17.50', 4),
    (3, DECIMAL '11.00', 20),
    (3, DECIMAL '6.50', 14);
```

### Why not store `expensed_amount`?

Because it is derived:

```sql
unit_price * quantity
```

In a normalized design, I store raw data and calculate totals in reporting queries. That avoids inconsistency if unit price or quantity changes.

### Why `DECIMAL(8, 2)`?

Money should use `DECIMAL`, not `DOUBLE`, because `DECIMAL` gives exact base-10 arithmetic. `DOUBLE` can introduce floating-point rounding problems.

## 4. `create_invoices.sql`

### What does this file do?

It creates `supplier` and `invoice`. The invoice files had supplier names but no IDs, so I assigned supplier IDs alphabetically.

```sql
USE memory.default;

DROP TABLE IF EXISTS invoice;
DROP TABLE IF EXISTS supplier;

CREATE TABLE supplier (
    supplier_id TINYINT,
    name VARCHAR
);

CREATE TABLE invoice (
    supplier_id TINYINT,
    invoice_ammount DECIMAL(8, 2),
    due_date DATE
);

INSERT INTO supplier (supplier_id, name)
VALUES
    (1, 'Catering Plus'),
    (2, 'Dave''s Discos'),
    (3, 'Entertainment tonight'),
    (4, 'Ice Ice Baby'),
    (5, 'Party Animals');

INSERT INTO invoice (supplier_id, invoice_ammount, due_date)
VALUES
    (1, DECIMAL '1500.00', last_day_of_month(date_add('month', 3, current_date))),
    (2, DECIMAL '500.00', last_day_of_month(date_add('month', 1, current_date))),
    (4, DECIMAL '4000.00', last_day_of_month(date_add('month', 6, current_date))),
    (1, DECIMAL '2000.00', last_day_of_month(date_add('month', 2, current_date))),
    (3, DECIMAL '6000.00', last_day_of_month(date_add('month', 3, current_date))),
    (5, DECIMAL '6000.00', last_day_of_month(date_add('month', 3, current_date)));
```

### Why separate `supplier` and `invoice`?

Because suppliers can have multiple invoices. If I repeated supplier names in every invoice row, it would be duplicated data. Instead, the invoice stores `supplier_id`, and the readable supplier name lives once in `supplier`.

### Why dynamic due dates?

The source says "1 month from now", "2 months from now", etc. I used:

```sql
last_day_of_month(date_add('month', n, current_date))
```

This keeps the SQL aligned with the wording. If run on June 8, 2026, three months from now becomes September 30, 2026.

## 5. `calculate_largest_expensors.sql`

### Full query

```sql
USE memory.default;

WITH employee_expense_totals AS (
    SELECT
        employee_id,
        CAST(SUM(unit_price * quantity) AS DECIMAL(12, 2)) AS total_expensed_amount
    FROM expense
    GROUP BY employee_id
)
SELECT
    employee.employee_id,
    employee.first_name || ' ' || employee.last_name AS employee_name,
    employee.manager_id,
    manager.first_name || ' ' || manager.last_name AS manager_name,
    employee_expense_totals.total_expensed_amount
FROM employee_expense_totals
JOIN employee
    ON employee.employee_id = employee_expense_totals.employee_id
LEFT JOIN employee manager
    ON manager.employee_id = employee.manager_id
WHERE employee_expense_totals.total_expensed_amount > DECIMAL '1000.00'
ORDER BY employee_expense_totals.total_expensed_amount DESC;
```

### Explain it step by step

The CTE calculates one total per employee:

```sql
SUM(unit_price * quantity)
```

This has to be grouped by `employee_id` because the threshold is based on total spend per employee, not individual receipts.

Then I join the totals to `employee`:

```sql
JOIN employee
    ON employee.employee_id = employee_expense_totals.employee_id
```

That gives me the spender's name and their `manager_id`.

Then I self-join `employee` again:

```sql
LEFT JOIN employee manager
    ON manager.employee_id = employee.manager_id
```

This second copy of `employee` represents the manager. It is needed because the manager's name is also stored in the employee table.

### Why join `employee` twice?

Because there are two roles:

```text
employee = person who spent money
manager  = person who manages that employee
```

Both roles come from the same table, so we use a self join.

### Why `LEFT JOIN` for manager?

If a manager row is missing, a `LEFT JOIN` still returns the employee row with `manager_name = NULL`. For reporting, that is often safer than dropping the employee.

### Expected result

Alex is the only employee over 1000:

```text
13.00 * 75 = 975.00
22.00 * 18 = 396.00
11.00 * 20 = 220.00
6.50  * 14 = 91.00
Total        = 1682.00
```

Expected row:

```text
3 | Alex Jacobson | 2 | Umberto Torrielli | 1682.00
```

### Alternative using `HAVING`

```sql
SELECT
    e.employee_id,
    e.first_name || ' ' || e.last_name AS employee_name,
    e.manager_id,
    m.first_name || ' ' || m.last_name AS manager_name,
    CAST(SUM(ex.unit_price * ex.quantity) AS DECIMAL(12, 2)) AS total_expensed_amount
FROM expense ex
JOIN employee e
    ON e.employee_id = ex.employee_id
LEFT JOIN employee m
    ON m.employee_id = e.manager_id
GROUP BY
    e.employee_id,
    e.first_name,
    e.last_name,
    e.manager_id,
    m.first_name,
    m.last_name
HAVING SUM(ex.unit_price * ex.quantity) > DECIMAL '1000.00'
ORDER BY total_expensed_amount DESC;
```

Use this explanation:

```text
WHERE filters rows before aggregation. HAVING filters groups after aggregation.
```

## 6. `find_manager_cycles.sql`

### Full query

```sql
USE memory.default;

WITH RECURSIVE manager_walk (
    start_employee_id,
    current_employee_id,
    manager_id,
    path,
    found_cycle
) AS (
    SELECT
        employee_id AS start_employee_id,
        employee_id AS current_employee_id,
        manager_id,
        ARRAY[employee_id] AS path,
        false AS found_cycle
    FROM employee

    UNION ALL

    SELECT
        manager_walk.start_employee_id,
        manager.employee_id AS current_employee_id,
        manager.manager_id,
        concat(manager_walk.path, ARRAY[manager.employee_id]) AS path,
        contains(manager_walk.path, manager.employee_id) AS found_cycle
    FROM manager_walk
    JOIN employee manager
        ON manager.employee_id = manager_walk.manager_id
    WHERE manager_walk.found_cycle = false
)
SELECT
    start_employee_id AS employee_id,
    array_join(path, ',') AS approval_cycle
FROM manager_walk
WHERE found_cycle = true
  AND current_employee_id = start_employee_id
ORDER BY employee_id;
```

### What problem does this solve?

It detects employees involved in approval loops. A loop means that if you keep following manager relationships, you eventually return to an employee already in the chain.

The bad loop is:

```text
1 -> 4 -> 2 -> 1
```

### Why recursive CTE?

The employee table is a hierarchy or graph:

```text
employee -> manager -> manager's manager -> ...
```

A normal join only goes one level. A recursive CTE lets the query keep walking until it finds a cycle.

### What each CTE column means

```text
start_employee_id  = employee where the walk began
current_employee_id = employee we are currently on
manager_id = where to walk next
path = visited employees so far
found_cycle = whether the next step revisited someone
```

### Base case

```sql
SELECT
    employee_id,
    employee_id,
    manager_id,
    ARRAY[employee_id],
    false
FROM employee
```

This starts one path for every employee. For Ian:

```text
start = 1
current = 1
manager_id = 4
path = [1]
found_cycle = false
```

### Recursive step

```sql
JOIN employee manager
    ON manager.employee_id = manager_walk.manager_id
```

This means:

```text
Take the current row's manager_id and find that manager's employee row.
```

For Ian:

```text
[1] -> manager_id 4 -> employee 4
[1,4] -> manager_id 2 -> employee 2
[1,4,2] -> manager_id 1 -> employee 1
```

### Why append to `path`?

```sql
concat(manager_walk.path, ARRAY[manager.employee_id])
```

This records the route taken so far. Without a path, we cannot show the loop and we cannot safely detect revisits.

### What does `contains` do?

```sql
contains(manager_walk.path, manager.employee_id)
```

It checks whether the next employee is already in the path. If yes, a cycle has been found.

### Why filter final results with `current_employee_id = start_employee_id`?

This query only reports employees who are themselves inside a loop. Alex eventually reaches the loop:

```text
3 -> 2 -> 1 -> 4 -> 2
```

But Alex does not return to `3`, so Alex is not part of the cycle. The actual cycle members are `1`, `2`, and `4`.

### Expected result

```text
1 | 1,4,2,1
2 | 2,1,4,2
4 | 4,2,1,4
```

### Interview answer

Say:

```text
I modelled the manager relationship as a graph. I used a recursive CTE to start from every employee and repeatedly join to that employee's manager. I kept an array path of visited employee IDs. When the next manager already exists in the path, that means a cycle exists. Finally, I only return rows where the cycle comes back to the starting employee, so I report employees who are actually in the loop rather than employees who merely reach the loop.
```

## 7. `generate_supplier_payment_plans.sql`

### Full query

```sql
USE memory.default;

WITH invoice_schedule AS (
    SELECT
        supplier_id,
        invoice_ammount,
        due_date,
        GREATEST(
            1,
            date_diff(
                'month',
                date_trunc('month', current_date),
                date_trunc('month', due_date)
            )
        ) AS months_to_pay
    FROM invoice
),
invoice_payment_months AS (
    SELECT
        invoice_schedule.supplier_id,
        invoice_schedule.invoice_ammount,
        invoice_schedule.months_to_pay,
        month_offset,
        last_day_of_month(date_add('month', month_offset, current_date)) AS payment_date
    FROM invoice_schedule
    CROSS JOIN UNNEST(sequence(0, months_to_pay - 1)) AS payment_months(month_offset)
),
invoice_payments AS (
    SELECT
        supplier_id,
        payment_date,
        CASE
            WHEN month_offset < months_to_pay - 1 THEN
                CAST(round(invoice_ammount / months_to_pay, 2) AS DECIMAL(12, 2))
            ELSE
                CAST(
                    invoice_ammount
                    - (round(invoice_ammount / months_to_pay, 2) * (months_to_pay - 1))
                    AS DECIMAL(12, 2)
                )
        END AS payment_amount
    FROM invoice_payment_months
),
monthly_supplier_payments AS (
    SELECT
        supplier_id,
        payment_date,
        CAST(SUM(payment_amount) AS DECIMAL(12, 2)) AS payment_amount
    FROM invoice_payments
    GROUP BY supplier_id, payment_date
),
supplier_totals AS (
    SELECT
        supplier_id,
        CAST(SUM(invoice_ammount) AS DECIMAL(12, 2)) AS total_invoice_amount
    FROM invoice
    GROUP BY supplier_id
)
SELECT
    monthly_supplier_payments.supplier_id,
    supplier.name AS supplier_name,
    monthly_supplier_payments.payment_amount,
    CAST(
        supplier_totals.total_invoice_amount
        - SUM(monthly_supplier_payments.payment_amount) OVER (
            PARTITION BY monthly_supplier_payments.supplier_id
            ORDER BY monthly_supplier_payments.payment_date
            ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
        )
        AS DECIMAL(12, 2)
    ) AS balance_outstanding,
    monthly_supplier_payments.payment_date
FROM monthly_supplier_payments
JOIN supplier
    ON supplier.supplier_id = monthly_supplier_payments.supplier_id
JOIN supplier_totals
    ON supplier_totals.supplier_id = monthly_supplier_payments.supplier_id
ORDER BY
    monthly_supplier_payments.supplier_id,
    monthly_supplier_payments.payment_date;
```

### What problem does this solve?

It creates a payment schedule. Each invoice is split into monthly payments before its due date. If a supplier has multiple invoices, the supplier receives one combined payment per month.

### `invoice_schedule`

This calculates how many months are available to pay each invoice:

```sql
date_diff(
    'month',
    date_trunc('month', current_date),
    date_trunc('month', due_date)
)
```

If today is June 2026 and due date is September 2026, the invoice gets three payments:

```text
June, July, August
```

`GREATEST(1, ...)` prevents zero-month schedules.

### `invoice_payment_months`

This generates one row per invoice per payment month:

```sql
CROSS JOIN UNNEST(sequence(0, months_to_pay - 1))
```

For `months_to_pay = 3`, this creates:

```text
0, 1, 2
```

Then each offset becomes a payment date:

```sql
last_day_of_month(date_add('month', month_offset, current_date))
```

### Why `UNNEST`, not `reduce`?

`UNNEST` turns an array into rows. The report needs rows.

`reduce` collapses an array into one value. That is useful for totals, but not for a monthly schedule.

Say:

```text
I need one row per payment month, so UNNEST is the right tool. reduce would give me a single accumulated result, not a schedule.
```

### `invoice_payments`

This calculates each monthly payment.

For normal months:

```sql
round(invoice_ammount / months_to_pay, 2)
```

For the final month, it adjusts the amount:

```sql
invoice_ammount - rounded_payment * previous_month_count
```

This ensures the final balance reaches exactly zero even if the amount does not divide cleanly.

Example:

```text
4000 / 6 = 666.666...
```

The final payment is adjusted so all six payments add to exactly 4000.

### `monthly_supplier_payments`

This combines multiple invoices for the same supplier in the same month:

```sql
GROUP BY supplier_id, payment_date
```

Example for Catering Plus:

```text
2000 due in 2 months -> 1000 + 1000
1500 due in 3 months -> 500 + 500 + 500
Combined payments -> 1500, 1500, 500
```

### `supplier_totals`

This calculates the total amount owed to each supplier:

```sql
SUM(invoice_ammount)
```

### Final SELECT and window function

The key line is:

```sql
SUM(monthly_supplier_payments.payment_amount) OVER (
    PARTITION BY monthly_supplier_payments.supplier_id
    ORDER BY monthly_supplier_payments.payment_date
)
```

This gives the running total paid so far per supplier.

Then:

```text
balance_outstanding = total_invoice_amount - running_paid_so_far
```

### Why window function instead of `GROUP BY`?

`GROUP BY` would collapse rows. A window function keeps every monthly payment row and adds a running balance beside it.

### Expected Catering Plus result

```text
Supplier 1, Catering Plus:
payment 1500.00 -> balance 2000.00
payment 1500.00 -> balance 500.00
payment 500.00  -> balance 0.00
```

### Interview answer

Say:

```text
The query is a pipeline. First I calculate how many payment months each invoice has. Then I use sequence and UNNEST to generate one row per month. Then I calculate the monthly payment for each invoice. After that, I group by supplier and payment date so each supplier receives only one payment per month. Finally, I use a window SUM to calculate how much has been paid so far and subtract that from the supplier total to get the outstanding balance.
```

## 8. Trino Lambda Questions

### What is a lambda in Trino?

A lambda is a small function passed into another function:

```sql
x -> x * 10
```

Example:

```sql
SELECT transform(ARRAY[1, 2, 3], x -> x * 10);
```

Result:

```text
[10, 20, 30]
```

### Important lambda functions

```text
transform    -> changes every array element
filter       -> keeps elements where condition is true
reduce       -> collapses array into one value
any_match    -> true if at least one element matches
all_match    -> true if every element matches
none_match   -> true if no elements match
zip_with     -> combines two arrays position by position
```

### Can `reduce` replace `CROSS JOIN UNNEST`?

No, not for the payment plan.

```text
reduce = many array elements -> one value
UNNEST = one array -> many rows
```

The payment plan requires one row per payment month, so `UNNEST` is necessary.

## 9. Best Final Summary

If they ask you to summarize the whole solution, say:

```text
I first loaded the raw source data into normalized tables: employees, expenses, suppliers, and invoices. Then I wrote reporting queries on top. The largest expensers query uses aggregation and a self join to get manager names. The manager cycle query uses a recursive CTE and an array path to walk the employee-manager graph safely. The payment plan query uses date functions, sequence plus UNNEST to generate monthly rows, grouping to combine supplier payments, and a window SUM to calculate running outstanding balances.
```

