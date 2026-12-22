CREATE DATABASE IF NOT EXISTS srinutechguru_db;
USE srinutechguru_db;

CREATE TABLE IF NOT EXISTS tasks (
  id INT AUTO_INCREMENT PRIMARY KEY,
  title VARCHAR(255) NOT NULL,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

INSERT INTO tasks (title) VALUES
  ('Setup Mac mini OrbStack + KinD CKA Cluster'),
  ('Configure Jenkins CI/CD Pipeline'),
  ('Promote Kustomize Overlays: dev -> prod');
