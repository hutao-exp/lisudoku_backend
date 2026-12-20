class PuzzleCollectionSerializer < ActiveModel::Serializer
  attributes :id, :name, :url
  has_many :puzzles, serializer: PuzzleSerializer

  def puzzles
    object.puzzles.sort_by { |puzzle| [puzzle.difficulty, puzzle.variant, puzzle.id] }
  end
end
