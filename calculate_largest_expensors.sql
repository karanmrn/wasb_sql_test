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
