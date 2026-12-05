class CreateReactions < ActiveRecord::Migration[8.1]
  def change
    # Conversation-scoped membership rows: a reaction belongs to exactly one conversation and one
    # user, with no polymorphic target. The composite unique index is the idempotency guard; the
    # per-column indexes t.references adds cover "my reactions" and "reactions on this conversation".
    # No position column: reacting never touches order, unlike pinning.
    create_table :reactions do |t|
      t.references :user, null: false, foreign_key: true
      t.references :conversation, null: false, foreign_key: true
      t.string :emoji, null: false

      t.timestamps
    end

    add_index :reactions, [:user_id, :conversation_id, :emoji],
      unique: true, name: "index_reactions_on_user_conversation_and_emoji"
  end
end
