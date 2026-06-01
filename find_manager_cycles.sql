USE memory.default;

WITH RECURSIVE manager_chain (
    root_employee_id,
    current_employee_id,
    manager_id,
    path,
    found_cycle
) AS (
    SELECT
        employee_id,
        employee_id,
        manager_id,
        ARRAY[employee_id],
        false
    FROM employee

    UNION ALL

    SELECT
        manager_chain.root_employee_id,
        employee.employee_id,
        employee.manager_id,
        manager_chain.path || employee.employee_id,
        employee.employee_id = manager_chain.root_employee_id
    FROM manager_chain
    INNER JOIN employee
        ON employee.employee_id = manager_chain.manager_id
    WHERE
        NOT manager_chain.found_cycle
        AND (
            NOT contains(manager_chain.path, employee.employee_id)
            OR employee.employee_id = manager_chain.root_employee_id
        )
)
SELECT
    root_employee_id AS employee_id,
    array_join(transform(path, x -> CAST(x AS VARCHAR)), ',') AS manager_loop
FROM manager_chain
WHERE found_cycle
ORDER BY employee_id;
