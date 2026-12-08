# The single way money moves. Controllers, tasks and seeds call this; they
# never create Credit, Debit or Transfer records themselves.
#
#   MoneyMovement.call(type: :transfer, source: alice.wallet, target: bob.wallet,
#                      amount: "30.00", idempotency_key: "req-123", actor: alice)
#
# In order, it:
#   1. checks WalletPolicy: may the actor take money from the source wallet
#      (or deposit into the target, for a Credit)?
#   2. replays the idempotency key: a key used before returns that original
#      movement when the parameters match, and raises a conflict when not;
#   3. in one database transaction, locks the source wallet
#      (SELECT ... FOR NO KEY UPDATE), then validates (including the balance
#      check, now race-free) and saves the movement with its two ledger entries.
#
# Only the source wallet is locked, because only its balance is checked:
# money arriving in a wallet can't overdraw it. Deposits lock nothing, so
# they never queue behind each other (or behind the external wallet).
#
# Why FOR NO KEY UPDATE and not FOR UPDATE: inserting a ledger entry checks
# its foreign key, which takes a KEY SHARE lock on the wallet row. FOR UPDATE
# blocks KEY SHARE, so A->B (holding A, checking B) and B->A (holding B,
# checking A) would deadlock. FOR NO KEY UPDATE still serialises movements
# out of the same wallet, but lets those foreign-key checks through.
#
# Returns the saved (or replayed) movement. Raises:
#   ApiError::Forbidden             the policy refuses
#   ApiError::IdempotencyConflict   the key was used for a different movement
#   ApiError::InsufficientFunds     the source balance is too low
#   ActiveRecord::RecordInvalid     any other validation failure
class MoneyMovement
  TYPES = { credit: Credit, debit: Debit, transfer: Transfer }.freeze

  def self.call(...)
    new(...).call
  end

  def initialize(type:, amount:, idempotency_key:, actor:, source: nil, target: nil, description: nil, metadata: {})
    @model = TYPES.fetch(type) do
      raise ArgumentError, "unknown movement type #{type.inspect}; expected one of #{TYPES.keys.join(", ")}"
    end
    raise ArgumentError, "actor must be a User" unless actor.is_a?(User)

    @amount = amount
    @idempotency_key = idempotency_key
    @actor = actor
    @source = source
    @target = target
    @description = description
    @metadata = metadata
  end

  def call
    authorize!
    replay || create!
  rescue ActiveRecord::RecordNotUnique => error
    # Another request with the same key committed between our replay check
    # and our insert. Its row is visible now.
    raise unless error.message.include?("idempotency_key")

    replay || raise
  end

  private
    attr_reader :model, :amount, :idempotency_key, :actor, :source, :target, :description, :metadata

    def policy
      @policy ||= WalletPolicy.new(actor)
    end

    # A missing wallet is a validation error, reported by the model.
    def authorize!
      allowed =
        if model == Credit
          target.nil? || policy.deposit?(target)
        else
          source.nil? || policy.withdraw?(source)
        end

      raise ApiError::Forbidden, "You are not allowed to move money out of this wallet" unless allowed
    end

    # The movement already stored under this key, if its parameters match.
    def replay
      existing = WalletTransaction.find_by(idempotency_key: idempotency_key) if idempotency_key.present?
      return unless existing
      return existing if same_movement?(existing)

      raise ApiError::IdempotencyConflict
    end

    def same_movement?(existing)
      candidate = build
      %w[type source_wallet_id target_wallet_id amount initiated_by_id].all? do |attribute|
        existing[attribute] == candidate[attribute]
      end
    end

    def create!
      # requires_new: a savepoint, so a failed insert only rolls back this
      # movement and never aborts a transaction the caller already opened.
      ActiveRecord::Base.transaction(requires_new: true) do
        build(source: locked_source).tap(&:save!)
      end
    rescue ActiveRecord::RecordInvalid => error
      errors = error.record.errors
      # Same race as RecordNotUnique in #call, caught by the model instead.
      return replay || raise if errors.of_kind?(:idempotency_key, :taken)
      # Only when the balance is the sole problem; otherwise report every
      # rule that failed as a normal validation error.
      raise unless errors.of_kind?(:amount, :insufficient_funds) && errors.size == 1

      raise ApiError::InsufficientFunds.new(details: errors.to_hash)
    end

    # The source wallet, re-read with a row lock held until the transaction
    # ends, so a parallel movement waits here and then sees the new balance.
    # A system wallet is left to fail validation.
    def locked_source
      return source if source.nil? || source.system?

      Wallet.lock("FOR NO KEY UPDATE").find(source.id)
    end

    def build(source: self.source, target: self.target)
      model.new(source_wallet: source, target_wallet: target, amount: amount, idempotency_key: idempotency_key,
        initiated_by: actor, description: description, metadata: metadata)
    end
end
