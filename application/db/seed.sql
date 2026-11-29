-- Deterministic seed data for local development and tests.
-- Uses fixed names so test assertions do not depend on random data.

INSERT INTO items (name)
SELECT v.name FROM (VALUES
    ('sample-item-1'),
    ('sample-item-2'),
    ('sample-item-3')
) AS v(name)
WHERE NOT EXISTS (SELECT 1 FROM items WHERE items.name = v.name);
