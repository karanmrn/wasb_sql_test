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
