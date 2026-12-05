require "test_helper"

class ReactionTest < ActiveSupport::TestCase
  test "belongs to a user and a conversation" do
    reaction = Reaction.create!(user: users(:keith), conversation: conversations(:greeting), emoji: "👍")

    assert_equal users(:keith), reaction.user
    assert_equal conversations(:greeting), reaction.conversation
  end

  test "requires a user, a conversation, and an emoji" do
    reaction = Reaction.new

    assert_not reaction.valid?
    assert_includes reaction.errors[:user], "must exist"
    assert_includes reaction.errors[:conversation], "must exist"
    assert_includes reaction.errors[:emoji], "can't be blank"
  end

  test "rejects an emoji outside the fixed set" do
    reaction = Reaction.new(user: users(:keith), conversation: conversations(:greeting), emoji: "🚀")

    assert_not reaction.valid?
    assert_includes reaction.errors[:emoji], "is not included in the list"
  end

  test "rejects a duplicate reaction for the same user, conversation, and emoji" do
    Reaction.create!(user: users(:keith), conversation: conversations(:greeting), emoji: "👍")

    dup = Reaction.new(user: users(:keith), conversation: conversations(:greeting), emoji: "👍")

    assert_not dup.valid?
    assert_includes dup.errors[:user_id], "has already been taken"
  end

  test "allows the same emoji from a different user" do
    Reaction.create!(user: users(:keith), conversation: conversations(:greeting), emoji: "👍")

    assert_nothing_raised do
      Reaction.create!(user: users(:rob), conversation: conversations(:greeting), emoji: "👍")
    end
  end

  test "allows a different emoji from the same user on the same conversation" do
    Reaction.create!(user: users(:keith), conversation: conversations(:greeting), emoji: "👍")

    assert_nothing_raised do
      Reaction.create!(user: users(:keith), conversation: conversations(:greeting), emoji: "🎉")
    end
  end

  test ".reacted_for returns only the given user's reactions" do
    mine = Reaction.create!(user: users(:keith), conversation: conversations(:greeting), emoji: "👍")
    Reaction.create!(user: users(:rob), conversation: conversations(:greeting), emoji: "🎉")

    assert_equal [mine], Reaction.reacted_for(users(:keith)).to_a
  end
end
