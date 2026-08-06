# Trino Lambda Functions Notes

These notes explain Trino lambda functions using the SExI assignment as context.

## Can `reduce` replace `CROSS JOIN UNNEST`?

Short answer: **not for the supplier payment plan output**.

`CROSS JOIN UNNEST` is used when you need to turn an array into multiple rows.

In the payment plan query, this part:

```sql
CROSS JOIN UNNEST(sequence(0, payment_month_count - 1)) AS payment_month(month_number)
```

turns one invoice row into several monthly payment rows.

Example:

```text
invoice: 6000.00 due in 3 months
sequence: [0, 1, 2]
output rows:
  month 0 -> payment 2000.00
  month 1 -> payment 2000.00
  month 2 -> payment 2000.00
```

`reduce` does something different. It takes an array and collapses it into a **single value**.

For example:

```sql
SELECT reduce(
    ARRAY[100, 200, 300],
    0,
    (state, x) -> state + x,
    state -> state
) AS total;
```

Result:

```text
600
```

So:

| function | best for | output shape |
|---|---|---|
| `CROSS JOIN UNNEST` | turning array elements into rows | many rows |
| `reduce` | collapsing array elements into one result | one value |

For the assignment, the final answer needs one row per supplier per payment month, so `UNNEST` is the right tool.

## Where `reduce` could help

You could use `reduce` if you wanted to calculate a total from an array.

Example:

```sql
SELECT reduce(
    ARRAY[150000, 150000, 50000],
    0,
    (running_total, payment) -> running_total + payment,
    running_total -> running_total
) AS total_payment_cents;
```

Result:

```text
350000
```

But this would only give the final total. It would not give this required schedule:

| payment_date | payment_amount | balance_outstanding |
|---|---:|---:|
| month 1 | 1500.00 | 2000.00 |
| month 2 | 1500.00 | 500.00 |
| month 3 | 500.00 | 0.00 |

To show a schedule, rows matter. That is why `UNNEST` is needed.

## Lambda syntax in Trino

Trino lambdas use `->`.

Single argument:

```sql
x -> x + 1
```

Multiple arguments:

```sql
(x, y) -> x + y
```

Lambda with conditional logic:

```sql
x -> IF(x > 0, x, 0)
```

Lambda with casting:

```sql
x -> CAST(x AS VARCHAR)
```

In plain English, a lambda is a small function passed into another SQL function.

## Important Trino lambda functions

### 1. `transform`

Use `transform` when you want to change every element of an array.

```sql
SELECT transform(ARRAY[1, 2, 3], x -> x * 10) AS multiplied;
```

Result:

```text
[10, 20, 30]
```

Assignment example:

```sql
array_join(transform(path, x -> CAST(x AS VARCHAR)), ',')
```

In the manager cycle query, `path` is an array of employee IDs:

```text
[1, 4, 2, 1]
```

`transform` converts each number into a string:

```text
['1', '4', '2', '1']
```

Then `array_join` turns it into:

```text
1,4,2,1
```

Interview explanation:

```text
I used transform to apply the same conversion to every element in the path array.
```

### 2. `filter`

Use `filter` when you want to keep only array elements that match a condition.

```sql
SELECT filter(ARRAY[1, 2, 3, 4, 5], x -> x > 2) AS values_over_two;
```

Result:

```text
[3, 4, 5]
```

Assignment-style example:

```sql
SELECT filter(ARRAY[1, 4, 2, 1], x -> x <> 1) AS path_without_ones;
```

Result:

```text
[4, 2]
```

Interview explanation:

```text
filter keeps elements where the lambda returns true.
```

### 3. `reduce`

Use `reduce` when you want to collapse an array into one value.

The structure is:

```sql
reduce(array, initial_state, input_function, output_function)
```

Example:

```sql
SELECT reduce(
    ARRAY[1, 2, 3, 4],
    0,
    (state, x) -> state + x,
    state -> state
) AS total;
```

Result:

```text
10
```

How to explain the four arguments:

| argument | meaning |
|---|---|
| `ARRAY[1, 2, 3, 4]` | input array |
| `0` | starting value |
| `(state, x) -> state + x` | how to update the state for each element |
| `state -> state` | how to return the final state |

Assignment-style example:

```sql
SELECT reduce(
    ARRAY[150000, 150000, 50000],
    0,
    (total, payment) -> total + payment,
    total -> CAST(total AS DECIMAL(12, 2)) / 100.00
) AS total_payment_amount;
```

Result:

```text
3500.00
```

Interview explanation:

```text
reduce is like a loop with an accumulator. It walks through the array and carries forward a state.
```

### 4. `any_match`

Use `any_match` when you want to know whether at least one array element satisfies a condition.

```sql
SELECT any_match(ARRAY[1, 4, 2], x -> x = 4) AS has_employee_4;
```

Result:

```text
true
```

Assignment connection:

The manager cycle query used:

```sql
contains(path, employee_id)
```

This could also be written as:

```sql
any_match(path, x -> x = employee_id)
```

Both ask:

```text
Have I already visited this employee?
```

Interview explanation:

```text
any_match returns true if at least one element makes the lambda true.
```

### 5. `all_match`

Use `all_match` when every array element must satisfy a condition.

```sql
SELECT all_match(ARRAY[2, 4, 6], x -> x % 2 = 0) AS all_even;
```

Result:

```text
true
```

Interview explanation:

```text
all_match is useful for validations where every element must pass the rule.
```

### 6. `none_match`

Use `none_match` when no array elements should satisfy a condition.

```sql
SELECT none_match(ARRAY[1, 3, 5], x -> x % 2 = 0) AS no_even_numbers;
```

Result:

```text
true
```

Assignment-style example:

```sql
SELECT none_match(ARRAY[1, 4, 2], x -> x = 7) AS has_not_visited_7;
```

Result:

```text
true
```

Interview explanation:

```text
none_match is the opposite of any_match.
```

### 7. `zip_with`

Use `zip_with` when you want to combine two arrays element by element.

```sql
SELECT zip_with(
    ARRAY[100, 200, 300],
    ARRAY[1, 2, 3],
    (price, quantity) -> price * quantity
) AS line_totals;
```

Result:

```text
[100, 400, 900]
```

Assignment-style explanation:

If expenses were stored as arrays of prices and quantities, `zip_with` could multiply matching positions.

```text
prices     = [13.00, 22.00, 11.00]
quantities = [75, 18, 20]
result     = [975.00, 396.00, 220.00]
```

Interview explanation:

```text
zip_with lets me combine two arrays by position using a lambda.
```

### 8. `array_sort` with a comparator lambda

Use `array_sort` with a lambda when custom sorting is needed.

```sql
SELECT array_sort(
    ARRAY[3, 1, 2],
    (x, y) -> CASE
        WHEN x < y THEN -1
        WHEN x = y THEN 0
        ELSE 1
    END
) AS sorted_values;
```

Result:

```text
[1, 2, 3]
```

Descending example:

```sql
SELECT array_sort(
    ARRAY[3, 1, 2],
    (x, y) -> CASE
        WHEN x > y THEN -1
        WHEN x = y THEN 0
        ELSE 1
    END
) AS sorted_desc;
```

Result:

```text
[3, 2, 1]
```

Interview explanation:

```text
The comparator returns -1, 0, or 1 to control ordering.
```

### 9. `map_filter`

Use `map_filter` to keep map entries where the key and value pass a condition.

```sql
SELECT map_filter(
    MAP(ARRAY['Alex', 'Darren', 'Andrea'], ARRAY[168200, 36000, 30000]),
    (name, amount_cents) -> amount_cents > 100000
) AS large_expensers;
```

Result:

```text
{Alex=168200}
```

Interview explanation:

```text
map_filter is like filter, but for key-value pairs.
```

### 10. `transform_values`

Use `transform_values` when you want to keep the same map keys but change the values.

```sql
SELECT transform_values(
    MAP(ARRAY['Alex', 'Darren'], ARRAY[168200, 36000]),
    (name, amount_cents) -> CAST(amount_cents AS DECIMAL(12, 2)) / 100.00
) AS amounts;
```

Result conceptually:

```text
{Alex=1682.00, Darren=360.00}
```

Interview explanation:

```text
transform_values applies a lambda to every map value and can also look at the key.
```

### 11. `transform_keys`

Use `transform_keys` when you want to change map keys.

```sql
SELECT transform_keys(
    MAP(ARRAY['alex', 'darren'], ARRAY[1682, 360]),
    (name, amount) -> upper(name)
) AS normalized_names;
```

Result conceptually:

```text
{ALEX=1682, DARREN=360}
```

Interview explanation:

```text
transform_keys applies a lambda to every key while preserving the values.
```

### 12. `map_zip_with`

Use `map_zip_with` to combine two maps by key.

```sql
SELECT map_zip_with(
    MAP(ARRAY['Alex', 'Darren'], ARRAY[1682, 360]),
    MAP(ARRAY['Alex', 'Darren'], ARRAY[1000, 1000]),
    (name, spent, limit_amount) -> spent - limit_amount
) AS amount_over_limit;
```

Result conceptually:

```text
{Alex=682, Darren=-640}
```

Interview explanation:

```text
map_zip_with combines matching keys from two maps and lets the lambda decide the output value.
```

## Applying lambdas to the assignment

### Manager cycle query

The query uses array thinking:

```text
path = visited employee IDs
```

Useful lambda-related functions:

```sql
transform(path, x -> CAST(x AS VARCHAR))
any_match(path, x -> x = employee.employee_id)
```

The first one formats output. The second one can detect whether a node has already been visited.

### Largest expensers query

The submitted query does not need lambdas because the data is already relational:

```text
one expense per row
```

Normal SQL is better:

```sql
SUM(unit_price * quantity)
```

A lambda would make sense only if each employee's expenses were stored in arrays, which they are not.

### Supplier payment plan query

The payment plan query needs row generation.

This is correct:

```sql
CROSS JOIN UNNEST(sequence(0, payment_month_count - 1))
```

`reduce` is not a replacement because it would collapse the generated months back into one value.

However, lambda functions are still useful for explaining alternatives:

```sql
transform(sequence(0, payment_month_count - 1), month_number -> ...)
```

This could create an array of calculated payment values. But if the final report needs one row per month, that array still has to be unnested.

## Example: using `transform` before `UNNEST`

This is an alternative pattern, but it still needs `UNNEST` to produce rows.

```sql
WITH invoice_spreads AS (
    SELECT
        supplier_id,
        CAST(invoice_ammount * 100 AS BIGINT) AS invoice_amount_cents,
        CAST(date_diff(
            'month',
            CAST(date_trunc('month', current_date) AS DATE),
            CAST(date_trunc('month', due_date) AS DATE)
        ) AS INTEGER) AS payment_month_count
    FROM invoice
),
payments_as_arrays AS (
    SELECT
        supplier_id,
        transform(
            sequence(0, payment_month_count - 1),
            month_number -> CAST(
                ROW(
                    last_day_of_month(date_add('month', month_number, current_date)),
                    invoice_amount_cents / payment_month_count
                        + CASE
                            WHEN month_number < invoice_amount_cents % payment_month_count
                                THEN 1
                            ELSE 0
                        END
                )
                AS ROW(payment_date DATE, payment_amount_cents BIGINT)
            )
        ) AS payments
    FROM invoice_spreads
)
SELECT
    supplier_id,
    payment.payment_date,
    payment.payment_amount_cents
FROM payments_as_arrays
CROSS JOIN UNNEST(payments) AS t(payment);
```

This proves the point:

```text
transform can build the array, but UNNEST is still needed to turn that array into rows.
```

## Interview cheat sheet

Use these lines:

```text
transform maps an array to another array.
filter keeps array elements that pass a predicate.
reduce collapses an array into one value using an accumulator.
any_match checks whether at least one element passes a predicate.
all_match checks whether every element passes a predicate.
none_match checks whether no elements pass a predicate.
zip_with combines two arrays position by position.
UNNEST is different: it turns arrays into rows.
```

For the supplier plan:

```text
I would not replace CROSS JOIN UNNEST with reduce because reduce returns one value, while the report needs one row per payment month. I could use transform to calculate an array of monthly payments, but I would still need UNNEST at the end to display those payments as rows.
```

For the manager cycle:

```text
The path is an array, so lambda functions are useful for formatting and checking the path. The recursive CTE handles traversal; lambdas help process the array created during traversal.
```

## References

- Trino documentation: Lambda expressions: https://trino.io/docs/current/functions/lambda.html
- Trino documentation: Array functions and operators: https://trino.io/docs/current/functions/array.html
- Trino documentation: Aggregate functions, including `reduce_agg`: https://trino.io/docs/current/functions/aggregate.html
