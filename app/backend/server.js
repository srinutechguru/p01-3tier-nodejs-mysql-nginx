const express = require('express');
const mysql = require('mysql2/promise');
const cors = require('cors');

const app = express();
const PORT = Number(process.env.PORT || 5000);

app.use(cors());
app.use(express.json());

// MySQL connection pool (allowPublicKeyRetrieval fixes MySQL 8 caching_sha2_password over non-TLS local/internal networks)
const pool = mysql.createPool({
  host: process.env.DB_HOST || 'mysql',
  port: Number(process.env.DB_PORT || 3306),
  user: process.env.DB_USER || 'stguser',
  password: process.env.DB_PASSWORD || 'stgpass123',
  database: process.env.DB_NAME || 'srinutechguru_db',
  waitForConnections: true,
  connectionLimit: 10,
  queueLimit: 0,
  allowPublicKeyRetrieval: true,
  ssl: false
});

// Health check endpoint
app.get('/health', async (req, res) => {
  try {
    await pool.query('SELECT 1');
    res.json({ status: 'UP', service: 'p01-backend', brand: 'SrinuTechGuru' });
  } catch (err) {
    res.status(503).json({ status: 'DOWN', error: err.message });
  }
});

// Get all tasks
app.get('/api/tasks', async (req, res) => {
  try {
    const [rows] = await pool.query('SELECT id, title, created_at FROM tasks ORDER BY id DESC');
    res.json({ success: true, tasks: rows });
  } catch (err) {
    res.status(500).json({ success: false, error: err.message });
  }
});

// Add a new task
app.post('/api/tasks', async (req, res) => {
  const title = (req.body.title || '').trim();
  if (!title) {
    return res.status(400).json({ success: false, error: 'Task title is required' });
  }
  try {
    const [result] = await pool.query('INSERT INTO tasks (title) VALUES (?)', [title]);
    res.status(201).json({ success: true, id: result.insertId, title });
  } catch (err) {
    res.status(500).json({ success: false, error: err.message });
  }
});

// Delete a task (optional cleanup)
app.delete('/api/tasks/:id', async (req, res) => {
  try {
    await pool.query('DELETE FROM tasks WHERE id = ?', [req.params.id]);
    res.json({ success: true });
  } catch (err) {
    res.status(500).json({ success: false, error: err.message });
  }
});

app.listen(PORT, '0.0.0.0', () => {
  console.log(`SrinuTechGuru P01 Backend listening on port ${PORT}`);
});
