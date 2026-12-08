# Money history is append-only. These triggers make PostgreSQL reject any
# UPDATE or DELETE on wallet_transactions and ledger_entries, however it is
# attempted (Rails, update_all, raw SQL, the console). Mistakes are corrected
# with a new, compensating movement, never by editing history.
#
# They live here rather than in a migration because db/schema.rb can't record
# functions or triggers: any database built from schema.rb (db:schema:load,
# db:test:prepare) would silently come up without them. This file is
# idempotent, so db/seeds.rb runs it on every seed/deploy and the spec suite
# runs it before(:suite) (spec/support/ledger_immutability.rb).
ActiveRecord::Base.connection.execute <<~SQL
  CREATE OR REPLACE FUNCTION reject_ledger_change() RETURNS trigger
  LANGUAGE plpgsql AS $$
  BEGIN
    RAISE EXCEPTION '% rows are immutable: % is not allowed', TG_TABLE_NAME, TG_OP
      USING ERRCODE = 'integrity_constraint_violation';
  END;
  $$;

  DROP TRIGGER IF EXISTS wallet_transactions_immutable ON wallet_transactions;
  CREATE TRIGGER wallet_transactions_immutable
  BEFORE UPDATE OR DELETE ON wallet_transactions
  FOR EACH ROW EXECUTE FUNCTION reject_ledger_change();

  DROP TRIGGER IF EXISTS ledger_entries_immutable ON ledger_entries;
  CREATE TRIGGER ledger_entries_immutable
  BEFORE UPDATE OR DELETE ON ledger_entries
  FOR EACH ROW EXECUTE FUNCTION reject_ledger_change();
SQL
