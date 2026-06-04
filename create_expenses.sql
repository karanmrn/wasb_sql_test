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
