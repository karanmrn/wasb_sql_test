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
