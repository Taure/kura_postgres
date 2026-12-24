# Upgrading

## From 1.1

1.1 ran on minato 1.1 and any kura from 2.28. This release needs minato 1.2
and kura 2.31.1 or a later 2.x. kura's
[upgrading guide](https://hexdocs.pm/kura/upgrading.html) says what 2.31
changes for an application, and minato's
[changelog](https://hexdocs.pm/minato/changelog.html) what 1.2 does. What
reaches a repo through this backend:

- `ssl_options` without `ssl => true` keep the pool from starting, with
  `{error, {invalid_option, ssl_options}}`. Before, they were passed over and
  the connection was opened without TLS. Add `ssl => true`, or take them out.
- `channel_binding`, `auth`, `prepared_statements` and `cancel_timeout` in a
  repo's configuration take effect. They were left out of what minato was
  given, so a repo that set one ran on minato's default.
- The connection that creates a missing database is opened with the same
  settings as the pool's, `channel_binding` and `auth` included, and a
  configuration the pool refuses is refused there too. It no longer reads
  `ssl` and `ssl_options` from the `kura` application environment: set them
  on the repo, or the database is created over a connection without TLS.
- When a configuration has both `host` and `hostname`, or both `user` and
  `username`, `host` and `user` are read. The pool used to read `hostname`
  and `username`.
- A statement's deadline covers its whole answer. A result that takes longer
  than the repo's `timeout`, 15 seconds unless set, to arrive is cancelled
  with SQLSTATE `57014`, where it used to be read to the end. Raise the
  repo's `timeout`, or read the result in parts with `kura_stream` or pages.
- A write is bounded by the repo's `timeout` as well. A single value of
  hundreds of megabytes over a slow link needs `{send_timeout, Milliseconds}`
  in `socket_options`.
- A row of a raw statement is keyed by an atom only for a column whose name
  is an atom on the node already, and by a binary for any other. Code that
  matches `#{id := Id}` is unaffected. The `command` of a result is a binary
  for a word that is not one of PostgreSQL's command tags.
- In `ssl_options`, `{server_name_indication, disable}` no longer turns the
  hostname check off; `{verify, verify_none}` does. Options that resume a TLS
  session (`reuse_sessions`, `reuse_session`, `session_tickets`,
  `use_ticket`) are refused.
- A pool whose `host` is another machine and whose configuration does not
  mention `ssl` logs one `unencrypted_connection` warning. `{ssl, false}`
  says it was meant.
- `minato_sup` and `minato_overdue` cannot name a pool:
  `{error, {reserved_name, Name}}`.
