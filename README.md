# kura_postgres

[![Hex](https://img.shields.io/hexpm/v/kura_postgres.svg)](https://hex.pm/packages/kura_postgres)
[![Docs](https://img.shields.io/badge/hex-docs-purple.svg)](https://hexdocs.pm/kura_postgres)
[![CI](https://github.com/Taure/kura_postgres/actions/workflows/ci.yml/badge.svg)](https://github.com/Taure/kura_postgres/actions/workflows/ci.yml)
[![License](https://img.shields.io/hexpm/l/kura_postgres.svg)](LICENSE)

kura_postgres is the PostgreSQL backend for [Kura](https://github.com/Taure/kura), the Erlang database layer.

## What is it?

It connects Kura's schemas, changesets and queries to PostgreSQL through
[minato](https://hex.pm/packages/minato), a pure Erlang PostgreSQL client.
It ships the pool (`kura_pool_minato`), the driver (`kura_driver_minato`)
and `kura_backend_postgres`, the one name a repo's config points at. The
SQL dialect lives in Kura core.

## Use

```erlang
{deps, [kura, kura_postgres]}.
```

```erlang
[{kura, [
    {repos, #{
        my_repo => #{
            backend => kura_backend_postgres,
            host => "db.internal",
            database => "my_app",
            user => "my_app",
            password => {file, "/run/secrets/db"},
            pool_size => 10,
            ssl => true,
            auth => [scram_sha_256],
            channel_binding => require
        }
    }}
]}].
```

The last three are what minato's security guide recommends for a server on
a shared network. The password is read from the file on every connection
attempt, so a rotated secret reaches the next connection. A misspelt or
invalid key stops the pool from starting with
`{error, {invalid_option, Key}}`.

## Supported versions

kura_postgres needs kura 2.31.1 or a later 2.x and minato 2.1 or a later
2.x. Kura's CI runs its suites on PostgreSQL 14 to 18; see Kura's
[compatibility guide](https://hexdocs.pm/kura/compatibility.html).

Every Kura capability is declared, `vector` (pgvector) and
`microsecond_timestamps` included.

## Documentation

- [Configuration](guides/configuration.md): every connection setting,
  TLS and authentication, transactions, decimals, capabilities
- [Upgrading](guides/upgrading.md)
- [Kura's guides](https://hexdocs.pm/kura)

## License

MIT. See [LICENSE](LICENSE).
