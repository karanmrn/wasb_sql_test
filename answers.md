# SExI SQL Assignment Answers

This document walks through every README question, explains the answer, and gives both Trino SQL and a close Snowflake equivalent.

The Trino examples assume you have already selected the in-memory schema:

```sql
USE memory.default;
```

The README has a couple of spelling mistakes in column names. It says `exployee_id`, but the intended column is `employee_id`. It also asks for `invoice_ammount`; the SQL below keeps that spelling because the README explicitly names the column that way.

## 1. Create the `EMPLOYEE` table

The CSV file `hr/employee_index.csv` contains one row per employee. The important part is that `employee_id` and `manager_id` should be small integer values. In Trino, `TINYINT` is the direct type. In Snowflake, `NUMBER(3,0)` is the closest explicit equivalent.

The manager relationship is:

| employee_id | employee_name | manager_id |
|---:|---|---:|
| 1 | Ian James | 4 |
| 2 | Umberto Torrielli | 1 |
| 3 | Alex Jacobson | 2 |
| 4 | Darren Poynton | 2 |
| 5 | Tim Beard | 2 |
| 6 | Gemma Dodd | 1 |
| 7 | Lisa Platten | 6 |
| 8 | Stefano Camisaca | 2 |
| 9 | Andrea Ghibaudi | 2 |

### Trino

```sql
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

### Snowflake

```sql
DROP TABLE IF EXISTS employee;

CREATE TABLE employee (
    employee_id NUMBER(3, 0),
    first_name VARCHAR,
    last_name VARCHAR,
    job_title VARCHAR,
    manager_id NUMBER(3, 0)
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

## 2. Create the `EXPENSE` table

Each receipt gives an employee name, unit price, and quantity. The table only stores `employee_id`, so each name must be mapped back to the `EMPLOYEE` table.

The raw receipts become:

| employee | employee_id | unit_price | quantity | amount |
|---|---:|---:|---:|---:|
| Alex Jacobson | 3 | 13.00 | 75 | 975.00 |
| Alex Jacobson | 3 | 22.00 | 18 | 396.00 |
| Darren Poynton | 4 | 40.00 | 9 | 360.00 |
| Andrea Ghibaudi | 9 | 300.00 | 1 | 300.00 |
| Umberto Torrielli | 2 | 17.50 | 4 | 70.00 |
| Alex Jacobson | 3 | 11.00 | 20 | 220.00 |
| Alex Jacobson | 3 | 6.50 | 14 | 91.00 |

### Trino

```sql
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

### Snowflake

```sql
DROP TABLE IF EXISTS expense;

CREATE TABLE expense (
    employee_id NUMBER(3, 0),
    unit_price NUMBER(8, 2),
    quantity NUMBER(3, 0)
);

INSERT INTO expense (employee_id, unit_price, quantity)
VALUES
    (3, 13.00, 75),
    (3, 22.00, 18),
    (4, 40.00, 9),
    (9, 300.00, 1),
    (2, 17.50, 4),
    (3, 11.00, 20),
    (3, 6.50, 14);
```

## 3. Create `SUPPLIER` and `INVOICE`

The invoice files contain supplier names, not IDs. The README says to assign IDs sorted alphabetically.

That gives:

| supplier_id | supplier_name |
|---:|---|
| 1 | Catering Plus |
| 2 | Dave's Discos |
| 3 | Entertainment tonight |
| 4 | Ice Ice Baby |
| 5 | Party Animals |

The invoice due dates should be the final day of the month. The SQL below uses `CURRENT_DATE`, so it stays correct whenever you run it. For example, "3 months from now" becomes the last day of the month three months after the current month.

### Trino

```sql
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

### Snowflake

```sql
DROP TABLE IF EXISTS invoice;
DROP TABLE IF EXISTS supplier;

CREATE TABLE supplier (
    supplier_id NUMBER(3, 0),
    name VARCHAR
);

CREATE TABLE invoice (
    supplier_id NUMBER(3, 0),
    invoice_ammount NUMBER(8, 2),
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
    (1, 1500.00, LAST_DAY(DATEADD(month, 3, CURRENT_DATE()))),
    (2, 500.00, LAST_DAY(DATEADD(month, 1, CURRENT_DATE()))),
    (4, 4000.00, LAST_DAY(DATEADD(month, 6, CURRENT_DATE()))),
    (1, 2000.00, LAST_DAY(DATEADD(month, 2, CURRENT_DATE()))),
    (3, 6000.00, LAST_DAY(DATEADD(month, 3, CURRENT_DATE()))),
    (5, 6000.00, LAST_DAY(DATEADD(month, 3, CURRENT_DATE())));
```

## 4. Find manager approval cycles

A cycle happens when following `employee.manager_id` eventually returns to an employee already seen in the chain.

From the employee data:

```text
Ian James          employee 1 -> manager 4
Darren Poynton    employee 4 -> manager 2
Umberto Torrielli employee 2 -> manager 1
```

So there is a cycle:

```text
1 -> 4 -> 2 -> 1
```

The query below starts from each employee and recursively follows their manager chain. It keeps a path array. When the next employee is already in the path, that path contains a cycle.

### Expected result

| employee_id | approval_cycle |
|---:|---|
| 1 | 1,4,2,1 |
| 2 | 2,1,4,2 |
| 4 | 4,2,1,4 |

### Trino

```sql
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

### Snowflake

Snowflake does not use Trino-style arrays here, so the equivalent keeps the path as a comma-delimited string with leading and trailing commas. That makes cycle checks safer because `,1,` will not accidentally match `,11,`.

```sql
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
        ',' || employee_id || ',' AS path,
        FALSE AS found_cycle
    FROM employee

    UNION ALL

    SELECT
        manager_walk.start_employee_id,
        manager.employee_id AS current_employee_id,
        manager.manager_id,
        manager_walk.path || manager.employee_id || ',' AS path,
        POSITION(',' || manager.employee_id || ',' IN manager_walk.path) > 0 AS found_cycle
    FROM manager_walk
    JOIN employee manager
        ON manager.employee_id = manager_walk.manager_id
    WHERE manager_walk.found_cycle = FALSE
)
SELECT
    start_employee_id AS employee_id,
    TRIM(path, ',') AS approval_cycle
FROM manager_walk
WHERE found_cycle = TRUE
  AND current_employee_id = start_employee_id
ORDER BY employee_id;
```

## 5. Calculate the largest expensers

The expense amount is:

```text
unit_price * quantity
```

Alex Jacobson has four expenses:

```text
13.00 * 75 = 975.00
22.00 * 18 = 396.00
11.00 * 20 = 220.00
6.50  * 14 = 91.00
Total        = 1682.00
```

Nobody else is over 1000, so Alex is the only result.

### Expected result

| employee_id | employee_name | manager_id | manager_name | total_expensed_amount |
|---:|---|---:|---|---:|
| 3 | Alex Jacobson | 2 | Umberto Torrielli | 1682.00 |

### Trino

```sql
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

### Snowflake

```sql
WITH employee_expense_totals AS (
    SELECT
        employee_id,
        CAST(SUM(unit_price * quantity) AS NUMBER(12, 2)) AS total_expensed_amount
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
WHERE employee_expense_totals.total_expensed_amount > 1000.00
ORDER BY employee_expense_totals.total_expensed_amount DESC;
```

## 6. Generate supplier payment plans

The payment plan question is the most complex one.

The key interpretation is:

1. Payments start at the end of the current month.
2. An invoice due `N` months from now gets `N` monthly payments.
3. A supplier with multiple invoices receives one combined payment per month.
4. `balance_outstanding` is the supplier's remaining total after that month's payment.

For Catering Plus, there are two invoices:

```text
2000.00 due in 2 months -> 1000.00 + 1000.00
1500.00 due in 3 months -> 500.00 + 500.00 + 500.00
```

Combined by month:

| supplier_id | supplier_name | payment_amount | balance_outstanding |
|---:|---|---:|---:|
| 1 | Catering Plus | 1500.00 | 2000.00 |
| 1 | Catering Plus | 1500.00 | 500.00 |
| 1 | Catering Plus | 500.00 | 0.00 |

The Ice Ice Baby invoice is `4000.00` over 6 months, which does not divide cleanly into cents. The SQL below rounds the normal monthly payment to 2 decimal places and adjusts the final payment so the invoice ends at exactly zero.

The payment amounts should be:

| supplier_id | supplier_name | monthly payment pattern |
|---:|---|---|
| 1 | Catering Plus | 1500.00, 1500.00, 500.00 |
| 2 | Dave's Discos | 500.00 |
| 3 | Entertainment tonight | 2000.00, 2000.00, 2000.00 |
| 4 | Ice Ice Baby | 666.67, 666.67, 666.67, 666.67, 666.67, 666.65 |
| 5 | Party Animals | 2000.00, 2000.00, 2000.00 |

### Trino

```sql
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

### Snowflake

```sql
WITH RECURSIVE invoice_schedule AS (
    SELECT
        supplier_id,
        invoice_ammount,
        due_date,
        GREATEST(
            1,
            DATEDIFF(
                month,
                DATE_TRUNC(month, CURRENT_DATE()),
                DATE_TRUNC(month, due_date)
            )
        ) AS months_to_pay
    FROM invoice
),
invoice_payment_months AS (
    SELECT
        supplier_id,
        invoice_ammount,
        months_to_pay,
        0 AS month_offset,
        LAST_DAY(CURRENT_DATE()) AS payment_date
    FROM invoice_schedule

    UNION ALL

    SELECT
        supplier_id,
        invoice_ammount,
        months_to_pay,
        month_offset + 1 AS month_offset,
        LAST_DAY(DATEADD(month, month_offset + 1, CURRENT_DATE())) AS payment_date
    FROM invoice_payment_months
    WHERE month_offset + 1 < months_to_pay
),
invoice_payments AS (
    SELECT
        supplier_id,
        payment_date,
        CASE
            WHEN month_offset < months_to_pay - 1 THEN
                CAST(ROUND(invoice_ammount / months_to_pay, 2) AS NUMBER(12, 2))
            ELSE
                CAST(
                    invoice_ammount
                    - (ROUND(invoice_ammount / months_to_pay, 2) * (months_to_pay - 1))
                    AS NUMBER(12, 2)
                )
        END AS payment_amount
    FROM invoice_payment_months
),
monthly_supplier_payments AS (
    SELECT
        supplier_id,
        payment_date,
        CAST(SUM(payment_amount) AS NUMBER(12, 2)) AS payment_amount
    FROM invoice_payments
    GROUP BY supplier_id, payment_date
),
supplier_totals AS (
    SELECT
        supplier_id,
        CAST(SUM(invoice_ammount) AS NUMBER(12, 2)) AS total_invoice_amount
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
        AS NUMBER(12, 2)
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

## Final notes

The assignment can be understood as three layers:

1. Load source files into simple relational tables.
2. Use joins and aggregation to answer direct business questions.
3. Use recursive or generated rows for graph traversal and payment scheduling.

The most important SQL concepts involved are:

- `CREATE TABLE` and `INSERT` for loading the source data.
- `JOIN` for connecting expenses to employees and invoices to suppliers.
- `GROUP BY` with `SUM` for totals.
- Recursive CTEs for manager chains.
- Window functions for running balances.
- Date functions for last-day-of-month payment schedules.
