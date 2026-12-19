class UserSolutionSerializer < ActiveModel::Serializer
  attributes :id, :created_at, :solve_time
  attribute :steps, if: -> { instance_options[:include_steps] }
  attribute :puzzle do
    object.puzzle.slice(:id, :public_id, :variant, :difficulty)
  end
end
