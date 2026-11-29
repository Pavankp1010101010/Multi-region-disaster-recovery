'use strict';

const express = require('express');
const db = require('../db/pool');

const router = express.Router();

router.get('/items', async (req, res, next) => {
    try {
        const result = await db.query('SELECT id, name, created_at FROM items ORDER BY id ASC');
        res.status(200).json({ items: result.rows });
    } catch (err) {
        next(err);
    }
});

router.get('/items/:id', async (req, res, next) => {
    const id = Number(req.params.id);
    if (!Number.isInteger(id) || id <= 0) {
        return res.status(400).json({ error: 'id must be a positive integer' });
    }
    try {
        const result = await db.query('SELECT id, name, created_at FROM items WHERE id = $1', [id]);
        if (result.rows.length === 0) {
            return res.status(404).json({ error: 'item not found' });
        }
        return res.status(200).json({ item: result.rows[0] });
    } catch (err) {
        return next(err);
    }
});

router.post('/items', async (req, res, next) => {
    const { name } = req.body || {};
    if (typeof name !== 'string' || name.trim().length === 0) {
        return res.status(400).json({ error: 'name is required and must be a non-empty string' });
    }
    try {
        const result = await db.query(
            'INSERT INTO items (name) VALUES ($1) RETURNING id, name, created_at',
            [name.trim()]
        );
        return res.status(201).json({ item: result.rows[0] });
    } catch (err) {
        return next(err);
    }
});

module.exports = router;
