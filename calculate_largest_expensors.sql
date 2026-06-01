USE memory.default;

WITH employee_expenses AS (
    SELECT
        employee_id,
        SUM(unit_price * quantity) AS total_expensed_amount
    FROM expense
    GROUP BY employee_id
)
SELECT
    employee.employee_id,
    employee.first_name || ' ' || employee.last_name AS employee_name,
    employee.manager_id,
    manager.first_name || ' ' || manager.last_name AS manager_name,
    employee_expenses.total_expensed_amount
FROM employee_expenses
INNER JOIN employee
    ON employee.employee_id = employee_expenses.employee_id
INNER JOIN employee AS manager
    ON manager.employee_id = employee.manager_id
WHERE employee_expenses.total_expensed_amount > 1000
ORDER BY total_expensed_amount DESC;
