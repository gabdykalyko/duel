FactoryBot.define do
  factory :conversation do
    transient do
      requester_user { create(:user) }
      recipient_user { create(:user) }
    end

    status { :requested }

    # user1_id must hold the lower id (see Conversation#user_pair_ordered).
    after(:build) do |convo, ev|
      lower, higher = [ ev.requester_user, ev.recipient_user ].minmax_by(&:id)
      convo.user1 ||= lower
      convo.user2 ||= higher
      convo.requester ||= ev.requester_user
    end

    trait :accepted do
      status { :accepted }
    end
  end
end
