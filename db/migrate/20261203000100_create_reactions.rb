class CreateReactions < ActiveRecord::Migration[8.1]
  def change
    # The composite unique index prevents duplicate reactions from concurrent inserts.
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
