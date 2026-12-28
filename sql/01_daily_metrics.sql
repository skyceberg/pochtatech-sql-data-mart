-- Подготавливаем данные об отправлениях
WITH orders_prepared AS ( -- orders — отправления; prepared — подготовленные
    SELECT
        orders.order_id,
        orders.department_id,
        department_name,
        order_date,
        delivery_date,
        deadline_date,
        status,
        CASE
            WHEN delivery_date <= deadline_date
                THEN 'in_time'

            WHEN delivery_date > deadline_date
                THEN 'overdue'

            WHEN status = 'in_transit'
                 AND deadline_date < DATE '2025-06-22'
                THEN 'overdue'

            WHEN status = 'in_transit'
                 AND deadline_date >= DATE '2025-06-22'
                THEN 'N/A'

            ELSE 'Mistake!'
        END AS timeliness -- timeliness — своевременность
    FROM orders
    JOIN delivery_times
        ON delivery_times.order_id = orders.order_id
        AND delivery_times.department_id = orders.department_id
    JOIN departments
        ON departments.department_id = orders.department_id
    JOIN delivery_status
        ON delivery_status.status_id = orders.status_id
    WHERE status <> 'declined'
),

-- Считаем показатели по дате дедлайна
timing AS ( -- timing — срок, здесь показатели по срокам
    SELECT
        department_id,
        department_name,
        deadline_date,

        COUNT(*) AS total_count, -- total — общий; count — количество

        SUM(
            CASE WHEN timeliness = 'in_time' THEN 1 ELSE 0 END
        ) AS in_time_count, -- in time — вовремя; count — количество

        SUM(
            CASE WHEN timeliness = 'overdue' THEN 1 ELSE 0 END
        ) AS overdue_count, -- overdue — просроченные; count — количество

        SUM(
            CASE WHEN status = 'in_transit' THEN 1 ELSE 0 END
        ) AS in_transit_count, -- in transit — в пути; count — количество

        SUM(
            CASE WHEN status = 'delivered' THEN 1 ELSE 0 END
        ) AS delivered_count -- delivered — доставленные; count — количество

    FROM orders_prepared
    WHERE deadline_date >= DATE '2021-01-01'
    GROUP BY department_id, department_name, deadline_date
),

-- Считаем ежедневные оформления
orders_daily AS ( -- orders — отправления; daily — ежедневные
    SELECT
        orders.department_id,
        department_name,
        orders.order_date,
        COUNT(*) AS accepted_count -- accepted — принятые; count — количество
    FROM orders
    JOIN departments
        ON departments.department_id = orders.department_id
    JOIN delivery_status
        ON delivery_status.status_id = orders.status_id
    WHERE status <> 'declined'
        AND orders.order_date >= DATE '2021-01-01'
    GROUP BY
        orders.department_id,
        department_name,
        orders.order_date
),

-- Создаём последовательность всех дней отчётного диапазона
calendar AS ( -- calendar — календарь
    SELECT
        generate_series(
            DATE '2021-01-01',
            GREATEST(
                (SELECT MAX(order_date) FROM orders_daily),
                (SELECT MAX(deadline_date) FROM timing)
            ),
            INTERVAL '1 day'
        )::date AS report_date -- report — отчёт; date — дата
)

-- Создаём все сочетания отделений и дней,
-- затем присоединяем ежедневные показатели
SELECT
    departments.department_id,
    departments.department_name,
    calendar.report_date,

    COALESCE(
        orders_daily.accepted_count, 0
    ) AS accepted_count, -- accepted — принятые; count — количество

    COALESCE(
        timing.total_count, 0
    ) AS total_count, -- total — общий; count — количество

    COALESCE(
        timing.in_time_count, 0
    ) AS in_time_count, -- in time — вовремя; count — количество

    COALESCE(
        timing.overdue_count, 0
    ) AS overdue_count, -- overdue — просроченные; count — количество

    COALESCE(
        timing.in_transit_count, 0
    ) AS in_transit_count, -- in transit — в пути; count — количество

    COALESCE(
        timing.delivered_count, 0
    ) AS delivered_count, -- delivered — доставленные; count — количество

    ROUND(
        100.0 * COALESCE(timing.in_time_count, 0)
        / NULLIF(
            COALESCE(timing.in_time_count, 0)
            + COALESCE(timing.overdue_count, 0),
            0
        ),
        2
    ) AS percent_in_time -- percent — процент; in time — вовремя

FROM departments
CROSS JOIN calendar

LEFT JOIN orders_daily
    ON orders_daily.department_id = departments.department_id
    AND orders_daily.order_date = calendar.report_date

LEFT JOIN timing
    ON timing.department_id = departments.department_id
    AND timing.deadline_date = calendar.report_date

ORDER BY
    departments.department_id,
    calendar.report_date;