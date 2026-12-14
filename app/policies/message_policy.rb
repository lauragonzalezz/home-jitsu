class MessagePolicy < ApplicationPolicy
  # Posting follows the same rule as reading: participants only.
  def create?
    ChatroomPolicy.new(user, record.chatroom).show?
  end

  class Scope < Scope
    def resolve
      scope.all
    end
  end
end
