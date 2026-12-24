# Configuration

What a kura repo on this backend can set, and how the backend behaves.

## Connection settings

These keys of a repo's configuration are handed to minato, for the repo's
pool and for the connection that creates a missing database. Each means what
minato's
[configuration guide](https://hexdocs.pm/minato/configuration.html) says:

| key | |
| --- | --- |
| `host` (or `hostname`) | a string, a binary or an atom, an address, or `{local, Path}` |
| `port` | |
| `database` | |
| `user` (or `username`) | required for a pool |
| `password` | text, a fun of no arguments that returns it, `{file, Path}` or `{env, Name}` |
| `pool_size` | minato's `size`, 10 unless set |
| `ssl`, `ssl_options` | `ssl_options` are refused without `ssl => true` |
| `channel_binding` | `prefer`, `require` or `disable` |
| `auth` | the methods a server may ask for, such as `[scram_sha_256]` |
| `parameters` | server settings sent when a connection starts, such as `#{~"statement_timeout" => ~"30s"}` |
| `prepared_statements` | how many statements a connection keeps parsed; `0` behind a pooler that does not follow named statements |
| `timeout` | the deadline of a statement that names none, 15 seconds unless set |
| `connect_timeout`, `cancel_timeout` | |
| `socket_options`, `transport` | |

`{file, "/run/secrets/db"}` and `{env, "PGPASSWORD"}` are read on every
connection attempt, so a `sys.config` can name where the password is rather
than hold it, and a rotated secret reaches the next connection. Prefer the
file, with mode `0400` and owned by the node's user: an environment variable is
inherited by every program the node starts.

Without TLS that checks the server's certificate, minato answers neither an
MD5 nor a cleartext password request unless `auth` lists it; cleartext is
never sent without TLS. An MD5 response seen on the wire is a salted digest
that can be cracked offline, and PostgreSQL 18 deprecates MD5. Move the role
to SCRAM (`SET password_encryption = 'scram-sha-256'`, then set its password
again), or reach the server over TLS with `verify_peer`, under which MD5 is
answered by default. Only a server that must stay on MD5, reached over a
network nobody else is on, needs `{auth, [md5]}`.

minato 2.0 hands back a server error without the values it quotes: `code`,
`constraint`, `table`, `column` and the severities stay, `detail` and `hint`
go, and `message` is `<<"redacted">>`. A changeset's `base` error built from a
query error's message therefore reads `redacted`; match on `code` and
`constraint` instead. `{minato, [{log_values, true}]}` brings the whole error
back, for a development node or an incident. kura's `telemetry_error_detail`
does not.

For a server on a network anybody else is on, minato's
[security guide](https://github.com/Taure/minato/blob/main/guides/security.md) recommends all
three of:

```erlang
{ssl, true},
{auth, [scram_sha_256]},
{channel_binding, require}
```

A setting minato checks and does not take is refused before anything is
started or connected to. `kura_repo_worker:start/1` and `kura_db:start_pool/1` return
`{error, {invalid_option, Key}}` and kura logs that the pool did not start.
`Key` is the setting, without its value: `ssl_options` given without
`ssl => true`, a `channel_binding` that is not one of the three words, an
`auth` that is not a list of methods, a `timeout` that is `"5000"` and not
`5000`, a `pool_size` that is not a positive integer, a
`prepared_statements` that is not a whole number from 0 up. `port`,
`transport` and `socket_options` are not checked before the pool starts.

`parameters` is where a setting the application relies on belongs, such as
`statement_timeout`, `idle_in_transaction_session_timeout` or `search_path`.
It is sent in the startup message, and the session reset a connection gets
when it goes back to the pool returns to it, so a statement cannot leave it
changed for the next borrower. A per-call `timeout` cancels a statement only
while the process that sent it is alive; `statement_timeout` here is what the
server enforces on its own. `user`, `database`, `password` and `options`
cannot be set there, and `client_encoding` and `standard_conforming_strings`
only to `UTF8` and `on`, which kura's quoting and minato's codecs assume.

Keys kura reads itself are passed over: `pool`, `dialect` and the other repo
keys, and, because the flat `{kura, [{repo, Repo}, ...]}` form hands a pool
kura's whole application environment, the environment settings such as `log`
and `max_page_size`. Those take effect only in the environment, not inside a
`repos` map. pgo's `queue_target` and `queue_interval` are passed over too. Any
other key is refused with `{error, {invalid_option, Key}}`, so a misspelt
`channel_binding` stops the pool from starting rather than leaving the default
in force. A key that is not an atom is refused as `not_an_atom`, never by
itself, since a map of secrets read the wrong way round has them as its keys.

## Transactions

`kura_driver_minato:transaction/4` runs a nested call under a `SAVEPOINT`. A
`COMMIT`, `END`, `ROLLBACK`, or any of them `AND CHAIN`, run as a query inside a
transaction that `transaction/4` opened, outermost or nested, raises
`error({kura_driver_minato, transaction_ended_by_statement})`. The driver reads
the transaction status and command tag the server reports after every
statement, so whatever the statement committed stays committed and nothing after
it runs outside the transaction. The transaction of a sandboxed test
(`kura_sandbox`) is checked the same way. See the `kura_driver_minato` module
docs for every error `transaction/4` can raise.

## Decimals

A `decimal` field read through a schema is a float, so it holds 15 to 17
significant digits. The exact text of a `numeric` is returned to a statement
run with `numeric_format => binary` in its driver options, as
`kura_db:query_on/5` takes them. See `kura_driver_minato`.

## Capabilities

`kura_pool_minato:capabilities/0`:

```
[returning, jsonb, arrays, advisory_locks, listen_notify,
 select_for_update_skip_locked, row_locks, distinct_on, cursors,
 partial_indexes, window_functions, full_text_search, vector,
 transactions, savepoints, prepared_statements, concurrent_indexes,
 microsecond_timestamps]
```

That is every standard capability of `kura_capabilities`.
`kura_pool_minato:capability_model/0` names the revision of kura's checks the
list is written against: model 1, which checks a query for full-text search,
a window function, a vector distance, a lock and `DISTINCT ON`, and
`kura_stream` for `cursors`. kura reads it from 2.31 on.

Each is run against PostgreSQL 16 in `kura_postgres_capabilities_tests`. The
list is the same for every database: `vector` is declared whether or not the
[pgvector](https://github.com/pgvector/pgvector) extension is installed, and a
distance query fails on the server without it.
