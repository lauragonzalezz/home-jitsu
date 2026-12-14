class ChatroomPolicy < ApplicationPolicy
  def show?
    record.member?(user)
  end

  # Opening a room: the user must be one of its two members, and the other
  # member must be someone else.
  def create?
    record.member?(user) && record.user_a_id != record.user_b_id
  end

  def my_messages?
    true
  end

  class Scope < Scope
    def resolve
      scope.for_user(user)
    end
  end
end
