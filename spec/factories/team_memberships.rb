FactoryBot.define do
  factory :team_membership do
    user
    team

    trait :manager do
      role { :manager }
    end
  end
end
