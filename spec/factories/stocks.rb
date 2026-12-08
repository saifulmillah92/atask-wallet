FactoryBot.define do
  factory :stock do
    sequence(:symbol) { |n| "STK#{n}" }
    name { "Test Stock" }
  end
end
