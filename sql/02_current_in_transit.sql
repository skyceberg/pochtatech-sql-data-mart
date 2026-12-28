-- Текущий остаток в пути.
-- Без ограничений по дате оформления и дедлайну.

WITH transit_current AS ( -- transit — нахождение в пути; current — текущий
    SELECT
        orders.department_id,
        COUNT(*) AS current_in_transit_count -- current — текущий; in transit — в пути; count — количество
    FROM orders
    JOIN delivery_status
        ON delivery_status.status_id = orders.status_id
    WHERE delivery_status.status = 'in_transit'
    GROUP BY
        orders.department_id
)

SELECT
    departments.department_id,
    departments.department_name,
    COALESCE(
        transit_current.current_in_transit_count,
        0
    ) AS current_in_transit_count -- current — текущий; in transit — в пути; count — количество
FROM departments
LEFT JOIN transit_current
    ON transit_current.department_id = departments.department_id
ORDER BY
    departments.department_id;
