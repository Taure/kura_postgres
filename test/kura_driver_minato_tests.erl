-module(kura_driver_minato_tests).
-include_lib("eunit/include/eunit.hrl").

-define(POOL, kura_driver_minato_test_pool).
-define(CONFIG, #{
    host => "localhost",
    port => 5555,
    database => "kura_test",
    user => "postgres",
    password => "root",
    pool_size => 2
}).

with_pool_test_() ->
    {setup, fun setup/0, fun teardown/1, fun(_) ->
        [
            {"declares kura_driver behaviour", fun declares_behaviour/0},
            {"query/5 leases a conn and runs SQL", fun query_leases_and_runs/0},
            {"query_on/4 runs SQL on an explicit conn", fun query_on_explicit_conn/0},
            {"an undefined parameter is NULL", fun undefined_is_null/0},
            {"transaction/3 wraps fun and routes inner queries to tx conn",
                fun transaction_routes_inner_queries/0},
            {"transaction/3 rolls back on error", fun transaction_rollback/0},
            {"a COMMIT the server rejects raises", fun rejected_commit_raises/0},
            {"a COMMIT that gets no answer raises as unknown", fun unanswered_commit_raises/0},
            {"a COMMIT the server ends the session on raises as unknown",
                fun ended_commit_raises_unknown/0},
            {"a column is keyed by an atom only where that atom exists",
                fun column_keys_are_existing_atoms/0},
            {"a result still arriving at its deadline is cancelled and the connection kept",
                fun arriving_result_is_cancelled/0}
        ]
    end}.

ensure_database_test_() ->
    {setup, fun setup/0, fun teardown/1, fun(_) ->
        {foreach, fun() -> dropped(made_database()) end, fun(_) -> dropped(made_database()) end, [
            {"a config that names no database is left alone", fun no_database_named/0},
            {"a name beyond ASCII is the one the pool connects to", fun unicode_name/0},
            {"a missing database is created and an existing one is kept",
                fun missing_database_is_created/0},
            {"ssl in the config is asked of the server", fun ssl_comes_from_the_config/0},
            {"ssl in the kura environment is not read", fun ssl_in_the_environment_is_not_read/0},
            {"TLS options without ssl are refused before anything is connected to",
                fun ssl_options_need_ssl/0},
            {"a required channel binding is asked of the server",
                fun channel_binding_comes_from_the_config/0},
            {"the methods the server may ask for come from the config",
                fun auth_comes_from_the_config/0},
            {"a config without a user connects as postgres", fun user_defaults_to_postgres/0},
            {"a host given as a binary is connected to", fun host_as_a_binary/0},
            {"a key nothing reads is refused before anything is connected to",
                fun unknown_key_refused/0}
        ]}
    end}.

nested_test_() ->
    {setup, fun nested_setup/0, fun nested_teardown/1, fun(_) ->
        {foreach, fun emptied/0, fun(_) -> ok end, [
            {"a raise in a nested transaction undoes only its own work",
                fun nested_raise_undoes_only_its_work/0},
            {"rolling back the outer transaction undoes a nested one",
                fun outer_rollback_undoes_nested/0},
            {"a nested transaction is invisible until the outer one commits",
                fun nested_waits_for_outer_commit/0},
            {"the outer transaction carries on after a nested one",
                fun outer_continues_after_nested/0},
            {"a nested transaction whose statement failed reports the rollback",
                fun failed_statement_in_nested_raises/0},
            {"a nested transaction in an aborted one raises before its function runs",
                fun savepoint_refused_raises/0},
            {"a raise two levels down undoes only the innermost work", fun doubly_nested_raise/0},
            {"a nested transaction that raised leaves no savepoint behind",
                fun raised_nested_releases_savepoint/0},
            {"a RELEASE the server refuses raises", fun refused_release_raises/0},
            {"a cleanup that raises keeps the original exception",
                fun raised_cleanup_keeps_original/0},
            {"a SAVEPOINT that raises is named like a refused one",
                fun raised_savepoint_is_named/0},
            {"a COMMIT in a transaction raises and keeps the work before it", fun() ->
                ended_by(~"COMMIT", [1])
            end},
            {"an END in a transaction raises and keeps the work before it", fun() ->
                ended_by(~"END", [1])
            end},
            {"a ROLLBACK in a transaction raises and keeps nothing", fun() ->
                ended_by(~"ROLLBACK", [])
            end},
            {"a COMMIT in a nested transaction raises and keeps the work before it", fun() ->
                nested_ended_by(~"COMMIT", [1, 2])
            end},
            {"an END in a nested transaction raises and keeps the work before it", fun() ->
                nested_ended_by(~"END", [1, 2])
            end},
            {"a ROLLBACK in a nested transaction raises and keeps nothing", fun() ->
                nested_ended_by(~"ROLLBACK", [])
            end},
            {"a ROLLBACK after a failed statement raises", fun rollback_after_failure_raises/0},
            {"a function that catches the end runs nothing more in autocommit",
                fun caught_end_runs_nothing_more/0},
            {"a nested transaction after a caught end does not start",
                fun caught_end_starts_no_savepoint/0},
            {"a COMMIT AND CHAIN in a transaction raises and keeps the work before it", fun() ->
                ended_by(~"COMMIT AND CHAIN", [1])
            end},
            {"a COMMIT AND CHAIN in a nested transaction raises and keeps the work before it",
                fun() -> nested_ended_by(~"COMMIT AND CHAIN", [1, 2]) end},
            {"a function that catches a COMMIT AND CHAIN runs nothing more",
                fun caught_chain_runs_nothing_more/0},
            {"cleanup after the transaction ended sends nothing to the server",
                fun ended_cleanup_stays_off_the_server/0},
            {"a ROLLBACK AND CHAIN in a transaction raises and keeps nothing", fun() ->
                ended_by(~"ROLLBACK AND CHAIN", [])
            end},
            {"an ABORT AND CHAIN in a transaction raises and keeps nothing", fun() ->
                ended_by(~"ABORT AND CHAIN", [])
            end},
            {"a ROLLBACK AND CHAIN in a nested transaction raises and keeps nothing", fun() ->
                nested_ended_by(~"ROLLBACK AND CHAIN", [])
            end},
            {"a function that catches a ROLLBACK AND CHAIN commits nothing after it",
                fun caught_rollback_chain_commits_nothing/0},
            {"the caller's own ROLLBACK TO SAVEPOINT leaves the transaction open",
                fun own_rollback_to_keeps_transaction/0},
            {"SET TRANSACTION ISOLATION LEVEL works as the first statement", fun() ->
                first_set_transaction(
                    ~"SET TRANSACTION ISOLATION LEVEL SERIALIZABLE",
                    ~"transaction_isolation",
                    ~"serializable"
                )
            end},
            {"SET TRANSACTION READ ONLY works as the first statement", fun() ->
                first_set_transaction(
                    ~"SET TRANSACTION READ ONLY", ~"transaction_read_only", ~"on"
                )
            end},
            {"a refused ROLLBACK TO rolls back the whole transaction",
                fun refused_rollback_to_rolls_back_everything/0},
            {"a ROLLBACK TO that raises keeps the original exception",
                fun raised_rollback_to_keeps_original/0},
            {"query_on/4: a COMMIT inside a transaction it started raises",
                fun query_on_commit_inside_raises/0},
            {"query_on/4: an END inside a transaction it started raises", fun() ->
                query_on_ended_by(~"END", [1])
            end},
            {"query_on/4: a ROLLBACK inside a transaction it started raises", fun() ->
                query_on_ended_by(~"ROLLBACK", [])
            end},
            {"query_on/4: a ROLLBACK TO SAVEPOINT inside leaves the transaction open",
                fun query_on_rollback_to_keeps_transaction/0},
            {"query_on/4: starts opens the driver's own marked transaction",
                fun query_on_starts_opens_its_own/0},
            {"query_on/4: without the option a COMMIT runs as before",
                fun query_on_without_option_commits/0}
        ]}
    end}.

setup() ->
    _ = application:ensure_all_started(minato),
    case kura_pool_minato:start_pool(?POOL, ?CONFIG) of
        {ok, _} -> ok;
        {error, {already_started, _}} -> ok
    end,
    ok = wait_for_ready(?POOL, 5000).

teardown(_) ->
    _ = kura_pool_minato:stop_pool(?POOL),
    ok.

declares_behaviour() ->
    Attrs = kura_driver_minato:module_info(attributes),
    Behaviours = lists:append([V || {behaviour, V} <- Attrs] ++ [V || {behavior, V} <- Attrs]),
    ?assert(lists:member(kura_driver, Behaviours)).

query_leases_and_runs() ->
    Result = kura_driver_minato:query(kura_pool_minato, ?POOL, ~"SELECT 1::integer AS n", [], #{}),
    ?assertMatch(#{rows := [_], num_rows := 1}, Result).

undefined_is_null() ->
    SQL = ~"SELECT $1::integer IS NULL AS a, $2::text IS NULL AS b, $3::integer AS c",
    Null = #{a => true, b => true, c => 7},
    ?assertMatch(
        #{rows := [Null]},
        kura_driver_minato:query(kura_pool_minato, ?POOL, SQL, [undefined, undefined, 7], #{})
    ),
    {ok, Conn, Token} = kura_pool_minato:checkout(?POOL, #{}),
    try
        ?assertMatch(
            #{rows := [Null]}, kura_driver_minato:query_on(Conn, SQL, [null, undefined, 7], #{})
        )
    after
        kura_pool_minato:checkin(?POOL, Token)
    end.

query_on_explicit_conn() ->
    {ok, Conn, Token} = kura_pool_minato:checkout(?POOL, #{}),
    try
        Result = kura_driver_minato:query_on(Conn, ~"SELECT 2::integer AS n", [], #{}),
        ?assertMatch(#{rows := [_]}, Result)
    after
        ok = kura_pool_minato:checkin(?POOL, Token)
    end.

transaction_routes_inner_queries() ->
    Result = kura_driver_minato:transaction(
        kura_pool_minato,
        ?POOL,
        fun() ->
            %% Inside a transaction, query/5 routes to the held conn
            %% rather than leasing a fresh one.
            ?assertNotEqual(undefined, kura_pool_minato:transaction_conn(?POOL)),
            kura_driver_minato:query(kura_pool_minato, ?POOL, ~"SELECT 3::integer AS n", [], #{})
        end,
        #{}
    ),
    ?assertMatch(#{rows := [_]}, Result).

transaction_rollback() ->
    %% A throw rolls the transaction back and is re-raised.
    ?assertException(
        throw,
        boom,
        kura_driver_minato:transaction(
            kura_pool_minato,
            ?POOL,
            fun() -> erlang:throw(boom) end,
            #{}
        )
    ).

rejected_commit_raises() ->
    Table = table(~"kura_driver_deferred"),
    ok = sql([~"DROP TABLE IF EXISTS ", Table]),
    ok = sql([
        ~"CREATE TABLE ",
        Table,
        ~" (id integer PRIMARY KEY, parent integer REFERENCES ",
        Table,
        ~" (id) DEFERRABLE INITIALLY DEFERRED)"
    ]),
    try
        Raised =
            try transaction(fun() -> sql([~"INSERT INTO ", Table, ~" VALUES (1, 2)"]) end) of
                Returned -> {returned, Returned}
            catch
                error:Reason -> Reason
            end,
        ?assertMatch(
            {kura_driver_minato, {commit_failed, {pgsql_error, #{code := ~"23503"}}}}, Raised
        ),
        {kura_driver_minato, {commit_failed, {pgsql_error, Fields}}} = Raised,
        ?assertEqual(
            [code, constraint, severity, severity_non_localised], lists:sort(maps:keys(Fields))
        ),
        ?assertEqual([], ids(Table))
    after
        _ = query([~"DROP TABLE IF EXISTS ", Table], [])
    end.

unanswered_commit_raises() ->
    ?assertError(
        {kura_driver_minato, {commit_unknown, {holder_died, _}}},
        transaction(fun() ->
            Holder = held(),
            Monitor = erlang:monitor(process, Holder),
            exit(Holder, kill),
            receive
                {'DOWN', Monitor, process, Holder, _} -> ok
            end
        end)
    ),
    ?assertEqual(ok, wait_for_ready(?POOL, 5000)).

column_keys_are_existing_atoms() ->
    #{rows := [Row]} = query(
        ~"SELECT 1::integer AS id, 2::integer AS kura_driver_column_no_atom_names", []
    ),
    ?assertEqual(#{id => 1, ~"kura_driver_column_no_atom_names" => 2}, Row).

%% The rows are sent as they are generated, so the server is still sending
%% when the deadline passes.
arriving_result_is_cancelled() ->
    #{disconnects := Before} = minato:stats(?POOL),
    Started = erlang:monotonic_time(millisecond),
    Result = kura_driver_minato:query(
        kura_pool_minato, ?POOL, ~"SELECT generate_series(1, 5000000)", [], #{timeout => 100}
    ),
    Elapsed = erlang:monotonic_time(millisecond) - Started,
    ?assertMatch({error, {pgsql_error, #{code := ~"57014"}}}, Result),
    ?assert(Elapsed < 2000),
    ?assertMatch(#{disconnects := Before}, minato:stats(?POOL)),
    ?assertMatch(#{rows := [#{n := 1}]}, query(~"SELECT 1::integer AS n", [])).

nested_raise_undoes_only_its_work() ->
    transaction(fun() ->
        ok = insert(1),
        ?assertThrow(
            inner,
            transaction(fun() ->
                ok = insert(2),
                throw(inner)
            end)
        ),
        ok = insert(3),
        ?assertEqual([], seen_elsewhere())
    end),
    ?assertEqual([1, 3], ids(nested_table())).

outer_rollback_undoes_nested() ->
    ?assertThrow(
        outer,
        transaction(fun() ->
            ok = insert(1),
            ok = transaction(fun() -> insert(2) end),
            throw(outer)
        end)
    ),
    ?assertEqual([], ids(nested_table())).

nested_waits_for_outer_commit() ->
    transaction(fun() ->
        ok = transaction(fun() -> insert(1) end),
        ?assertEqual([], seen_elsewhere())
    end),
    ?assertEqual([1], ids(nested_table())).

outer_continues_after_nested() ->
    ?assertThrow(
        outer,
        transaction(fun() ->
            Holder = kura_pool_minato:transaction_conn(?POOL),
            ok = transaction(fun() -> ok end),
            ?assertEqual(Holder, kura_pool_minato:transaction_conn(?POOL)),
            ok = insert(1),
            throw(outer)
        end)
    ),
    ?assertEqual([], ids(nested_table())).

failed_statement_in_nested_raises() ->
    transaction(fun() ->
        ok = insert(1),
        ?assertError(
            transaction_rolled_back,
            transaction(fun() ->
                ok = insert(2),
                {error, _} = query(~"SELECT 1/0", []),
                ok
            end)
        ),
        ok = insert(3),
        ?assertEqual([], seen_elsewhere())
    end),
    ?assertEqual([1, 3], ids(nested_table())).

savepoint_refused_raises() ->
    Self = self(),
    ?assertError(
        {kura_driver_minato, {savepoint_failed, {pgsql_error, #{code := ~"25P02"}}}},
        transaction(fun() ->
            {error, _} = query(~"SELECT 1/0", []),
            transaction(fun() -> Self ! nested_ran end)
        end)
    ),
    receive
        nested_ran -> error(nested_function_ran)
    after 0 -> ok
    end.

doubly_nested_raise() ->
    transaction(fun() ->
        ok = insert(1),
        ok = transaction(fun() ->
            ok = insert(2),
            ?assertThrow(
                inner,
                transaction(fun() ->
                    ok = insert(3),
                    throw(inner)
                end)
            ),
            insert(4)
        end),
        ?assertEqual([], seen_elsewhere())
    end),
    ?assertEqual([1, 2, 4], ids(nested_table())).

%%----------------------------------------------------------------------
%% ensure_database/1
%%----------------------------------------------------------------------

unknown_key_refused() ->
    ?assertEqual(
        {error, {invalid_option, paramaters}},
        kura_driver_minato:ensure_database(
            config(#{database => made_database(), paramaters => #{}})
        )
    ),
    ?assertNot(exists(made_database())).

no_database_named() ->
    ?assertEqual(ok, kura_driver_minato:ensure_database(maps:remove(database, ?CONFIG))),
    ?assertNot(exists(made_database())).

unicode_name() ->
    Name = <<(made_database())/binary, "_å"/utf8>>,
    try
        ?assertEqual(
            ok,
            kura_driver_minato:ensure_database(
                config(#{database => unicode:characters_to_list(Name)})
            )
        ),
        ?assert(exists(Name))
    after
        dropped(Name)
    end.

missing_database_is_created() ->
    Config = config(#{database => made_database()}),
    ?assertEqual(ok, kura_driver_minato:ensure_database(Config)),
    ?assert(exists(made_database())),
    ?assertEqual(ok, kura_driver_minato:ensure_database(Config)),
    ?assert(exists(made_database())).

%% The test server speaks no TLS, so a connection that asks for it is refused
%% and nothing is created.
ssl_comes_from_the_config() ->
    Config = config(#{
        database => made_database(), ssl => true, ssl_options => [{verify, verify_none}]
    }),
    ?assertMatch({error, _}, kura_driver_minato:ensure_database(Config)),
    ?assertNot(exists(made_database())).

ssl_in_the_environment_is_not_read() ->
    Before = application:get_env(kura, ssl),
    ok = application:set_env(kura, ssl, true),
    try
        ?assertEqual(
            ok, kura_driver_minato:ensure_database(config(#{database => made_database()}))
        ),
        ?assert(exists(made_database()))
    after
        case Before of
            {ok, Value} -> application:set_env(kura, ssl, Value);
            undefined -> application:unset_env(kura, ssl)
        end
    end.

ssl_options_need_ssl() ->
    Config = config(#{database => made_database(), ssl_options => [{verify, verify_none}]}),
    ?assertEqual(
        {error, {invalid_option, ssl_options}}, kura_driver_minato:ensure_database(Config)
    ),
    ?assertNot(exists(made_database())).

%% The test server asks for SCRAM-SHA-256 and speaks no TLS.
channel_binding_comes_from_the_config() ->
    Config = config(#{database => made_database(), channel_binding => require}),
    ?assertEqual(
        {error, {channel_binding_required, scram_sha_256}},
        kura_driver_minato:ensure_database(Config)
    ),
    ?assertNot(exists(made_database())).

auth_comes_from_the_config() ->
    Config = config(#{database => made_database(), auth => [md5]}),
    ?assertEqual(
        {error, {auth_method_refused, scram_sha_256}},
        kura_driver_minato:ensure_database(Config)
    ),
    ?assertNot(exists(made_database())).

user_defaults_to_postgres() ->
    Config = maps:remove(user, config(#{database => made_database()})),
    ?assertEqual(ok, kura_driver_minato:ensure_database(Config)),
    ?assert(exists(made_database())).

host_as_a_binary() ->
    Config = config(#{database => made_database(), host => ~"localhost"}),
    ?assertEqual(ok, kura_driver_minato:ensure_database(Config)),
    ?assert(exists(made_database())).

config(Changed) ->
    maps:merge(?CONFIG, Changed).

made_database() ->
    table(~"kura_driver_made").

exists(Database) ->
    #{rows := Rows} = query(~"SELECT 1 AS found FROM pg_database WHERE datname = $1", [Database]),
    Rows =/= [].

dropped(Database) ->
    sql([~"DROP DATABASE IF EXISTS ", Database]).

%%----------------------------------------------------------------------
%% helpers
%%----------------------------------------------------------------------

nested_setup() ->
    ok = setup(),
    ok = sql([~"DROP TABLE IF EXISTS ", nested_table()]),
    sql([~"CREATE TABLE ", nested_table(), ~" (id integer)"]).

nested_teardown(Arg) ->
    _ = query([~"DROP TABLE IF EXISTS ", nested_table()], []),
    teardown(Arg).

%% Each OS process gets its own tables, so test runs sharing the database
%% cannot drop or truncate each other's.
table(Base) ->
    iolist_to_binary([Base, ~"_", os:getpid()]).

nested_table() ->
    table(~"kura_driver_nested").

seen_elsewhere() ->
    Self = self(),
    {Reader, Monitor} = spawn_monitor(fun() -> Self ! {seen, self(), ids(nested_table())} end),
    receive
        {seen, Reader, Seen} ->
            erlang:demonitor(Monitor, [flush]),
            Seen;
        {'DOWN', Monitor, process, Reader, Reason} ->
            error({reader_failed, Reason})
    after 2000 ->
        exit(Reader, kill),
        error(reader_never_answered)
    end.

emptied() ->
    sql([~"TRUNCATE ", nested_table()]).

raised_nested_releases_savepoint() ->
    transaction(fun() ->
        ok = insert(1),
        ?assertThrow(
            inner,
            transaction(fun() ->
                ok = insert(2),
                throw(inner)
            end)
        ),
        ok = insert(3),
        #{rows := [#{n := Held}]} = query(
            ~"SELECT count(*)::integer AS n FROM pg_locks WHERE pid = pg_backend_pid() AND locktype = 'transactionid'",
            []
        ),
        ?assertEqual(1, Held)
    end).

refused_release_raises() ->
    with_fake_holder(fun refuses_release/1, fun() ->
        ?assertError(
            {kura_driver_minato, {release_failed, {pgsql_error, #{code := ~"XX000"}}}},
            transaction(fun() -> ok end)
        )
    end).

ended_by(Statement, Kept) ->
    ?assertError(
        {kura_driver_minato, transaction_ended_by_statement},
        transaction(fun() ->
            ok = insert(1),
            ok = sql(Statement),
            insert(2)
        end)
    ),
    ?assertEqual(Kept, ids(nested_table())),
    ?assertEqual(undefined, kura_pool_minato:transaction_conn(?POOL)).

nested_ended_by(Statement, Kept) ->
    ?assertError(
        {kura_driver_minato, transaction_ended_by_statement},
        transaction(fun() ->
            ok = insert(1),
            ok = transaction(fun() ->
                ok = insert(2),
                ok = sql(Statement),
                insert(3)
            end),
            insert(4)
        end)
    ),
    ?assertEqual(Kept, ids(nested_table())).

rollback_after_failure_raises() ->
    ?assertError(
        {kura_driver_minato, transaction_ended_by_statement},
        transaction(fun() ->
            ok = insert(1),
            {error, {pgsql_error, _}} = query(~"SELECT 1 / 0", []),
            ok = sql(~"ROLLBACK"),
            insert(2)
        end)
    ),
    ?assertEqual([], ids(nested_table())).

caught_end_runs_nothing_more() ->
    ?assertError(
        {kura_driver_minato, transaction_ended_by_statement},
        transaction(fun() ->
            ok = insert(1),
            ?assertError(
                {kura_driver_minato, transaction_ended_by_statement}, sql(~"COMMIT")
            ),
            ?assertError({kura_driver_minato, transaction_ended_by_statement}, insert(2)),
            ok
        end)
    ),
    ?assertEqual([1], ids(nested_table())).

caught_end_starts_no_savepoint() ->
    Self = self(),
    ?assertError(
        {kura_driver_minato, transaction_ended_by_statement},
        transaction(fun() ->
            ?assertError(
                {kura_driver_minato, transaction_ended_by_statement}, sql(~"ROLLBACK")
            ),
            transaction(fun() -> Self ! nested_ran end)
        end)
    ),
    receive
        nested_ran -> error(nested_function_ran)
    after 0 -> ok
    end.

ended_commit_raises_unknown() ->
    Table = table(~"kura_driver_ended"),
    ok = sql([~"DROP TABLE IF EXISTS ", Table]),
    ok = sql([~"CREATE TABLE ", Table, ~" (id integer)"]),
    ok = sql([
        ~"CREATE OR REPLACE FUNCTION ",
        Table,
        ~"() RETURNS trigger LANGUAGE plpgsql AS $$ BEGIN PERFORM pg_terminate_backend(pg_backend_pid()); PERFORM pg_sleep(1); RETURN NULL; END $$"
    ]),
    ok = sql([
        ~"CREATE CONSTRAINT TRIGGER ",
        Table,
        ~" AFTER INSERT ON ",
        Table,
        ~" DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION ",
        Table,
        ~"()"
    ]),
    try
        ?assertError(
            {kura_driver_minato, {commit_unknown, _}},
            transaction(fun() -> sql([~"INSERT INTO ", Table, ~" VALUES (1)"]) end)
        ),
        ?assertEqual(ok, wait_for_ready(?POOL, 5000))
    after
        _ = query([~"DROP TABLE IF EXISTS ", Table], []),
        _ = query([~"DROP FUNCTION IF EXISTS ", Table, ~"()"], [])
    end.

raised_cleanup_keeps_original() ->
    with_fake_holder(fun fails_after_savepoint/1, fun() ->
        ?assertThrow(original, transaction(fun() -> throw(original) end))
    end).

raised_savepoint_is_named() ->
    with_fake_holder(fun fails_always/1, fun() ->
        ?assertError(
            {kura_driver_minato, {savepoint_failed, {raised, error}}},
            transaction(fun() -> ok end)
        )
    end).

fails_after_savepoint(<<"SAVEPOINT ", _/binary>>) -> #{command => savepoint};
fails_after_savepoint(_Cleanup) -> {raised, error, lost, []}.

fails_always(_SQL) -> {raised, error, lost, []}.

caught_chain_runs_nothing_more() ->
    ?assertError(
        {kura_driver_minato, transaction_ended_by_statement},
        transaction(fun() ->
            ok = insert(1),
            ?assertError(
                {kura_driver_minato, transaction_ended_by_statement}, sql(~"COMMIT AND CHAIN")
            ),
            ?assertError({kura_driver_minato, transaction_ended_by_statement}, insert(2)),
            ok
        end)
    ),
    ?assertEqual([1], ids(nested_table())).

caught_rollback_chain_commits_nothing() ->
    ?assertError(
        {kura_driver_minato, transaction_ended_by_statement},
        transaction(fun() ->
            ok = insert(1),
            ?assertError(
                {kura_driver_minato, transaction_ended_by_statement},
                sql(~"ROLLBACK AND CHAIN")
            ),
            ?assertError({kura_driver_minato, transaction_ended_by_statement}, insert(2)),
            ok
        end)
    ),
    ?assertEqual([], ids(nested_table())).

first_set_transaction(Statement, Setting, Expected) ->
    ?assertEqual(
        Expected,
        transaction(fun() ->
            ok = sql(Statement),
            #{rows := [#{setting := Value}]} = query(
                ~"SELECT current_setting($1) AS setting", [Setting]
            ),
            Value
        end)
    ).

own_rollback_to_keeps_transaction() ->
    ok = transaction(fun() ->
        ok = insert(1),
        ok = sql(~"SAVEPOINT caller_savepoint"),
        ok = insert(2),
        ok = sql(~"ROLLBACK TO SAVEPOINT caller_savepoint"),
        insert(3)
    end),
    ?assertEqual([1, 3], ids(nested_table())).

ended_cleanup_stays_off_the_server() ->
    with_fake_holder(fun ended_after_savepoint/1, fun() ->
        ?assertThrow(inner, transaction(fun() -> throw(inner) end)),
        ?assertEqual(
            [
                {run_in_transaction, ~"SAVEPOINT"},
                {run_in_transaction, ~"ROLLBACK TO SAVEPOINT"}
            ],
            fake_ran()
        )
    end).

refused_rollback_to_rolls_back_everything() ->
    ?assertError(
        {kura_driver_minato, {rollback_to_failed, {pgsql_error, #{code := ~"3B001"}}}},
        transaction(fun() ->
            ok = insert(1),
            ok = sql(~"SAVEPOINT caller_savepoint"),
            transaction(fun() ->
                ok = insert(2),
                ok = sql(~"RELEASE SAVEPOINT caller_savepoint"),
                throw(inner)
            end)
        end)
    ),
    ?assertEqual([], ids(nested_table())).

raised_rollback_to_keeps_original() ->
    with_fake_holder(fun fails_after_savepoint/1, fun() ->
        ?assertThrow(original, transaction(fun() -> throw(original) end)),
        ?assertEqual(
            [
                {run_in_transaction, ~"SAVEPOINT"},
                {run_in_transaction, ~"ROLLBACK TO SAVEPOINT"}
            ],
            fake_ran()
        )
    end).

ended_after_savepoint(<<"SAVEPOINT ", _/binary>>) -> #{command => savepoint};
ended_after_savepoint(_Cleanup) -> ended.

refuses_release(<<"SAVEPOINT ", _/binary>>) -> #{command => savepoint};
refuses_release(<<"ROLLBACK TO SAVEPOINT ", _/binary>>) -> #{command => rollback};
refuses_release(_Release) -> {error, {pgsql_error, #{code => ~"XX000"}}}.

%% Stands in for the transaction's holder, answering every statement with Answer.
with_fake_holder(Answer, Test) ->
    transaction(fun() ->
        Holder = held(),
        Self = self(),
        Fake = spawn_link(fun() -> answering(Answer, Self) end),
        ok = kura_pool_minato:in_transaction(?POOL, Fake),
        try
            Test()
        after
            ok = kura_pool_minato:in_transaction(?POOL, Holder),
            unlink(Fake),
            exit(Fake, kill)
        end
    end).

answering(Answer, Owner) ->
    receive
        {call, Alias, {run, SQL, _Params, _Opts}} ->
            Owner ! {fake_ran, run, iolist_to_binary(SQL)},
            Alias ! {Alias, Answer(iolist_to_binary(SQL))},
            answering(Answer, Owner);
        {call, Alias, {run_in_transaction, SQL, _Params, _Opts}} ->
            Owner ! {fake_ran, run_in_transaction, iolist_to_binary(SQL)},
            Alias ! {Alias, reported(Answer(iolist_to_binary(SQL)))},
            answering(Answer, Owner)
    end.

reported({raised, _Class, _Reason, _Stack} = Raised) -> Raised;
reported(ended) -> ended;
reported(Answer) -> {reported, Answer, transaction}.

%% The statements the fake holder was sent, without their savepoint names.
fake_ran() ->
    receive
        {fake_ran, Kind, SQL} ->
            [Statement | _Name] = binary:split(SQL, ~" kura_savepoint_"),
            [{Kind, Statement} | fake_ran()]
    after 0 -> []
    end.

held() ->
    case kura_pool_minato:transaction_conn(?POOL) of
        Holder when is_pid(Holder) -> Holder
    end.

transaction(Fun) ->
    kura_driver_minato:transaction(kura_pool_minato, ?POOL, Fun, #{}).

query(SQL, Params) ->
    kura_driver_minato:query(kura_pool_minato, ?POOL, SQL, Params, #{}).

sql(SQL) ->
    #{} = query(SQL, []),
    ok.

query_on_commit_inside_raises() ->
    query_on_ended_by(~"COMMIT", [1]).

query_on_ended_by(Statement, Kept) ->
    on_checked_out(fun(Conn) ->
        #{} = on(Conn, ~"BEGIN", [], starts),
        #{num_rows := 1} = on(Conn, insert_sql(), [1], inside),
        ?assertError(
            {kura_driver_minato, transaction_ended_by_statement},
            on(Conn, Statement, [], inside)
        ),
        ?assertError(
            {kura_driver_minato, transaction_ended_by_statement},
            on(Conn, insert_sql(), [2], inside)
        )
    end),
    ?assertEqual(Kept, ids(nested_table())).

query_on_rollback_to_keeps_transaction() ->
    on_checked_out(fun(Conn) ->
        #{} = on(Conn, ~"BEGIN", [], starts),
        #{} = on(Conn, ~"SAVEPOINT caller_savepoint", [], inside),
        #{num_rows := 1} = on(Conn, insert_sql(), [1], inside),
        #{} = on(Conn, ~"ROLLBACK TO SAVEPOINT caller_savepoint", [], inside),
        #{num_rows := 1} = on(Conn, insert_sql(), [2], inside),
        #{} = on(Conn, ~"COMMIT", [], none)
    end),
    ?assertEqual([2], ids(nested_table())).

%% A comment that would swallow an appended marker never reaches the server.
query_on_starts_opens_its_own() ->
    on_checked_out(fun(Conn) ->
        #{} = on(Conn, ~"BEGIN -- caller's comment", [], starts),
        #{} = on(Conn, ~"SAVEPOINT caller_savepoint", [], inside),
        #{} = on(Conn, ~"ROLLBACK TO SAVEPOINT caller_savepoint", [], inside),
        #{num_rows := 1} = on(Conn, insert_sql(), [1], inside),
        #{} = on(Conn, ~"ROLLBACK", [], none)
    end),
    ?assertEqual([], ids(nested_table())).

query_on_without_option_commits() ->
    on_checked_out(fun(Conn) ->
        #{} = kura_driver_minato:query_on(Conn, ~"BEGIN", [], #{}),
        #{num_rows := 1} = kura_driver_minato:query_on(Conn, insert_sql(), [1], #{}),
        ?assertMatch(#{command := commit}, kura_driver_minato:query_on(Conn, ~"COMMIT", [], #{})),
        ?assertMatch(#{num_rows := 1}, kura_driver_minato:query_on(Conn, insert_sql(), [2], #{}))
    end),
    ?assertEqual([1, 2], ids(nested_table())).

on_checked_out(Fun) ->
    {ok, Conn, Token} = kura_pool_minato:checkout(?POOL, #{}),
    try
        Fun(Conn)
    after
        ok = kura_pool_minato:checkin(?POOL, Token)
    end.

on(Conn, SQL, Params, Transaction) ->
    kura_driver_minato:query_on(Conn, SQL, Params, #{transaction => Transaction}).

insert_sql() ->
    [~"INSERT INTO ", nested_table(), ~" VALUES ($1)"].

insert(Id) ->
    #{num_rows := 1} = query([~"INSERT INTO ", nested_table(), ~" VALUES ($1)"], [Id]),
    ok.

ids(Table) ->
    #{rows := Rows} = query([~"SELECT id FROM ", Table, ~" ORDER BY id"], []),
    [Id || #{id := Id} <- Rows].

wait_for_ready(_Pool, T) when T =< 0 ->
    {error, timeout};
wait_for_ready(Pool, T) ->
    case minato:health(Pool, 1000) of
        ok ->
            ok;
        _NotYet ->
            timer:sleep(50),
            wait_for_ready(Pool, T - 50)
    end.
