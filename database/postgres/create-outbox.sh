#!/bin/sh
set -eu

if [ "$#" -ne 1 ] || [ -z "$1" ]; then
    echo "Usage: $0 <PostgreSQL connection URI or libpq connection string>" >&2
    exit 2
fi

script_dir=$(CDPATH= cd -P "$(dirname "$0")" && pwd)
exec psql -X --set=ON_ERROR_STOP=1 --dbname="$1" --file="$script_dir/schema/outbox.sql"
