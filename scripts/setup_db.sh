#!/bin/bash
# First-time project setup: creates the PostgreSQL database and user password
# Usage: bash scripts/setup_db.sh
# Requires: postgres superuser access on this machine

set -e

DB_NAME="delphos"
DB_USER="${USER}"
DB_PASS="delphos_dev"   # change this in production

echo "Setting up database '$DB_NAME' for user '$DB_USER'..."

sudo -u postgres psql << SQL
DO \$\$
BEGIN
  IF NOT EXISTS (SELECT FROM pg_database WHERE datname = '$DB_NAME') THEN
    RAISE NOTICE 'Creating database $DB_NAME...';
  ELSE
    RAISE NOTICE 'Database $DB_NAME already exists, skipping creation.';
  END IF;
END
\$\$;

ALTER USER $DB_USER WITH PASSWORD '$DB_PASS';
GRANT ALL PRIVILEGES ON DATABASE $DB_NAME TO $DB_USER;
SQL

# Create DB separately (can't run inside DO block easily)
sudo -u postgres createdb "$DB_NAME" --owner="$DB_USER" 2>/dev/null \
  && echo "✓ Database created" \
  || echo "✓ Database already exists"

echo ""
echo "✓ Setup complete."
echo "  Add this to your .env:"
echo "  DATABASE_URL=postgresql://${DB_USER}:${DB_PASS}@localhost:5432/${DB_NAME}"
