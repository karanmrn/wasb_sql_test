USE memory.default;

WITH invoice_spreads AS (
    SELECT
        invoice.supplier_id,
        CAST(invoice.invoice_ammount * 100 AS BIGINT) AS invoice_amount_cents,
        CAST(
            date_diff(
                'month',
                CAST(date_trunc('month', current_date) AS DATE),
                CAST(date_trunc('month', invoice.due_date) AS DATE)
            ) AS INTEGER
        ) AS payment_month_count
    FROM invoice
),
invoice_monthly_payments AS (
    SELECT
        invoice_spreads.supplier_id,
        last_day_of_month(date_add('month', payment_month.month_number, current_date)) AS payment_date,
        invoice_spreads.invoice_amount_cents / invoice_spreads.payment_month_count
            + CASE
                WHEN payment_month.month_number < invoice_spreads.invoice_amount_cents % invoice_spreads.payment_month_count
                    THEN 1
                ELSE 0
            END AS payment_amount_cents
    FROM invoice_spreads
    CROSS JOIN UNNEST(sequence(0, payment_month_count - 1)) AS payment_month(month_number)
),
supplier_monthly_payments AS (
    SELECT
        supplier_id,
        payment_date,
        SUM(payment_amount_cents) AS payment_amount_cents
    FROM invoice_monthly_payments
    GROUP BY
        supplier_id,
        payment_date
),
supplier_totals AS (
    SELECT
        supplier_id,
        SUM(CAST(invoice_ammount * 100 AS BIGINT)) AS total_invoice_amount_cents
    FROM invoice
    GROUP BY supplier_id
)
SELECT
    supplier_monthly_payments.supplier_id,
    supplier.name AS supplier_name,
    CAST(supplier_monthly_payments.payment_amount_cents AS DECIMAL(8, 2)) / 100.00 AS payment_amount,
    CAST(supplier_totals.total_invoice_amount_cents
        - SUM(supplier_monthly_payments.payment_amount_cents) OVER (
            PARTITION BY supplier_monthly_payments.supplier_id
            ORDER BY supplier_monthly_payments.payment_date
        ) AS DECIMAL(8, 2)) / 100.00 AS balance_outstanding,
    supplier_monthly_payments.payment_date
FROM supplier_monthly_payments
INNER JOIN supplier
    ON supplier.supplier_id = supplier_monthly_payments.supplier_id
INNER JOIN supplier_totals
    ON supplier_totals.supplier_id = supplier_monthly_payments.supplier_id
ORDER BY
    supplier_monthly_payments.supplier_id,
    supplier_monthly_payments.payment_date;
